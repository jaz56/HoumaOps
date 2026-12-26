import os
from datetime import datetime, timedelta, timezone
from typing import Annotated, Literal, get_args
from uuid import UUID

import psycopg
from fastapi import FastAPI
from fastapi.responses import JSONResponse
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool
from pydantic import AfterValidator, AwareDatetime, BaseModel

from app.incidents import CLOSE, OPEN, STATUS

Houma = Literal["la-marsa", "ariana", "charguia", "le-bardo", "ben-arous", "el-menzah"]
Service = Literal["water", "power", "internet"]
QUORUM = int(os.environ.get("QUORUM", "3"))
BUDGET_MINUTES = 432  # 1% of 30 days

app = FastAPI(title="HoumaOps")
# Connects in the background, so the API starts even if the database is down.
pool = ConnectionPool(os.environ["DATABASE_URL"], open=True, timeout=2,
                      check=ConnectionPool.check_connection, kwargs={"row_factory": dict_row})


def check_time(at):
    now = datetime.now(timezone.utc)
    if not now - timedelta(hours=24) <= at <= now + timedelta(minutes=2):
        raise ValueError("must be at most 24 h old and 2 minutes in the future")
    return min(at, now)  # a phone clock slightly ahead counts as now


class Report(BaseModel):
    houma: Houma
    service: Service
    up: bool
    reporter: UUID
    at: Annotated[AwareDatetime, AfterValidator(check_time)]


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
        rows = conn.execute(STATUS, [list(get_args(Houma)), list(get_args(Service))])
        return [row | {"budget_remaining": max(0, 1 - row["downtime_minutes"] / BUDGET_MINUTES)}
                for row in rows]


@app.get("/incidents")
def get_incidents(houma: Houma | None = None):
    with pool.connection() as conn:
        query = "SELECT * FROM incidents WHERE houma = coalesce(%s, houma) ORDER BY started_at DESC"
        return conn.execute(query, [houma]).fetchall()


@app.get("/health")
def get_health():
    return {"status": "ok"}  # does not check the database, on purpose
