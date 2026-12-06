"""FastAPI entrypoint for the AI Gamified Sales CRM SaaS backend."""

from __future__ import annotations

import sys
from contextlib import asynccontextmanager
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
if str(BASE_DIR) not in sys.path:
    sys.path.insert(0, str(BASE_DIR))

from fastapi import FastAPI  # noqa: E402
from fastapi.middleware.cors import CORSMiddleware  # noqa: E402

from ai_agent import router as ai_agent_router  # noqa: E402
from database import create_db_and_tables  # noqa: E402
from directory import router as directory_router  # noqa: E402
from gamification import router as gamification_router  # noqa: E402
from human_warmup import router as human_warmup_router  # noqa: E402
from notifications import router as notifications_router  # noqa: E402
from outreach_and_warmup import router as outreach_router  # noqa: E402
from seed_data import seed_database_if_empty  # noqa: E402


@asynccontextmanager
async def lifespan(_: FastAPI):
    """Initialize SQLite/PostgreSQL tables and seed demo data on startup."""
    create_db_and_tables()
    seed_database_if_empty()
    yield


app = FastAPI(
    title="AI Gamified Sales CRM SaaS API",
    description=(
        "MVP Backend for gamified B2B lead acquisition, omnichannel outreach, "
        "phonebook warm-up parsing, and autonomous offline AI auto-booking."
    ),
    version="0.1.0",
    lifespan=lifespan,
)

# Allow Flutter Web (localhost) and other clients to access the API cleanly.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(gamification_router)
app.include_router(outreach_router)
app.include_router(directory_router)
app.include_router(human_warmup_router)
app.include_router(notifications_router)
app.include_router(ai_agent_router)


@app.get("/")
def health_check() -> dict:
    """Basic health check endpoint."""
    return {
        "status": "ok",
        "service": "AI Gamified Sales CRM SaaS",
        "docs_url": "/docs",
    }

# Auto-patched Consent Bulk Contact Upload
from consent_upload import router as consent_router
app.include_router(consent_router)


# Auto-patched Onboarding & ICP Router
from onboarding_icp import router as onboarding_router
app.include_router(onboarding_router)


# Auto-patched Multi-Channel Quests & Daily Journaling
from daily_quests_journal import router as quests_router
app.include_router(quests_router)


# Auto-patched Script Suggester (FORD, SPIN, BANT)
from script_suggester import router as script_router
app.include_router(script_router)


# Auto-patched Getcontact Hashtag Directory & Apollo Credits
from directory_search import router as directory_router
app.include_router(directory_router)

