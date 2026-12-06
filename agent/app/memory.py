"""Short-term agent memory = LangGraph checkpoints stored in Neon (per thread_id).
LangGraph creates its own checkpoint_* tables; the api never touches them."""
import os

from langgraph.checkpoint.memory import InMemorySaver

_pool = None

def make_checkpointer():
    global _pool
    url = os.getenv("DATABASE_URL", "")
    if not url:                                     # local dev without a DB
        return InMemorySaver()
    from langgraph.checkpoint.postgres import PostgresSaver
    from psycopg.rows import dict_row
    from psycopg_pool import ConnectionPool
    _pool = ConnectionPool(
        url, min_size=1, max_size=5, open=True,
        check=ConnectionPool.check_connection,      # Neon may have closed idle connections
        kwargs={"autocommit": True,                 # required by PostgresSaver (setup commits)
                "row_factory": dict_row,            # required: it reads rows by column name
                "prepare_threshold": 0},            # same as LangGraph's default; fine on Neon's PgBouncer
    )
    saver = PostgresSaver(_pool)
    saver.setup()                                   # creates tables the first time; no-op later
    return saver

def close():
    if _pool is not None:
        _pool.close()
