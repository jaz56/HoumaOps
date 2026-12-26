import os
from pathlib import Path

import psycopg
import pytest

# Set before importing the app: tests truncate tables, so they must never use
# the real DATABASE_URL.
TEST_URL = os.environ["TEST_DATABASE_URL"]
os.environ["DATABASE_URL"] = TEST_URL
os.environ["QUORUM"] = "3"

SCHEMA = Path(__file__).parent.parent / "schema.sql"


@pytest.fixture(scope="session")
def client():
    from fastapi.testclient import TestClient

    from app.main import app

    with TestClient(app) as test_client:
        yield test_client


@pytest.fixture
def db():
    with psycopg.connect(TEST_URL, autocommit=True) as conn:
        conn.execute(SCHEMA.read_text())
        conn.execute("TRUNCATE reports, incidents")
        yield conn
