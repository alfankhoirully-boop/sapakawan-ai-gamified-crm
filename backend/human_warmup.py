"""Anti-Doomscroll Daily Connection Quest with Permission-Based Pre-Call WA Chat."""

from __future__ import annotations

import json
import random
import re
from datetime import date, datetime, timezone
from typing import Dict, List, Optional, Tuple
from urllib.parse import quote

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field as PydanticField
from sqlmodel import Session, select

from database import get_session
from directory import compute_phone_hash, parse_tags_json
from gamification import award_xp
from models import (
    ChannelType,
    DailyWarmupQuest,
    GlobalContactProfile,
    Lead,
    LeadStage,
    MessageDirection,
    MessageLog,
    Salesperson,
    SubscriptionTier,
    WarmupQuestStatus,
)

router = APIRouter(prefix="/warmup", tags=["Daily Connection Quest"])

DAILY_QUEST_FREE_LIMIT = 3
DAILY_QUEST_PRO_LIMIT = 20
XP_SEND_PERMISSION = 10
XP_LOG_CALL = 30
XP_LIFE_BUSINESS_UPDATE = 20

PERMISSION_TEMPLATES: List[Dict[str, str]] = [
    {
        "id": "kontak_lama",
        "label": "Santai & Akrab — Teman Lama",
        "description": "Menyapa teman/rekan lama dengan tulus, nol nada jualan.",
        "template": (
            "Hai {sapaan} {nama_pic}! Ini {nama_sales} ({konteks}). "
            "Lagi kepikiran pengen rehat sejenak dari layar HP dan nyapa teman-teman lama. "
            "Serius, gak ada bahasan kerjaan atau jualan sama sekali—cuma pengen dengar kabar {sapaan} aja. "
            "Boleh aku telepon santai 5 menit nanti?"
        ),
    },
    {
        "id": "kenalan_event",
        "label": "Hangat — Kenalan Event / Komunitas",
        "description": "Menjaga silaturahmi dengan kenalan dari acara atau komunitas.",
        "template": (
            "Halo {sapaan} {nama_pic}, apa kabar? Ini {nama_sales} yang sempat ketemu waktu {konteks}. "
            "Lagi berusaha lebih sering ngobrol langsung biar gak kesepian mantengin sosmed terus hehe. "
            "Bukan mau nawarin apa-apa kok, murni pengen nyambung silaturahmi. Boleh call sebentar sore ini?"
        ),
    },
    {
        "id": "kontak_sibuk",
        "label": "Sopan & Ringan — Rekan Sibuk",
        "description": "Permisi singkat penuh empati untuk rekan yang jadwalnya padat.",
        "template": (
            "Permisi {sapaan} {nama_pic}, semoga harinya lagi lancar ya. Saya {nama_sales} ({konteks}). "
            "Tenang, ini bukan telepon penawaran atau pitching sama sekali—cuma pengen menyapa sebentar "
            "dan tanya kabar kesehatan {sapaan}. Kalau ada waktu senggang 3 menit, jam berapa saya boleh izin telepon?"
        ),
    },
    {
        "id": "business_owner",
        "label": "Empatik — Sesama Pengusaha / Profesional",
        "description": "Berbagi cerita ringan sesama pegiat usaha tanpa agenda komersial.",
        "template": (
            "Selamat pagi/siang {sapaan} {nama_pic}, saya {nama_sales} ({konteks}). "
            "Kadang di tengah kesibukan ngurus kerjaan/usaha rasanya butuh teman ngobrol sebentar. "
            "Sama sekali gak ada agenda jualan, pengen tukar kabar santai aja. "
            "Boleh saya izin telepon sebentar di sela waktu {sapaan}?"
        ),
    },
]

FOUR_PHASE_CALL_GUIDE: List[Dict[str, str]] = [
    {
        "id": "phase_1",
        "title": "1. Sapaan Hangat & Terima Kasih",
        "prompt": "Ucapkan terima kasih sudah meluangkan waktu ngobrol, dan pastikan suasananya santai seperti teman lama (nol agenda jualan).",
    },
    {
        "id": "phase_2",
        "title": "2. Tanya Kabar Pribadi & Keseharian",
        "prompt": "Tanyakan kesehatan, keluarga, hobi, atau hal seru yang lagi dijalani akhir-akhir ini dengan penuh perhatian.",
    },
    {
        "id": "phase_3",
        "title": "3. Dengarkan Cerita Usaha / Pekerjaan",
        "prompt": "Biarkan mereka bercerita soal kesibukan atau dinamika kerjaannya sekarang. Dengarkan dengan empatik tanpa menyela atau menawarkan produk.",
    },
    {
        "id": "phase_4",
        "title": "4. Titip Doa & Semangat Positif",
        "prompt": "Tutup obrolan dengan doa baik, tawarkan bantuan tulus jika ada relasi yang dibutuhkan, dan jaga hubungan tetap hangat.",
    },
]


class PermissionTemplateSchema(BaseModel):
    id: str
    label: str
    description: str
    template: str


class CallPhaseGuideSchema(BaseModel):
    id: str
    title: str
    prompt: str


class DailyQuestCardSchema(BaseModel):
    quest_id: int
    lead_id: int
    sales_id: int
    quest_date: date
    status: WarmupQuestStatus
    pic_name: str
    pic_role: Optional[str] = None
    company_name: Optional[str] = None
    whatsapp: Optional[str] = None
    whatsapp_international: Optional[str] = None
    sapaan: str
    nama_pic_short: str
    konteks: str
    community_tags: List[str] = []
    inferred_industry: Optional[str] = None
    city: Optional[str] = None
    rendered_templates: Dict[str, str]
    permission_template_id: Optional[str] = None
    permission_message_sent: Optional[str] = None
    permission_sent_at: Optional[datetime] = None
    suggested_call_time: Optional[str] = None
    last_permission_reply: Optional[str] = None
    call_logged_at: Optional[datetime] = None
    completed_phases: List[str] = []
    life_business_update: Optional[str] = None
    xp_earned: int = 0


class DailyQuestResponse(BaseModel):
    sales_id: int
    sales_name: str
    subscription_tier: str
    daily_limit: int
    total_xp: int
    badge: str
    streak_days: int
    quest_date: date
    completed_count: int
    permission_sent_count: int
    total_quests: int
    active_tag_filter: Optional[str] = None
    templates: List[PermissionTemplateSchema]
    four_phase_guide: List[CallPhaseGuideSchema]
    quests: List[DailyQuestCardSchema]


class SendPermissionRequest(BaseModel):
    quest_id: Optional[int] = None
    lead_id: Optional[int] = None
    sales_id: Optional[int] = None
    template_id: str = "kontak_lama"
    message: Optional[str] = None


class SendPermissionResponse(BaseModel):
    quest: DailyQuestCardSchema
    xp_earned: int
    new_total_xp: int
    new_badge: str
    whatsapp_url: Optional[str] = None


class LogCallRequest(BaseModel):
    quest_id: Optional[int] = None
    lead_id: Optional[int] = None
    sales_id: Optional[int] = None
    life_business_update: Optional[str] = None
    completed_phases: List[str] = PydanticField(default_factory=list)


class LogCallResponse(BaseModel):
    quest: DailyQuestCardSchema
    xp_earned: int
    xp_breakdown: Dict[str, int]
    new_total_xp: int
    new_badge: str


def _extract_sapaan_and_name(pic_name: Optional[str]) -> Tuple[str, str]:
    raw = (pic_name or "Teman").strip()
    lower = raw.lower()
    for prefix, sapaan in (
        ("bapak ", "Bapak"),
        ("pak ", "Pak"),
        ("ibu ", "Ibu"),
        ("bu ", "Bu"),
        ("mas ", "Mas"),
        ("mbak ", "Mbak"),
        ("kak ", "Kak"),
        ("dr. ", "Dr."),
    ):
        if lower.startswith(prefix):
            short_name = raw[len(prefix) :].strip() or raw
            return sapaan, short_name
    return "Kak/Pak/Bu", raw


def _format_whatsapp_international(phone: Optional[str]) -> Optional[str]:
    if not phone:
        return None
    digits = re.sub(r"\D", "", phone)
    if not digits:
        return None
    if digits.startswith("0"):
        digits = "62" + digits[1:]
    elif not digits.startswith("62"):
        digits = "62" + digits
    return digits


def _build_whatsapp_url(phone: Optional[str], message: str) -> Optional[str]:
    intl = _format_whatsapp_international(phone)
    if not intl:
        return None
    return f"https://wa.me/{intl}?text={quote(message)}"


def _build_context(lead: Lead) -> str:
    if lead.company_name and lead.pic_role:
        return f"kenalan di {lead.company_name}"
    if lead.company_name:
        return f"dari {lead.company_name}"
    if lead.notes:
        return lead.notes.strip()[:50]
    return "teman lama di kontak HP"


def _render_templates_for_lead(lead: Lead, salesperson: Salesperson) -> Dict[str, str]:
    sapaan, nama_pic_short = _extract_sapaan_and_name(lead.pic_name)
    konteks = _build_context(lead)
    rendered: Dict[str, str] = {}
    for tpl in PERMISSION_TEMPLATES:
        rendered[tpl["id"]] = tpl["template"].format(
            sapaan=sapaan,
            nama_pic=nama_pic_short,
            nama_sales=salesperson.name,
            konteks=konteks,
        )
    return rendered


def _parse_completed_phases(raw: Optional[str]) -> List[str]:
    if not raw:
        return []
    try:
        parsed = json.loads(raw)
        if isinstance(parsed, list):
            return [str(x) for x in parsed]
    except json.JSONDecodeError:
        pass
    return [p.strip() for p in raw.split(",") if p.strip()]


def _lookup_community_intel(
    session: Session, lead: Lead
) -> Tuple[List[str], Optional[str], Optional[str]]:
    tags: List[str] = []
    industry: Optional[str] = None
    city: Optional[str] = None

    if lead.whatsapp:
        p_hash = compute_phone_hash(lead.whatsapp)
        prof = session.exec(
            select(GlobalContactProfile).where(GlobalContactProfile.phone_hash == p_hash)
        ).first()
        if prof is not None:
            tags = parse_tags_json(prof.aggregated_tags)
            industry = prof.inferred_industry
            city = prof.city

    if not tags:
        if lead.pic_role:
            tags.append(lead.pic_role)
        if lead.company_name:
            tags.append(lead.company_name)
    return tags, industry, city


def _to_card_schema(
    session: Session, quest: DailyWarmupQuest, lead: Lead, salesperson: Salesperson
) -> DailyQuestCardSchema:
    sapaan, nama_pic_short = _extract_sapaan_and_name(lead.pic_name)
    community_tags, inferred_industry, city = _lookup_community_intel(session, lead)
    return DailyQuestCardSchema(
        quest_id=quest.id,  # type: ignore[arg-type]
        lead_id=lead.id,  # type: ignore[arg-type]
        sales_id=salesperson.id,  # type: ignore[arg-type]
        quest_date=quest.quest_date,
        status=quest.status,
        pic_name=lead.pic_name or f"Teman #{lead.id}",
        pic_role=lead.pic_role,
        company_name=lead.company_name,
        whatsapp=lead.whatsapp,
        whatsapp_international=_format_whatsapp_international(lead.whatsapp),
        sapaan=sapaan,
        nama_pic_short=nama_pic_short,
        konteks=_build_context(lead),
        community_tags=community_tags,
        inferred_industry=inferred_industry,
        city=city,
        rendered_templates=_render_templates_for_lead(lead, salesperson),
        permission_template_id=quest.permission_template_id,
        permission_message_sent=quest.permission_message_sent,
        permission_sent_at=quest.permission_sent_at,
        suggested_call_time=quest.suggested_call_time,
        last_permission_reply=quest.last_permission_reply,
        call_logged_at=quest.call_logged_at,
        completed_phases=_parse_completed_phases(quest.completed_phases),
        life_business_update=quest.life_business_update,
        xp_earned=quest.xp_earned,
    )


def _get_daily_limit(salesperson: Salesperson) -> int:
    return (
        DAILY_QUEST_PRO_LIMIT
        if salesperson.subscription_tier == SubscriptionTier.PRO
        else DAILY_QUEST_FREE_LIMIT
    )


def _ensure_daily_quests(
    session: Session, salesperson: Salesperson, today: date
) -> List[DailyWarmupQuest]:
    limit = _get_daily_limit(salesperson)
    existing = list(
        session.exec(
            select(DailyWarmupQuest)
            .where(
                DailyWarmupQuest.sales_id == salesperson.id,
                DailyWarmupQuest.quest_date == today,
            )
            .order_by(DailyWarmupQuest.id.asc())
        ).all()
    )
    if len(existing) >= limit:
        return existing[:limit]

    existing_lead_ids = {q.lead_id for q in existing}
    own_leads = list(
        session.exec(
            select(Lead)
            .where(
                Lead.tenant_id == salesperson.tenant_id,
                Lead.assigned_sales_id == salesperson.id,
            )
            .order_by(Lead.id.asc())
        ).all()
    )
    other_leads = list(
        session.exec(
            select(Lead)
            .where(
                Lead.tenant_id == salesperson.tenant_id,
                Lead.assigned_sales_id != salesperson.id,
            )
            .order_by(Lead.id.asc())
        ).all()
    )

    candidates = [l for l in (own_leads + other_leads) if l.id not in existing_lead_ids]
    if salesperson.subscription_tier == SubscriptionTier.FREE and len(candidates) > limit:
        # Pick random contacts daily (seeded per salesperson+date so it stays consistent within the day)
        rng = random.Random(f"{salesperson.id}-{today.isoformat()}")
        candidates = rng.sample(candidates, k=min(limit - len(existing), len(candidates)))

    needed = limit - len(existing)
    for lead in candidates[:needed]:
        quest = DailyWarmupQuest(
            tenant_id=salesperson.tenant_id,
            sales_id=salesperson.id,  # type: ignore[arg-type]
            lead_id=lead.id,  # type: ignore[arg-type]
            quest_date=today,
            status=WarmupQuestStatus.READY_TO_ASK,
        )
        session.add(quest)
        existing.append(quest)

    if candidates[:needed]:
        session.commit()
        for q in existing:
            session.refresh(q)

    return existing[:limit]


def _resolve_quest(
    session: Session,
    quest_id: Optional[int],
    lead_id: Optional[int],
    sales_id: Optional[int],
) -> DailyWarmupQuest:
    if quest_id is not None:
        quest = session.get(DailyWarmupQuest, quest_id)
        if not quest:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Warmup quest with id {quest_id} not found",
            )
        return quest

    if lead_id is not None:
        today = datetime.now(timezone.utc).date()
        statement = select(DailyWarmupQuest).where(
            DailyWarmupQuest.lead_id == lead_id,
            DailyWarmupQuest.quest_date == today,
        )
        if sales_id is not None:
            statement = statement.where(DailyWarmupQuest.sales_id == sales_id)
        quest = session.exec(statement).first()
        if quest:
            return quest

        lead = session.get(Lead, lead_id)
        if not lead:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Lead with id {lead_id} not found",
            )
        target_sales_id = sales_id or lead.assigned_sales_id
        if target_sales_id is None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="sales_id must be provided when lead has no assigned salesperson",
            )
        quest = DailyWarmupQuest(
            tenant_id=lead.tenant_id,
            sales_id=target_sales_id,
            lead_id=lead_id,
            quest_date=today,
            status=WarmupQuestStatus.READY_TO_ASK,
        )
        session.add(quest)
        session.commit()
        session.refresh(quest)
        return quest

    raise HTTPException(
        status_code=status.HTTP_400_BAD_REQUEST,
        detail="Provide either quest_id or lead_id",
    )


@router.get("/templates", response_model=List[PermissionTemplateSchema])
def get_permission_templates() -> List[PermissionTemplateSchema]:
    """Return the 4 warm, human-first, no-pitch WhatsApp pre-call permission templates."""
    return [PermissionTemplateSchema(**tpl) for tpl in PERMISSION_TEMPLATES]


@router.get("/daily-quest", response_model=DailyQuestResponse)
def get_daily_call_quest(
    sales_id: int = Query(default=1),
    tag: Optional[str] = Query(default=None),
    session: Session = Depends(get_session),
) -> DailyQuestResponse:
    """Return today's Daily Connection Quest (max 3 random for FREE, up to 20 with tag filter for PRO)."""
    salesperson = session.get(Salesperson, sales_id)
    if not salesperson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Salesperson with id {sales_id} not found",
        )

    cleaned_tag = tag.strip() if tag and tag.strip() else None
    if cleaned_tag and salesperson.subscription_tier != SubscriptionTier.PRO:
        raise HTTPException(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            detail="Filter misi berdasarkan profesi/tag komunitas hanya tersedia untuk pengguna PRO.",
        )

    today = datetime.now(timezone.utc).date()
    quests = _ensure_daily_quests(session, salesperson, today)

    cards: List[DailyQuestCardSchema] = []
    for quest in quests:
        lead = session.get(Lead, quest.lead_id)
        if lead:
            card = _to_card_schema(session, quest, lead, salesperson)
            if cleaned_tag:
                haystack = " ".join(
                    [
                        *card.community_tags,
                        card.pic_role or "",
                        card.inferred_industry or "",
                        card.company_name or "",
                    ]
                ).lower()
                if cleaned_tag.lower() not in haystack:
                    continue
            cards.append(card)

    completed_count = sum(
        1 for c in cards if c.status == WarmupQuestStatus.CALL_COMPLETED
    )
    permission_sent_count = sum(
        1
        for c in cards
        if c.status
        in {
            WarmupQuestStatus.PERMISSION_SENT,
            WarmupQuestStatus.READY_TO_CALL,
            WarmupQuestStatus.CALL_COMPLETED,
        }
    )

    return DailyQuestResponse(
        sales_id=salesperson.id,  # type: ignore[arg-type]
        sales_name=salesperson.name,
        subscription_tier=salesperson.subscription_tier.value,
        daily_limit=_get_daily_limit(salesperson),
        total_xp=salesperson.total_xp,
        badge=salesperson.badge,
        streak_days=salesperson.streak_days,
        quest_date=today,
        completed_count=completed_count,
        permission_sent_count=permission_sent_count,
        total_quests=len(cards),
        active_tag_filter=cleaned_tag,
        templates=[PermissionTemplateSchema(**t) for t in PERMISSION_TEMPLATES],
        four_phase_guide=[CallPhaseGuideSchema(**p) for p in FOUR_PHASE_CALL_GUIDE],
        quests=cards,
    )


@router.post("/send-permission", response_model=SendPermissionResponse)
def send_pre_call_permission(
    payload: SendPermissionRequest,
    session: Session = Depends(get_session),
) -> SendPermissionResponse:
    """Log WA permission-before-call chat, transition READY_TO_ASK -> PERMISSION_SENT, and award +10 XP."""
    quest = _resolve_quest(session, payload.quest_id, payload.lead_id, payload.sales_id)
    lead = session.get(Lead, quest.lead_id)
    salesperson = session.get(Salesperson, quest.sales_id)
    if not lead or not salesperson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Associated lead or salesperson not found",
        )

    rendered_map = _render_templates_for_lead(lead, salesperson)
    template_id = payload.template_id if payload.template_id in rendered_map else "kontak_lama"
    final_message = (payload.message or "").strip() or rendered_map[template_id]

    xp_earned = 0
    if quest.status == WarmupQuestStatus.READY_TO_ASK:
        xp_earned = XP_SEND_PERMISSION
        quest.status = WarmupQuestStatus.PERMISSION_SENT
        quest.xp_earned += xp_earned
        award_xp(session, salesperson.id, xp_earned)

    quest.permission_template_id = template_id
    quest.permission_message_sent = final_message
    quest.permission_sent_at = datetime.now(timezone.utc)
    session.add(quest)

    msg_log = MessageLog(
        lead_id=lead.id,  # type: ignore[arg-type]
        channel=ChannelType.WHATSAPP,
        direction=MessageDirection.OUTBOUND,
        content=final_message,
        is_ai_generated=False,
    )
    session.add(msg_log)

    if lead.stage == LeadStage.NEW:
        lead.stage = LeadStage.WARM_UP
        session.add(lead)

    session.commit()
    session.refresh(quest)
    session.refresh(salesperson)

    return SendPermissionResponse(
        quest=_to_card_schema(session, quest, lead, salesperson),
        xp_earned=xp_earned,
        new_total_xp=salesperson.total_xp,
        new_badge=salesperson.badge,
        whatsapp_url=_build_whatsapp_url(lead.whatsapp, final_message),
    )


@router.post("/log-call", response_model=LogCallResponse)
def log_humanized_call(
    payload: LogCallRequest,
    session: Session = Depends(get_session),
) -> LogCallResponse:
    """Log completed warm-up call (+30 XP) and life/business update (+20 XP) after permission is sent."""
    quest = _resolve_quest(session, payload.quest_id, payload.lead_id, payload.sales_id)
    if quest.status in {
        WarmupQuestStatus.READY_TO_ASK,
        WarmupQuestStatus.PERMISSION_DEFERRED,
    }:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Kirim WA Permisi terlebih dahulu sebelum mencatat hasil telepon (izin telepon belum aktif).",
        )

    lead = session.get(Lead, quest.lead_id)
    salesperson = session.get(Salesperson, quest.sales_id)
    if not lead or not salesperson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Associated lead or salesperson not found",
        )

    cleaned_note = (payload.life_business_update or "").strip()
    breakdown: Dict[str, int] = {}

    if quest.status in {
        WarmupQuestStatus.PERMISSION_SENT,
        WarmupQuestStatus.READY_TO_CALL,
    }:
        breakdown["call_completed"] = XP_LOG_CALL
        if cleaned_note:
            breakdown["life_business_update"] = XP_LIFE_BUSINESS_UPDATE
        quest.status = WarmupQuestStatus.CALL_COMPLETED
    elif quest.status == WarmupQuestStatus.CALL_COMPLETED:
        if cleaned_note and not (quest.life_business_update or "").strip():
            breakdown["life_business_update"] = XP_LIFE_BUSINESS_UPDATE

    xp_earned = sum(breakdown.values())
    if xp_earned > 0:
        quest.xp_earned += xp_earned
        award_xp(session, salesperson.id, xp_earned)

    if cleaned_note:
        quest.life_business_update = cleaned_note
        existing_notes = (lead.notes or "").strip()
        update_entry = f"[Obrolan Hangat {quest.quest_date.isoformat()}] {cleaned_note}"
        lead.notes = f"{existing_notes}\n{update_entry}".strip() if existing_notes else update_entry
        session.add(lead)

    if payload.completed_phases:
        quest.completed_phases = json.dumps(payload.completed_phases)

    quest.call_logged_at = datetime.now(timezone.utc)
    session.add(quest)
    session.commit()
    session.refresh(quest)
    session.refresh(salesperson)

    return LogCallResponse(
        quest=_to_card_schema(session, quest, lead, salesperson),
        xp_earned=xp_earned,
        xp_breakdown=breakdown,
        new_total_xp=salesperson.total_xp,
        new_badge=salesperson.badge,
    )
