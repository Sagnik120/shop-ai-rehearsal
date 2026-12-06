"""Short-term agent memory = LangGraph checkpoints stored in Neon (per thread_id).
LangGraph creates its own checkpoint_* tables; the api never touches them.
If Neon can't be reached at start-up, the agent still starts with in-memory memory and
reports it in /health (so a bad URL shows up as a clear message, not a crashed container)."""
import logging
import os
import re

from langgraph.checkpoint.memory import InMemorySaver

log = logging.getLogger("memory")
_pool = None
MODE = "not started"

def clean_url(raw: str) -> str:
    m = re.search(r"postgres(?:ql)?://[^\s'\"]+", raw or "")
    return m.group(0) if m else (raw or "").strip()

def make_checkpointer():
    global _pool, MODE
    url = clean_url(os.getenv("DATABASE_URL", ""))
    if not url:
        MODE = "in-memory (no DATABASE_URL)"
        return InMemorySaver()
    try:
        from langgraph.checkpoint.postgres import PostgresSaver
        from psycopg.rows import dict_row
        from psycopg_pool import ConnectionPool
        _pool = ConnectionPool(
            url, min_size=1, max_size=5, open=True, timeout=20,
            check=ConnectionPool.check_connection,      # Neon may have closed idle connections
            kwargs={"autocommit": True,                 # required by PostgresSaver (setup commits)
                    "row_factory": dict_row,            # required: it reads rows by column name
                    "prepare_threshold": 0},            # LangGraph's default; fine on Neon's PgBouncer
        )
        saver = PostgresSaver(_pool)
        saver.setup()                                   # creates tables the first time; no-op later
        MODE = "postgres"
        return saver
    except Exception as e:
        MODE = f"in-memory (database error: {type(e).__name__})"
        log.error("Postgres memory unavailable, using in-memory: %s", type(e).__name__)
        close()
        return InMemorySaver()

def close():
    global _pool
    if _pool is not None:
        try:
            _pool.close()
        finally:
            _pool = None
