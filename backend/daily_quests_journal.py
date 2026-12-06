from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional
from datetime import datetime
import re

router = APIRouter(prefix="/quests", tags=["Daily Quests, Giving Value Content & Journaling"])

class QuestProgressUpdate(BaseModel):
    user_id: str
    quest_code: str
    increment: int = 1
    note: Optional[str] = None

class ContentSchedulePayload(BaseModel):
    user_id: str
    platforms: List[str]          # ["Instagram", "TikTok", "LinkedIn", "X", "Threads", "YouTube Shorts"]
    content_pillar: str           # Misal: "Edukasi Industri", "Behind The Scene", "Studi Kasus Klien"
    hook_title: str
    key_value_points: str
    scheduled_date: str           # Format YYYY-MM-DD
    scheduled_time: str           # Format HH:MM (WIB)
    status: str = "SCHEDULED"     # SCHEDULED / PUBLISHED

class CanvasingEnrichmentPayload(BaseModel):
    user_id: str
    company_name: str
    industry: str
    area_location: str
    pic_name: Optional[str] = None
    pic_role: Optional[str] = None
    pic_whatsapp: Optional[str] = None
    pic_email: Optional[str] = None
    field_notes: Optional[str] = None

class DailyTargetConfig(BaseModel):
    user_id: str
    target_calls: int = 5
    target_wa: int = 15
    target_meetings: int = 2

class DailyJournalEntry(BaseModel):
    user_id: str
    mood: str
    calls_completed: int = 0
    wa_sent_or_replied: int = 0
    meetings_completed: int = 0
    target_calls: int = 5
    target_wa: int = 15
    target_meetings: int = 2
    wins_today: str
    challenges_today: str = ""
    gratitude_or_lesson: str = ""
    tomorrow_top_priority: str = ""

QUEST_DEFINITIONS = [
    {
        "code": "CONTENT_VALUE",
        "title": "Giving Value: Post & Jadwalkan Konten",
        "channel": "IG • TikTok • LinkedIn • X • Threads • Shorts",
        "target": 2,
        "xp_per_action": 40,
        "script_hint": "Bagikan 1 insight/tips industri tanpa hard-selling agar koneksi datang menghampiri."
    },
    {
        "code": "WA_SAPA",
        "title": "Sapa Teman Lama di WhatsApp",
        "channel": "WhatsApp",
        "target": 5,
        "xp_per_action": 20,
        "script_hint": "Kirim WA permisi hangat sebelum telepon tanpa agenda jualan."
    },
    {
        "code": "CALL_WARM",
        "title": "Telepon Silaturahmi & Follow-Up",
        "channel": "Phone Call",
        "target": 3,
        "xp_per_action": 35,
        "script_hint": "Tanyakan kabar pekerjaan & kondisi operasional mereka dengan empati."
    },
    {
        "code": "CANVASING",
        "title": "Canvasing Lapangan & Data Enrichment",
        "channel": "Offline Visit",
        "target": 2,
        "xp_per_action": 60,
        "script_hint": "Survey lokasi, catat PIC, WA, dan kebutuhan operasional (+Bonus XP Enrichment)."
    },
    {
        "code": "LI_GREET",
        "title": "Sapa Teman di LinkedIn",
        "channel": "LinkedIn DM",
        "target": 3,
        "xp_per_action": 20,
        "script_hint": "Komentari postingan terbaru mereka lalu kirim DM silaturahmi."
    },
    {
        "code": "LI_CONNECT",
        "title": "Connect Teman Baru Sesuai ICP",
        "channel": "LinkedIn Connect",
        "target": 5,
        "xp_per_action": 15,
        "script_hint": "Add note personal sesuai industri target ICP."
    },
    {
        "code": "IG_DM",
        "title": "Cold DM Instagram Target / Owner",
        "channel": "Instagram DM",
        "target": 5,
        "xp_per_action": 20,
        "script_hint": "Reply IG Story / postingan brand target dengan obrolan santai."
    },
    {
        "code": "TIKTOK_DM",
        "title": "Cold DM TikTok Creator / Bisnis",
        "channel": "TikTok DM",
        "target": 5,
        "xp_per_action": 20,
        "script_hint": "Apresiasi video terbaru mereka lalu sapa lewat DM."
    },
    {
        "code": "COLD_EMAIL",
        "title": "Kirim Cold Email ke Target ICP",
        "channel": "Email",
        "target": 5,
        "xp_per_action": 25,
        "script_hint": "Fokus 1 masalah spesifik industri mereka + ajakan diskusi 10 menit."
    }
]

USER_QUEST_STATE = {}
USER_TARGETS = {}
CONTENT_CALENDAR_LOGS = []
CANVASING_LOGS = []
USER_JOURNALS = []

@router.get("/daily/{user_id}")
def get_daily_quests(user_id: str):
    user_progress = USER_QUEST_STATE.setdefault(user_id, {
        "CONTENT_VALUE": 0,
        "WA_SAPA": 2,
        "CALL_WARM": 1,
        "CANVASING": 0,
        "LI_GREET": 0,
        "LI_CONNECT": 2,
        "IG_DM": 0,
        "TIKTOK_DM": 0,
        "COLD_EMAIL": 1,
    })
    targets = USER_TARGETS.setdefault(user_id, {
        "target_calls": 5,
        "target_wa": 15,
        "target_meetings": 2
    })

    result = []
    for q in QUEST_DEFINITIONS:
        done = user_progress.get(q["code"], 0)
        result.append({
            **q,
            "completed": done,
            "is_finished": done >= q["target"]
        })
    return {"user_id": user_id, "quests": result, "daily_targets": targets}

@router.post("/targets")
def update_daily_targets(payload: DailyTargetConfig):
    USER_TARGETS[payload.user_id] = {
        "target_calls": payload.target_calls,
        "target_wa": payload.target_wa,
        "target_meetings": payload.target_meetings
    }
    return {"status": "SUCCESS", "daily_targets": USER_TARGETS[payload.user_id]}

@router.post("/complete-step")
def complete_quest_step(payload: QuestProgressUpdate):
    user_progress = USER_QUEST_STATE.setdefault(payload.user_id, {})
    q_def = next((q for q in QUEST_DEFINITIONS if q["code"] == payload.quest_code), None)
    if not q_def:
        return {"status": "ERROR", "message": "Quest code tidak ditemukan"}

    current = user_progress.get(payload.quest_code, 0)
    new_val = min(q_def["target"], current + payload.increment)
    user_progress[payload.quest_code] = new_val

    xp_earned = q_def["xp_per_action"] * payload.increment
    if new_val == q_def["target"] and current < q_def["target"]:
        xp_earned += 30

    return {
        "status": "SUCCESS",
        "quest_code": payload.quest_code,
        "completed": new_val,
        "target": q_def["target"],
        "xp_earned": xp_earned
    }

@router.post("/content-calendar")
def schedule_giving_value_content(payload: ContentSchedulePayload):
    # Base +40 XP + 10 XP per platform tambahan (multi-channel repurposing bonus)
    platform_count = max(1, len(payload.platforms))
    xp_earned = 40 + ((platform_count - 1) * 10)

    user_progress = USER_QUEST_STATE.setdefault(payload.user_id, {})
    user_progress["CONTENT_VALUE"] = user_progress.get("CONTENT_VALUE", 0) + 1

    record = payload.model_dump()
    record["xp_earned"] = xp_earned
    record["created_at"] = datetime.utcnow().isoformat()
    CONTENT_CALENDAR_LOGS.insert(0, record)

    return {
        "status": "SUCCESS",
        "message": f"Konten Giving Value dijadwalkan di {platform_count} platform! +{xp_earned} XP.",
        "xp_earned": xp_earned,
        "schedule": record
    }

@router.get("/content-calendar/{user_id}")
def get_content_calendar(user_id: str):
    items = [c for c in CONTENT_CALENDAR_LOGS if c["user_id"] == user_id]
    return {"user_id": user_id, "schedules": items}

@router.post("/canvasing-enrichment")
def log_canvasing_with_enrichment(payload: CanvasingEnrichmentPayload):
    xp_earned = 60
    enrichment_details = ["Kunjungan Lapangan (+60 XP)"]

    if payload.pic_name and payload.pic_name.strip():
        xp_earned += 15
        enrichment_details.append("Nama PIC (+15 XP)")
    if payload.pic_role and payload.pic_role.strip():
        xp_earned += 10
        enrichment_details.append("Jabatan PIC (+10 XP)")
    if payload.pic_whatsapp and re.match(r"^(\+62|62|0)8[1-9][0-9]{7,11}$", re.sub(r"\D", "", payload.pic_whatsapp)):
        xp_earned += 25
        enrichment_details.append("WA PIC Tervalidasi (+25 XP)")
    if payload.pic_email and "@" in payload.pic_email:
        xp_earned += 20
        enrichment_details.append("Email PIC (+20 XP)")
    if payload.field_notes and len(payload.field_notes.strip()) >= 10:
        xp_earned += 15
        enrichment_details.append("Catatan Survey Kebutuhan (+15 XP)")

    user_progress = USER_QUEST_STATE.setdefault(payload.user_id, {})
    user_progress["CANVASING"] = user_progress.get("CANVASING", 0) + 1

    record = payload.model_dump()
    record["xp_earned"] = xp_earned
    record["enrichment_breakdown"] = enrichment_details
    record["visited_at"] = datetime.utcnow().isoformat()
    CANVASING_LOGS.insert(0, record)

    return {
        "status": "SUCCESS",
        "message": f"Data canvasing {payload.company_name} tersimpan! Total +{xp_earned} XP.",
        "xp_earned": xp_earned,
        "enrichment_breakdown": enrichment_details,
        "canvasing_record": record
    }

@router.post("/journal")
def save_daily_journal(entry: DailyJournalEntry):
    call_pct = min(100, int((entry.calls_completed / max(1, entry.target_calls)) * 100))
    wa_pct = min(100, int((entry.wa_sent_or_replied / max(1, entry.target_wa)) * 100))
    meet_pct = min(100, int((entry.meetings_completed / max(1, entry.target_meetings)) * 100))

    xp_earned = 45
    if call_pct >= 100 and wa_pct >= 100 and meet_pct >= 100:
        xp_earned += 50

    record = entry.model_dump()
    record["completion_summary"] = {
        "call_progress_pct": call_pct,
        "wa_progress_pct": wa_pct,
        "meeting_progress_pct": meet_pct,
    }
    record["created_at"] = datetime.utcnow().isoformat()
    record["xp_earned"] = xp_earned
    USER_JOURNALS.insert(0, record)

    return {
        "status": "SUCCESS",
        "message": f"Jurnal & laporan aktivitas tersimpan! +{xp_earned} XP ditambahkan.",
        "xp_earned": xp_earned,
        "entry": record
    }

@router.get("/journal/{user_id}")
def list_user_journals(user_id: str):
    items = [j for j in USER_JOURNALS if j["user_id"] == user_id]
    return {"user_id": user_id, "journals": items}
