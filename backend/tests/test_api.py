import json
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime, timedelta
from uuid import uuid1, uuid4

import pytest
from prometheus_client import REGISTRY
from psycopg_pool import ConnectionPool


def ago(minutes):
    return datetime.now(UTC) - timedelta(minutes=minutes)


def send(client, up=False, at=None, reporter=None, houma="charguia", service="water"):
    return client.post("/reports", json={
        "houma": houma,
        "service": service,
        "up": up,
        "reporter": str(reporter or uuid4()),
        "at": (at or ago(0)).isoformat(),
    })


def incidents(client, houma="charguia"):
    response = client.get("/incidents", params={"houma": houma})
    assert response.status_code == 200
    return response.json()


def water_status(client):
    rows = client.get("/status").json()
    assert len(rows) == 18  # 6 houmas x 3 services
    return next(r for r in rows if (r["houma"], r["service"]) == ("charguia", "water"))


def add_incident(db, started, ended):
    db.execute(
        "INSERT INTO incidents (houma, service, started_at, ended_at)"
        " VALUES ('charguia', 'water', %s, %s)",
        (started, ended),
    )


# Opening an incident

def test_quorum_not_reached(client, db):
    assert send(client).status_code == 201
    assert send(client).json() == {"state": "up"}
    assert incidents(client) == []


def test_quorum_reached_starts_at_earliest_report(client, db):
    first = ago(20)
    send(client, at=ago(10))
    send(client, at=first)
    assert send(client).json() == {"state": "down"}
    [incident] = incidents(client)
    assert datetime.fromisoformat(incident["started_at"]) == first
    assert incident["ended_at"] is None
    assert water_status(client)["state"] == "down"


def test_same_reporter_counted_once(client, db):
    reporter = uuid4()
    for _ in range(3):
        send(client, reporter=reporter)
    assert incidents(client) == []


def test_reports_spread_over_more_than_30_minutes(client, db):
    # A 30-minute window ending or starting at the middle report holds only two.
    for minutes in (20, 40, 0):
        send(client, at=ago(minutes))
    assert incidents(client) == []


def test_other_houma_or_service_does_not_count(client, db):
    send(client)
    send(client, houma="ariana")
    send(client, service="power")
    assert incidents(client) == []


@pytest.mark.parametrize("service", ["water", "power", "internet"])
@pytest.mark.parametrize("houma", ["charguia", "ariana", "le-bardo"])
def test_simultaneous_reports_open_one_incident(client, db, houma, service):
    # Without the lock, the three transactions do not see each other's report,
    # so none of them reaches the quorum.
    with ThreadPoolExecutor(3) as threads:
        list(threads.map(lambda _: send(client, houma=houma, service=service), range(3)))
    assert len(incidents(client, houma)) == 1


# Closing an incident

def open_incident(client, minutes=20):
    for _ in range(3):
        send(client, at=ago(minutes))


def test_incident_closes_on_second_up_reporter(client, db):
    open_incident(client)
    reporter, closed_at = uuid4(), ago(5)
    send(client, up=True, at=ago(10), reporter=reporter)
    send(client, up=True, at=ago(8), reporter=reporter)
    assert incidents(client)[0]["ended_at"] is None  # same reporter twice
    assert send(client, up=True, at=closed_at).json() == {"state": "up"}
    [incident] = incidents(client)
    assert datetime.fromisoformat(incident["ended_at"]) == closed_at


def test_up_before_the_start_does_not_close(client, db):
    open_incident(client)
    send(client, up=True, at=ago(30))
    send(client, up=True, at=ago(25))
    assert incidents(client)[0]["ended_at"] is None


def test_old_down_reports_do_not_reopen(client, db):
    open_incident(client)
    send(client, up=True, at=ago(10))
    send(client, up=True, at=ago(9))
    send(client)
    assert len(incidents(client)) == 1


def test_late_offline_reports_open_and_close(client, db):
    # Phones reconnect after the outage and send their queues out of order.
    send(client, up=True, at=ago(100))
    send(client, up=True, at=ago(99))
    for minutes in (180, 190, 185):
        send(client, at=ago(minutes))
    [incident] = incidents(client)
    duration = (datetime.fromisoformat(incident["ended_at"])
                - datetime.fromisoformat(incident["started_at"]))
    assert duration.total_seconds() / 60 == pytest.approx(91, abs=0.1)


# Error budget and MTTR

def test_budget_without_incident(client, db):
    row = water_status(client)
    assert row["state"] == "up"
    assert row["budget_remaining"] == 1
    assert row["downtime_minutes"] == 0
    assert row["mttr_minutes"] is None


def test_budget_and_mttr(client, db):
    add_incident(db, ago(1000), ago(900))
    add_incident(db, ago(500), ago(384))
    row = water_status(client)
    assert row["downtime_minutes"] == pytest.approx(216, abs=0.1)
    assert row["budget_remaining"] == pytest.approx(0.5, abs=0.001)
    assert row["mttr_minutes"] == pytest.approx(108, abs=0.1)


def test_budget_never_goes_below_zero(client, db):
    add_incident(db, ago(1000), ago(100))
    assert water_status(client)["budget_remaining"] == 0


def test_budget_counts_only_the_last_30_days(client, db):
    month = 30 * 24 * 60
    add_incident(db, ago(month + 5000), ago(month + 4000))
    add_incident(db, ago(month + 60), ago(month - 108))
    row = water_status(client)
    assert row["downtime_minutes"] == pytest.approx(108, abs=0.1)
    assert row["budget_remaining"] == pytest.approx(0.75, abs=0.001)


def test_open_incident_counts_until_now(client, db):
    add_incident(db, ago(108), None)
    row = water_status(client)
    assert row["downtime_minutes"] == pytest.approx(108, abs=0.1)
    assert row["mttr_minutes"] is None  # still open


# Validation

@pytest.mark.parametrize("field, value", [
    ("houma", "carthage"),
    ("service", "gas"),
    ("reporter", "not-a-uuid"),
    ("reporter", str(uuid1())),  # version 1 contains the MAC address of the device
    ("at", "2026-01-01T10:00:00"),  # no timezone
])
def test_invalid_field_gives_422(client, db, field, value):
    body = {"houma": "ariana", "service": "water", "up": False,
            "reporter": str(uuid4()), "at": ago(0).isoformat()}
    assert client.post("/reports", json=body).status_code == 201
    assert client.post("/reports", json=body | {field: value}).status_code == 422


def test_unknown_houma_filter_gives_422(client, db):
    assert client.get("/incidents", params={"houma": "carthage"}).status_code == 422


def test_report_older_than_24h_gives_422(client, db):
    assert send(client, at=ago(24 * 60 + 1)).status_code == 422
    assert send(client, at=ago(24 * 60 - 1)).status_code == 201


def test_small_clock_skew_is_clamped_to_now(client, db):
    before = ago(0)
    assert send(client, at=ago(-1.5)).status_code == 201
    [(stored,)] = db.execute("SELECT at FROM reports").fetchall()
    assert before <= stored <= ago(0)


def test_more_than_2_minutes_in_the_future_gives_422(client, db):
    assert send(client, at=ago(-2.5)).status_code == 422
    assert db.execute("SELECT count(*) FROM reports").fetchone() == (0,)


# Database down

def test_database_down_gives_503_quickly(client, monkeypatch):
    from app import main

    # Nothing listens on port 1. The timeout is the one the app really uses.
    with ConnectionPool("host=127.0.0.1 port=1", open=False,
                        timeout=main.pool.timeout) as dead_pool:
        monkeypatch.setattr(main, "pool", dead_pool)
        for request in (lambda: client.get("/status"),
                        lambda: client.get("/incidents"),
                        lambda: send(client)):
            start = time.monotonic()
            assert request().status_code == 503
            assert time.monotonic() - start < 3
        assert client.get("/health").status_code == 200


# Metrics, logs and traces

def requests_total(method, route, status):
    labels = {"method": method, "route": route, "status": str(status)}
    return REGISTRY.get_sample_value("http_requests_total", labels) or 0


def test_requests_are_counted_by_route_template(client, db):
    before = requests_total("GET", "/incidents", 200)
    client.get("/incidents", params={"houma": "ariana"})
    assert requests_total("GET", "/incidents", 200) == before + 1
    assert "houma=ariana" not in client.get("/metrics").text


def test_unknown_urls_and_methods_share_one_label(client):
    before = requests_total("other", "unmatched", 404)
    client.request("HACK1", "/wp-admin")
    client.request("HACK2", "/.git/config")
    assert requests_total("other", "unmatched", 404) == before + 2
    text = client.get("/metrics").text
    assert "HACK" not in text
    assert "wp-admin" not in text


def test_health_and_metrics_are_not_counted_or_logged(client, db, capsys):
    client.get("/health")
    client.get("/metrics")
    text = client.get("/metrics").text
    assert 'route="/health"' not in text
    assert 'route="/metrics"' not in text
    assert capsys.readouterr().out == ""


def test_houma_gauges_match_status(client, db):
    add_incident(db, ago(216), None)
    client.get("/metrics")
    water = {"houma": "charguia", "service": "water"}
    power = {"houma": "charguia", "service": "power"}
    budget = "houma_error_budget_remaining_ratio"
    assert REGISTRY.get_sample_value(budget, water) == pytest.approx(0.5, abs=0.001)
    assert REGISTRY.get_sample_value(budget, power) == 1
    assert REGISTRY.get_sample_value("houma_incident_open", water) == 1
    assert REGISTRY.get_sample_value("houma_incident_open", power) == 0


def test_metrics_without_database_keep_http_metrics(client, db, monkeypatch):
    from app import main

    client.get("/status")
    assert "houma_incident_open{" in client.get("/metrics").text
    with ConnectionPool("host=127.0.0.1 port=1", open=False, timeout=0.1) as dead_pool:
        monkeypatch.setattr(main, "pool", dead_pool)
        response = client.get("/metrics")
    assert response.status_code == 200
    assert 'http_requests_total{method="GET",route="/status",status="200"}' in response.text
    assert "houma_incident_open{" not in response.text  # no value rather than an old one
    assert "houma_error_budget_remaining_ratio{" not in response.text


def test_log_line_and_header_carry_the_trace_id(client, db, capsys):
    trace_id = "4bf92f3577b34da6a3ce929d0e0e4736"  # sent by the caller, as a proxy would
    response = client.get("/status", headers={"traceparent": f"00-{trace_id}-00f067aa0ba902b7-01"})
    assert response.headers["X-Trace-Id"] == trace_id
    [line] = capsys.readouterr().out.splitlines()
    log = json.loads(line)
    assert set(log) == {"time", "level", "method", "route", "status", "duration_ms", "trace_id"}
    assert datetime.fromisoformat(log["time"]).tzinfo is not None
    assert (log["level"], log["method"], log["route"], log["status"]) == (
        "info", "GET", "/status", 200)
    assert log["duration_ms"] > 0
    assert log["trace_id"] == trace_id


def test_a_crash_is_counted_and_logged_as_500(client, monkeypatch, capsys):
    from app import main

    before = requests_total("GET", "/status", 500)
    monkeypatch.setattr(main, "pool", None)
    with pytest.raises(AttributeError):  # the test client raises what a real client gets as a 500
        client.get("/status")
    assert requests_total("GET", "/status", 500) == before + 1
    log = json.loads(capsys.readouterr().out)
    assert (log["level"], log["status"]) == ("error", 500)
    assert int(log["trace_id"], 16) != 0
