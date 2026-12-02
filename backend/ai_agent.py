"""Autonomous offline auto-responder and appointment booking agent."""

from __future__ import annotations

import os
import re
from contextvars import ContextVar
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Optional, Tuple

from fastapi import APIRouter, Depends, HTTPException, status
from sqlmodel import Session, select

from database import engine, get_session
from gamification import award_xp, enforce_pro_or_trial, get_meeting_xp
from models import (
    Appointment,
    AppointmentStatus,
    DailyWarmupQuest,
    IncomingMessageRequest,
    IncomingMessageResponse,
    Lead,
    LeadStage,
    MeetingType,
    MessageDirection,
    MessageLog,
    Salesperson,
    WarmupQuestStatus,
)
from notifications import (
    classify_permission_reply_intent,
    send_high_priority_push_notification,
)

router = APIRouter(tags=["AI Auto-Responder & Booking"])

# ContextVar allows Gemini tool functions with fixed signatures to share the active DB session.
_active_session_var: ContextVar[Optional[Session]] = ContextVar(
    "_active_session_var", default=None
)

STANDARD_SLOTS = ["10:00", "14:00", "16:00"]

DUMMY_PRODUCT_CATALOG = """
Katalog Produk OmniPulse AI CRM SaaS:
1. Paket Starter (Rp 499.000/bulan): Hingga 5 sales, Gamified Lead Tracker, WhatsApp & Email Outreach, Phonebook Warm-Up.
2. Paket Growth (Rp 1.499.000/bulan - Terpopuler): Hingga 20 sales, Omnichannel (WA, Email, LinkedIn, IG, TikTok, Marketplace), Autonomous Offline AI Auto-Responder & Auto-Booking Google Meet/Visit.
3. Paket Enterprise (Custom mulai Rp 4.500.000/bulan): Unlimited sales, Multi-Tenant, PostgreSQL Dedicated, Custom AI Knowledge Base & ERP Integration.
Promo Demo: Gratis uji coba 14 hari + sesi onboarding 30 menit (Online Meet atau Kunjungan Offline area Jabodetabek).
""".strip()


def _parse_int_id(value: str, field_name: str) -> int:
    try:
        return int(str(value).strip())
    except (TypeError, ValueError) as exc:
        raise ValueError(f"Invalid {field_name}: {value}") from exc


def _parse_meeting_type(meeting_type: str) -> MeetingType:
    normalized = (meeting_type or "ONLINE_MEET").strip().upper()
    if "OFFLINE" in normalized or "VISIT" in normalized:
        return MeetingType.OFFLINE_VISIT
    return MeetingType.ONLINE_MEET


def _get_session_or_create() -> Tuple[Session, bool]:
    ctx_session = _active_session_var.get()
    if ctx_session is not None:
        return ctx_session, False
    return Session(engine), True


def check_sales_availability(
    sales_id: str, date_str: str, meeting_type: str
) -> Dict[str, Any]:
    """Check available time slots for a salesperson on a given date (YYYY-MM-DD)."""
    session, should_close = _get_session_or_create()
    try:
        sid = _parse_int_id(sales_id, "sales_id")
        try:
            target_date = datetime.strptime(date_str.strip()[:10], "%Y-%m-%d").date()
        except ValueError:
            target_date = (datetime.now(timezone.utc) + timedelta(days=1)).date()

        existing = session.exec(
            select(Appointment).where(
                Appointment.sales_id == sid,
                Appointment.status == AppointmentStatus.CONFIRMED,
            )
        ).all()

        booked_hhmm = {
            appt.scheduled_time.strftime("%H:%M")
            for appt in existing
            if appt.scheduled_time.date() == target_date
        }
        available_slots = [slot for slot in STANDARD_SLOTS if slot not in booked_hhmm]
        if not available_slots:
            available_slots = []

        return {
            "sales_id": str(sid),
            "date": target_date.isoformat(),
            "meeting_type": _parse_meeting_type(meeting_type).value,
            "available_slots": available_slots,
        }
    finally:
        if should_close:
            session.close()


def book_appointment(
    lead_id: str, sales_id: str, datetime_iso: str, meeting_type: str
) -> Dict[str, Any]:
    """Book a confirmed meeting, update lead stage to MEETING_BOOKED, and award XP."""
    session, should_close = _get_session_or_create()
    try:
        lid = _parse_int_id(lead_id, "lead_id")
        sid = _parse_int_id(sales_id, "sales_id")
        m_type = _parse_meeting_type(meeting_type)

        lead = session.get(Lead, lid)
        if not lead:
            return {"status": "error", "message": f"Lead {lid} not found"}

        salesperson = session.get(Salesperson, sid)
        if not salesperson:
            return {"status": "error", "message": f"Salesperson {sid} not found"}

        try:
            scheduled_dt = datetime.fromisoformat(datetime_iso.replace("Z", "+00:00"))
        except ValueError:
            tomorrow = (datetime.now(timezone.utc) + timedelta(days=1)).date()
            scheduled_dt = datetime(
                tomorrow.year, tomorrow.month, tomorrow.day, 10, 0, tzinfo=timezone.utc
            )

        if m_type == MeetingType.ONLINE_MEET:
            link_or_loc = "https://meet.google.com/abc-defg-hij"
        else:
            company_label = lead.company_name or "Kantor Klien"
            link_or_loc = f"Kunjungan Offline - {company_label}"

        appointment = Appointment(
            lead_id=lid,
            sales_id=sid,
            meeting_type=m_type,
            scheduled_time=scheduled_dt,
            meeting_link_or_location=link_or_loc,
            status=AppointmentStatus.CONFIRMED,
        )
        session.add(appointment)

        lead.stage = LeadStage.MEETING_BOOKED
        session.add(lead)

        xp_reward = get_meeting_xp(m_type)
        award_xp(session, sid, xp_reward)
        session.flush()
        session.refresh(appointment)
        session.refresh(salesperson)

        return {
            "status": "CONFIRMED",
            "appointment_id": appointment.id,
            "lead_id": lid,
            "sales_id": sid,
            "meeting_type": m_type.value,
            "scheduled_time": scheduled_dt.isoformat(),
            "meeting_link_or_location": link_or_loc,
            "xp_awarded": xp_reward,
            "new_total_xp": salesperson.total_xp,
            "new_badge": salesperson.badge,
        }
    finally:
        if should_close:
            session.close()


def _extract_requested_time_and_type(
    message: str,
) -> Tuple[str, str, MeetingType, bool]:
    """Parse date, slot hour, meeting type, and whether user specified a concrete time."""
    lower = message.lower()

    if any(kw in lower for kw in ("offline", "visit", "kunjungan", "datang", "ketemu langsung")):
        meeting_type = MeetingType.OFFLINE_VISIT
    else:
        meeting_type = MeetingType.ONLINE_MEET

    today = datetime.now(timezone.utc).date()
    date_match = re.search(r"\b(\d{4}-\d{2}-\d{2})\b", lower)
    if date_match:
        date_str = date_match.group(1)
    elif "lusa" in lower:
        date_str = (today + timedelta(days=2)).isoformat()
    elif "hari ini" in lower or "today" in lower:
        date_str = today.isoformat()
    else:
        date_str = (today + timedelta(days=1)).isoformat()

    time_match = re.search(r"(?:jam|pukul|at)?\s*(\d{1,2})[:.](\d{2})", lower)
    hour_only_match = re.search(r"(?:jam|pukul)\s*(\d{1,2})\b", lower)

    chosen_slot: Optional[str] = None
    if time_match:
        hh = int(time_match.group(1))
        mm = int(time_match.group(2))
        if 0 <= hh <= 23 and 0 <= mm <= 59:
            chosen_slot = f"{hh:02d}:{mm:02d}"
    elif hour_only_match:
        hh = int(hour_only_match.group(1))
        if 0 <= hh <= 23:
            chosen_slot = f"{hh:02d}:00"

    has_concrete_time = chosen_slot is not None
    return date_str, chosen_slot or "10:00", meeting_type, has_concrete_time


def _run_offline_simulation_agent(
    lead: Lead, salesperson: Salesperson, incoming_text: str
) -> Tuple[str, List[str], Optional[Dict[str, Any]]]:
    """Deterministic intelligent fallback when GEMINI_API_KEY is not configured or unavailable."""
    lower = incoming_text.lower()
    pic = lead.pic_name or "Bapak/Ibu"
    tool_calls: List[str] = []
    booking_result: Optional[Dict[str, Any]] = None

    booking_keywords = (
        "meeting",
        "meet",
        "jadwal",
        "ketemu",
        "demo",
        "call",
        "zoom",
        "google meet",
        "visit",
        "kunjungan",
        "book",
        "diskusi",
        "jam",
        "besok",
    )
    pricing_keywords = ("harga", "paket", "biaya", "price", "fitur", "produk", "promo", "trial")

    wants_meeting = any(kw in lower for kw in booking_keywords)
    asks_catalog = any(kw in lower for kw in pricing_keywords)

    if wants_meeting:
        date_str, requested_slot, meeting_type, has_concrete_time = (
            _extract_requested_time_and_type(incoming_text)
        )
        avail = check_sales_availability(
            str(salesperson.id), date_str, meeting_type.value
        )
        tool_calls.append("check_sales_availability")
        slots: List[str] = avail.get("available_slots", [])

        # Book automatically when user specifies a time or explicitly asks to confirm/book
        explicit_confirm = any(
            kw in lower for kw in ("boleh", "setuju", "oke", "ok", "yuk", "book", "konfirmasi", "jadi")
        )
        if has_concrete_time or explicit_confirm:
            selected_slot = (
                requested_slot
                if requested_slot in slots or not slots
                else slots[0]
            )
            datetime_iso = f"{avail['date']}T{selected_slot}:00+07:00"
            booking_result = book_appointment(
                str(lead.id),
                str(salesperson.id),
                datetime_iso,
                meeting_type.value,
            )
            tool_calls.append("book_appointment")

            if booking_result.get("status") == "CONFIRMED":
                loc = booking_result["meeting_link_or_location"]
                reply = (
                    f"Halo {pic}, terima kasih telah menghubungi kami! "
                    f"Saat ini {salesperson.name} sedang offline, namun saya sudah menjadwalkan "
                    f"{meeting_type.value.replace('_', ' ').title()} pada {avail['date']} pukul {selected_slot} WIB.\n"
                    f"Detail lokasi/tautan: {loc}\n"
                    f"Sampai jumpa di sesi diskusi!"
                )
                return reply, tool_calls, booking_result

        slot_text = ", ".join(slots) if slots else "10:00, 14:00, 16:00"
        reply = (
            f"Halo {pic}, saat ini {salesperson.name} sedang offline, namun saya bisa bantu jadwalkan sesi "
            f"{meeting_type.value.replace('_', ' ').lower()} untuk tanggal {avail['date']}. "
            f"Slot jam yang tersedia adalah: {slot_text} WIB. Jam berapa yang paling nyaman untuk Anda?"
        )
        return reply, tool_calls, None

    if asks_catalog:
        reply = (
            f"Halo {pic}, terima kasih atas pertanyaannya! Saat ini {salesperson.name} sedang offline, "
            f"berikut informasi singkat layanan kami:\n\n{DUMMY_PRODUCT_CATALOG}\n\n"
            f"Apakah Anda tertarik menjadwalkan demo singkat (Online Meet / Kunjungan Offline) untuk tim "
            f"{lead.company_name or 'Anda'}?"
        )
        return reply, tool_calls, None

    reply = (
        f"Halo {pic}, terima kasih pesan Anda sudah kami terima! Saat ini {salesperson.name} sedang offline "
        f"dan akan segera menindaklanjuti. Jika Anda ingin info paket harga atau langsung menjadwalkan "
        f"demo/meeting (tersedia slot 10:00, 14:00, 16:00), silakan balas pesan ini ya!"
    )
    return reply, tool_calls, None


def _run_gemini_agent(
    lead: Lead, salesperson: Salesperson, incoming_text: str
) -> Tuple[str, List[str], Optional[Dict[str, Any]]]:
    """Execute Gemini function-calling agent using google-genai SDK."""
    from google import genai
    from google.genai import types

    api_key = os.getenv("GEMINI_API_KEY", "").strip()
    if not api_key or api_key.lower().startswith("your_"):
        return _run_offline_simulation_agent(lead, salesperson, incoming_text)

    executed_tools: List[str] = []
    latest_booking: Optional[Dict[str, Any]] = None

    def tool_check_sales_availability(
        sales_id: str, date_str: str, meeting_type: str
    ) -> Dict[str, Any]:
        """Cek slot jam tersedia untuk salesperson pada tanggal YYYY-MM-DD."""
        executed_tools.append("check_sales_availability")
        return check_sales_availability(sales_id, date_str, meeting_type)

    def tool_book_appointment(
        lead_id: str, sales_id: str, datetime_iso: str, meeting_type: str
    ) -> Dict[str, Any]:
        """Simpan jadwal meeting (ONLINE_MEET atau OFFLINE_VISIT) untuk lead dan salesperson."""
        nonlocal latest_booking
        executed_tools.append("book_appointment")
        result = book_appointment(lead_id, sales_id, datetime_iso, meeting_type)
        if result.get("status") == "CONFIRMED":
            latest_booking = result
        return result

    # Expose exact expected names for Gemini tool declarations
    tool_check_sales_availability.__name__ = "check_sales_availability"
    tool_book_appointment.__name__ = "book_appointment"

    today_str = datetime.now(timezone.utc).date().isoformat()
    system_prompt = (
        f"Kamu adalah asisten AI Sales CRM yang mewakili {salesperson.name} saat sedang offline. "
        f"Jawablah prospek secara ramah, profesional, dan ringkas dalam bahasa Indonesia.\n"
        f"Info prospek: lead_id={lead.id}, pic_name={lead.pic_name}, company={lead.company_name}.\n"
        f"Info sales: sales_id={salesperson.id}, nama={salesperson.name}. Tanggal hari ini: {today_str}.\n"
        f"Gunakan data katalog berikut jika ditanya produk/harga:\n{DUMMY_PRODUCT_CATALOG}\n"
        f"Jika prospek mengajak diskusi/meeting, panggil check_sales_availability terlebih dahulu. "
        f"Jika prospek sudah menyebutkan waktu atau meminta langsung booking, panggil book_appointment "
        f"dengan meeting_type ONLINE_MEET atau OFFLINE_VISIT lalu sertakan link/lokasi di balasan."
    )

    try:
        client = genai.Client(api_key=api_key)
        model_name = os.getenv("GEMINI_MODEL", "gemini-2.5-flash")
        response = client.models.generate_content(
            model=model_name,
            contents=incoming_text,
            config=types.GenerateContentConfig(
                system_instruction=system_prompt,
                tools=[tool_check_sales_availability, tool_book_appointment],
                temperature=0.3,
            ),
        )
        reply_text = (response.text or "").strip()
        if not reply_text:
            return _run_offline_simulation_agent(lead, salesperson, incoming_text)
        return reply_text, executed_tools, latest_booking
    except Exception:
        # Graceful fallback so transient network or invalid API key errors never break webhook
        return _run_offline_simulation_agent(lead, salesperson, incoming_text)


@router.get("/appointments", response_model=List[Appointment])
def list_appointments(
    sales_id: Optional[int] = None,
    lead_id: Optional[int] = None,
    session: Session = Depends(get_session),
) -> List[Appointment]:
    """List scheduled appointments, optionally filtered by sales_id or lead_id."""
    statement = select(Appointment)
    if sales_id is not None:
        statement = statement.where(Appointment.sales_id == sales_id)
    if lead_id is not None:
        statement = statement.where(Appointment.lead_id == lead_id)
    return list(session.exec(statement).all())


@router.post("/webhook/incoming-message", response_model=IncomingMessageResponse)
def handle_incoming_message(
    payload: IncomingMessageRequest, session: Session = Depends(get_session)
) -> IncomingMessageResponse:
    """Log an inbound prospect message and run autonomous AI reply/booking if sales is offline."""
    lead = session.get(Lead, payload.lead_id)
    if not lead:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Lead with id {payload.lead_id} not found",
        )

    inbound_log = MessageLog(
        lead_id=lead.id,  # type: ignore[arg-type]
        channel=payload.channel,
        direction=MessageDirection.INBOUND,
        content=payload.message,
        is_ai_generated=False,
    )
    session.add(inbound_log)

    if lead.stage in {LeadStage.NEW, LeadStage.WARM_UP, LeadStage.OUTREACH_SENT}:
        lead.stage = LeadStage.REPLIED
        session.add(lead)

    salesperson = (
        session.get(Salesperson, lead.assigned_sales_id)
        if lead.assigned_sales_id is not None
        else None
    )
    if salesperson is None:
        salesperson = session.exec(
            select(Salesperson).where(Salesperson.tenant_id == lead.tenant_id)
        ).first()

    # Check if this lead has an active warm-up quest awaiting pre-call permission reply.
    active_permission_quest = session.exec(
        select(DailyWarmupQuest)
        .where(
            DailyWarmupQuest.lead_id == lead.id,
            DailyWarmupQuest.status.in_(
                [
                    WarmupQuestStatus.PERMISSION_SENT,
                    WarmupQuestStatus.PERMISSION_DEFERRED,
                ]
            ),
        )
        .order_by(DailyWarmupQuest.id.desc())
    ).first()

    if active_permission_quest is not None:
        # Never trigger Offline Auto-Reply when prospect is replying to a WA pre-call permission chat.
        classification = classify_permission_reply_intent(payload.message)
        intent = classification["intent"] or "PERMISSION_DEFERRED"
        suggested_time = classification.get("suggested_call_time")

        active_permission_quest.last_permission_reply = payload.message
        if suggested_time:
            active_permission_quest.suggested_call_time = suggested_time

        push_result: Optional[Dict[str, Any]] = None
        if intent == "PERMISSION_GRANTED":
            active_permission_quest.status = WarmupQuestStatus.READY_TO_CALL
            quest_sales = (
                session.get(Salesperson, active_permission_quest.sales_id)
                or salesperson
            )
            pic_label = lead.pic_name or f"Lead #{lead.id}"
            time_suffix = (
                f" (Saran jam telepon: {suggested_time})" if suggested_time else ""
            )
            push_result = send_high_priority_push_notification(
                device_token=quest_sales.fcm_device_token if quest_sales else None,
                title="IZIN TELEPON DITERIMA",
                body=f"{pic_label} membalas WA permisi Anda{time_suffix}. Ketuk untuk mulai telepon!",
                data={
                    "screen": "daily_call_quest",
                    "action": "OPEN_CALL_GUIDE",
                    "badge": "IZIN TELEPON DITERIMA",
                    "quest_id": str(active_permission_quest.id),
                    "lead_id": str(lead.id),
                    "pic_name": pic_label,
                    "suggested_call_time": suggested_time or "",
                },
            )
        else:
            active_permission_quest.status = WarmupQuestStatus.PERMISSION_DEFERRED

        session.add(active_permission_quest)
        session.commit()
        session.refresh(inbound_log)
        session.refresh(active_permission_quest)

        return IncomingMessageResponse(
            inbound_message=inbound_log,
            sales_is_online=True if salesperson is None else salesperson.is_online,
            ai_replied=False,
            warmup_intent=intent,
            warmup_status=active_permission_quest.status.value,
            suggested_call_time=active_permission_quest.suggested_call_time,
            push_notification=push_result,
        )

    # If salesperson is online or none exists, do not auto-reply with AI
    if salesperson is None or salesperson.is_online:
        session.commit()
        session.refresh(inbound_log)
        return IncomingMessageResponse(
            inbound_message=inbound_log,
            sales_is_online=True if salesperson is None else salesperson.is_online,
            ai_replied=False,
        )

    # Enforce PRO tier or 5x FREE trial quota for Offline AI Auto-Reply & Auto-Booking
    enforce_pro_or_trial(
        session, salesperson, "Autonomous Offline Auto-Reply & Auto-Booking"
    )

    token = _active_session_var.set(session)
    try:
        reply_text, tool_calls, booking_info = _run_gemini_agent(
            lead, salesperson, payload.message
        )
    finally:
        _active_session_var.reset(token)

    outbound_log = MessageLog(
        lead_id=lead.id,  # type: ignore[arg-type]
        channel=payload.channel,
        direction=MessageDirection.OUTBOUND,
        content=reply_text,
        is_ai_generated=True,
    )
    session.add(outbound_log)
    session.commit()
    session.refresh(inbound_log)
    session.refresh(outbound_log)
    session.refresh(salesperson)

    booked_appointment: Optional[Appointment] = None
    xp_awarded = 0
    if booking_info and booking_info.get("appointment_id"):
        booked_appointment = session.get(Appointment, booking_info["appointment_id"])
        xp_awarded = int(booking_info.get("xp_awarded", 0))

    return IncomingMessageResponse(
        inbound_message=inbound_log,
        sales_is_online=salesperson.is_online,
        ai_replied=True,
        outbound_message=outbound_log,
        tool_calls_executed=tool_calls,
        appointment=booked_appointment,
        xp_awarded=xp_awarded,
        new_total_xp=salesperson.total_xp,
        new_badge=salesperson.badge,
    )
