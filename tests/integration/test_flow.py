"""Integration tests: real HTTP calls through api -> agent -> Postgres.
Run against anything:   BASE_URL=http://localhost:8000 pytest -q tests/integration
CI runs them on every pull request with Postgres and a fake LLM (LLM_MODE=fake)."""
import os
import uuid

import httpx
import pytest

BASE = os.getenv("BASE_URL", "http://localhost:8000").rstrip("/")
HAS_AGENT = os.getenv("HAS_AGENT", "true") == "true"
client = httpx.Client(base_url=BASE, timeout=60)

def test_health():
    r = client.get("/api/health")
    assert r.status_code == 200 and r.json()["status"] == "ok"

def test_database_reachable():
    r = client.get("/api/health/db")
    assert r.status_code == 200 and r.json()["db"] == "ok"

def test_version_endpoint():
    body = client.get("/api/v1/version").json()
    assert {"service", "revision", "commit"} <= body.keys()

@pytest.mark.skipif(not HAS_AGENT, reason="no separate agent service")
def test_chat_goes_through_agent_and_remembers():
    thread = f"it-{uuid.uuid4().hex[:8]}"
    first = client.post("/api/v1/assistant/chat",
                        json={"thread_id": thread, "message": "hello"})
    assert first.status_code == 200, first.text
    assert first.json()["answer"]
    second = client.post("/api/v1/assistant/chat",
                         json={"thread_id": thread, "message": "again"})
    assert second.json()["turns"] == first.json()["turns"] + 1      # memory persisted in Postgres

@pytest.mark.skipif(not HAS_AGENT, reason="no separate agent service")
def test_threads_are_isolated():
    thread = f"it-{uuid.uuid4().hex[:8]}"
    r = client.post("/api/v1/assistant/chat", json={"thread_id": thread, "message": "hi"})
    assert r.json()["turns"] == 1

# Add one test per feature you build, e.g.:
# def test_create_order_reduces_stock(): ...
