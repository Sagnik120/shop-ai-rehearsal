"""Neon Postgres connection for the api service (tables live in the "core" schema).
Never crashes at start-up: a bad DATABASE_URL is reported by /api/health/db instead."""
import logging
import os
import re

from sqlalchemy import MetaData, create_engine, text

log = logging.getLogger("db")

def clean_url(raw: str) -> str:
    """Fix common copy-paste mistakes: psql '...' wrapper, quotes, spaces, new lines."""
    m = re.search(r"postgres(?:ql)?://[^\s'\"]+", raw or "")
    return m.group(0) if m else (raw or "").strip()

def _sqlalchemy_url(url: str) -> str:
    # Neon gives postgresql://...; SQLAlchemy needs to know we use the psycopg 3 driver
    for prefix in ("postgresql://", "postgres://"):
        if url.startswith(prefix):
            return "postgresql+psycopg://" + url[len(prefix):]
    return url

DATABASE_URL = clean_url(os.getenv("DATABASE_URL", ""))   # from Secret Manager on Cloud Run
engine, ENGINE_ERROR = None, None
if not DATABASE_URL:
    ENGINE_ERROR = "DATABASE_URL is empty"
elif not DATABASE_URL.startswith(("postgresql://", "postgres://")):
    ENGINE_ERROR = "DATABASE_URL does not start with postgresql:// (check the database-url secret)"
else:
    try:
        engine = create_engine(
            _sqlalchemy_url(DATABASE_URL),
            pool_size=5, max_overflow=5,   # per instance; Neon's pooler handles the rest
            pool_pre_ping=True,            # Neon sleeps after 5 idle minutes: test before use
            pool_recycle=300,
        )
    except Exception as e:                 # bad URL format etc.
        ENGINE_ERROR = f"{type(e).__name__}: cannot use DATABASE_URL"
if ENGINE_ERROR:
    log.error("Database not configured: %s", ENGINE_ERROR)

metadata = MetaData(schema="core")   # api owns schema "core"; define tables with this metadata

def ping() -> bool:
    if engine is None:
        raise RuntimeError(ENGINE_ERROR or "no database")
    with engine.connect() as conn:
        conn.execute(text("CREATE SCHEMA IF NOT EXISTS core"))
        conn.commit()
        return conn.execute(text("SELECT 1")).scalar() == 1
