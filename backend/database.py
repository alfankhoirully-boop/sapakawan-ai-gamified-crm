"""Database configuration and session management for the AI Gamified Sales CRM."""

from __future__ import annotations

import os
from pathlib import Path
from typing import Generator

from dotenv import load_dotenv
from sqlalchemy import text
from sqlmodel import Session, SQLModel, create_engine

BASE_DIR = Path(__file__).resolve().parent
load_dotenv(BASE_DIR / ".env")

DEFAULT_SQLITE_PATH = BASE_DIR / "crm_mvp.db"
DATABASE_URL = os.getenv("DATABASE_URL", f"sqlite:///{DEFAULT_SQLITE_PATH.as_posix()}")

connect_args = {"check_same_thread": False} if DATABASE_URL.startswith("sqlite") else {}

engine = create_engine(DATABASE_URL, echo=False, connect_args=connect_args)


def _ensure_sqlite_columns() -> None:
    """Safely add newly introduced columns on existing SQLite MVP databases."""
    if not str(engine.url).startswith("sqlite"):
        return

    migrations = {
        "salesperson": [
            ("fcm_device_token", "TEXT"),
            ("subscription_tier", "TEXT DEFAULT 'FREE'"),
            ("lookup_credits", "INTEGER DEFAULT 5"),
            ("daily_lookup_used", "INTEGER DEFAULT 0"),
            ("daily_lookup_date", "DATE"),
            ("pro_trial_used", "INTEGER DEFAULT 0"),
        ],
        "dailywarmupquest": [
            ("suggested_call_time", "TEXT"),
            ("last_permission_reply", "TEXT"),
        ],
    }
    with engine.begin() as conn:
        for table_name, columns in migrations.items():
            table_exists = conn.execute(
                text(
                    "SELECT name FROM sqlite_master WHERE type='table' AND name=:tname"
                ),
                {"tname": table_name},
            ).first()
            if not table_exists:
                continue
            existing_cols = {
                row[1]
                for row in conn.execute(text(f"PRAGMA table_info({table_name})")).all()
            }
            for col_name, col_type in columns:
                if col_name not in existing_cols:
                    conn.execute(
                        text(
                            f"ALTER TABLE {table_name} ADD COLUMN {col_name} {col_type}"
                        )
                    )


def create_db_and_tables() -> None:
    """Create all SQLModel database tables if they do not exist."""
    SQLModel.metadata.create_all(engine)
    _ensure_sqlite_columns()


def get_session() -> Generator[Session, None, None]:
    """Yield a SQLModel database session for FastAPI dependency injection."""
    with Session(engine) as session:
        yield session
