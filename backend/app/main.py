import json
import os
import time
from datetime import UTC, datetime, timedelta
from typing import Annotated, Literal, get_args

import psycopg
from fastapi import FastAPI
from fastapi.responses import JSONResponse, PlainTextResponse
from opentelemetry import trace
from prometheus_client import Counter, Gauge, Histogram, generate_latest
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool
from pydantic import UUID4, AfterValidator, AwareDatetime, BaseModel

from app.incidents import CLOSE, OPEN, STATUS

Houma = Literal["la-marsa", "ariana", "charguia", "le-bardo", "ben-arous", "el-menzah"]
Service = Literal["water", "power", "internet"]
QUORUM = int(os.environ.get("QUORUM", "3"))
REQUESTS = Counter("http_requests_total", "Requests answered", ["method", "route", "status"])
DURATION = Histogram("http_request_duration_seconds", "Time to answer", ["route"])
BUDGET = Gauge("houma_error_budget_remaining_ratio", "1 is full", ["houma", "service"])
INCIDENT = Gauge("houma_incident_open", "1 is open", ["houma", "service"])

app = FastAPI(title="HoumaOps")
# Connects in the background, so the API starts even if the database is down.
pool = ConnectionPool(os.environ["DATABASE_URL"], open=True, timeout=2,
                      check=ConnectionPool.check_connection, kwargs={"row_factory": dict_row})


def check_time(at):
    now = datetime.now(UTC)
    if not now - timedelta(hours=24) <= at <= now + timedelta(minutes=2):
        raise ValueError("must be at most 24 h old and 2 minutes in the future")
    return min(at, now)  # a phone clock slightly ahead counts as now


class Report(BaseModel):
    houma: Houma
    service: Service
    up: bool
    reporter: UUID4
    at: Annotated[AwareDatetime, AfterValidator(check_time)]


@app.middleware("http")
async def observe(request, call_next):
    start, status = time.perf_counter(), 500  # stays 500 if the code crashes
    trace_id = trace.format_trace_id(trace.get_current_span().get_span_context().trace_id)
    try:
        response = await call_next(request)
        status = response.status_code
        response.headers["X-Trace-Id"] = trace_id
        return response
    finally:
        route = getattr(request.scope.get("route"), "path", "unmatched")
        if route not in ("/health", "/metrics"):
            seconds = time.perf_counter() - start
            method = request.method if request.method in ("GET", "POST") else "other"
            REQUESTS.labels(method, route, status).inc()
            DURATION.labels(route).observe(seconds)
            print(json.dumps({
                "time": datetime.now(UTC).isoformat(),
                "level": "error" if status >= 500 else "info",
                "method": method, "route": route, "status": status,
                "duration_ms": round(seconds * 1000, 1), "trace_id": trace_id}), flush=True)


@app.exception_handler(psycopg.OperationalError)  # includes the pool timeout
def database_down(request, error):
    return JSONResponse({"detail": "database unavailable"}, status_code=503)


@app.post("/reports", status_code=201)
def create_report(report: Report):
    params = report.model_dump() | {"quorum": QUORUM}
    with pool.connection() as conn:  # one transaction: commit, or rollback on error
        # Replicas handling the same houma and service wait for each other here.
        conn.execute("SELECT pg_advisory_xact_lock(hashtext(%(houma)s || %(service)s))", params)
        conn.execute("INSERT INTO reports (houma, service, up, reporter, at)"
                     " VALUES (%(houma)s, %(service)s, %(up)s, %(reporter)s, %(at)s)", params)
        conn.execute(OPEN, params)
        incident = conn.execute(CLOSE, params).fetchone()
    return {"state": "down" if incident and incident["ended_at"] is None else "up"}


@app.get("/status")
def get_status():
    with pool.connection() as conn:
        return conn.execute(STATUS, [list(get_args(Houma)), list(get_args(Service))]).fetchall()


@app.get("/incidents")
def get_incidents(houma: Houma | None = None):
    with pool.connection() as conn:
        query = "SELECT * FROM incidents WHERE houma = coalesce(%s, houma) ORDER BY started_at DESC"
        return conn.execute(query, [houma]).fetchall()


@app.get("/health")
def get_health():
    return {"status": "ok"}  # does not check the database, on purpose


@app.get("/metrics")
def get_metrics():
    try:
        for row in get_status():
            BUDGET.labels(row["houma"], row["service"]).set(row["budget_remaining"])
            INCIDENT.labels(row["houma"], row["service"]).set(row["state"] == "down")
    except psycopg.Error:
        BUDGET.clear()  # no value rather than an old one
        INCIDENT.clear()
    return PlainTextResponse(generate_latest())
