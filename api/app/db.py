"""Neon Postgres connection for the api service (tables live in the "core" schema)."""
import os
from sqlalchemy import MetaData, create_engine, text

def _sqlalchemy_url(url: str) -> str:
    # Neon gives postgresql://...; SQLAlchemy needs to know we use the psycopg 3 driver
    for prefix in ("postgresql://", "postgres://"):
        if url.startswith(prefix):
            return "postgresql+psycopg://" + url[len(prefix):]
    return url

DATABASE_URL = os.getenv("DATABASE_URL", "")          # injected from Secret Manager on Cloud Run
engine = create_engine(
    _sqlalchemy_url(DATABASE_URL),
    pool_size=5, max_overflow=5,   # per instance: 10 instances x 10 = 100, far below the pooler limit
    pool_pre_ping=True,            # Neon sleeps after 5 idle minutes: test connections before use
    pool_recycle=300,
) if DATABASE_URL else None

metadata = MetaData(schema="core")   # api owns schema "core"; define tables with this metadata

def ping() -> bool:
    if engine is None:
        return False
    with engine.connect() as conn:
        conn.execute(text("CREATE SCHEMA IF NOT EXISTS core"))
        conn.commit()
        return conn.execute(text("SELECT 1")).scalar() == 1
