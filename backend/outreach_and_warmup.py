"""Omnichannel outreach generation, lead CRUD, and phonebook warm-up sync."""

from __future__ import annotations

import re
from typing import Dict, List, Optional, Tuple, Union

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlmodel import Session, select

from database import get_session
from gamification import (
    XP_PHONEBOOK_SYNC,
    award_xp,
    enforce_pro_or_trial,
    evaluate_lead_xp_and_flags,
    validate_indonesian_whatsapp,
)
from models import (
    ChannelType,
    GenerateOutreachRequest,
    GenerateOutreachResponse,
    Lead,
    LeadCreate,
    LeadMutationResponse,
    LeadStage,
    LeadUpdate,
    MessageLog,
    OutreachVariation,
    PhonebookContactInput,
    PhonebookSyncItemResult,
    PhonebookSyncRequest,
    PhonebookSyncResponse,
    Salesperson,
)

router = APIRouter(tags=["Leads, Warm-Up & Outreach"])

_COMPANY_PREFIXES = {
    "pt",
    "cv",
    "ud",
    "firma",
    "koperasi",
    "yayasan",
    "rs",
    "rsud",
    "bank",
    "toko",
    "klinik",
    "grup",
    "group",
}

_COMPANY_SUFFIXES = {"tbk", "corp", "inc", "ltd", "group", "indonesia", "nusantara"}

_ROLE_KEYWORDS = {
    "purchasing",
    "procurement",
    "hrd",
    "hr",
    "manager",
    "mgr",
    "director",
    "direktur",
    "ceo",
    "cto",
    "cfo",
    "coo",
    "founder",
    "owner",
    "sales",
    "marketing",
    "it",
    "finance",
    "admin",
    "staff",
    "supervisor",
    "spv",
    "head",
    "lead",
    "buyer",
    "ga",
    "operasional",
    "operations",
    "bd",
}

_HONORIFICS = {"pak", "bapak", "bu", "ibu", "mas", "mbak", "kak", "bang", "mr", "mrs", "ms"}


def parse_phonebook_raw_name(
    raw_name: str,
) -> Tuple[Optional[str], Optional[str], Optional[str]]:
    """Extract (pic_name, pic_role, company_name) from an unstructured phonebook label.

    Examples:
        "Pak Budi Purchasing PT Maju" -> ("Pak Budi", "Purchasing", "PT Maju")
        "Ibu Sari - HRD - CV Sukses" -> ("Ibu Sari", "HRD", "CV Sukses")
    """
    cleaned = re.sub(r"\s+", " ", raw_name.strip())
    if not cleaned:
        return None, None, None

    # Handle explicitly delimited labels like "Rina - Marketing Manager - Tokopedia"
    if any(sep in cleaned for sep in (" - ", " | ", " / ")):
        parts = [p.strip() for p in re.split(r"\s*[-|/]\s*", cleaned) if p.strip()]
        if len(parts) == 3:
            return parts[0], parts[1], parts[2]
        if len(parts) == 2:
            second_lower = parts[1].lower()
            first_word = second_lower.split()[0] if second_lower else ""
            if first_word in _COMPANY_PREFIXES:
                return parts[0], None, parts[1]
            return parts[0], parts[1], None

    tokens = cleaned.split()
    company_start_idx: Optional[int] = None
    for idx, tok in enumerate(tokens):
        normalized = re.sub(r"[^a-zA-Z0-9]", "", tok).lower()
        if normalized in _COMPANY_PREFIXES and idx > 0:
            company_start_idx = idx
            break

    company_name: Optional[str] = None
    head_tokens = tokens
    if company_start_idx is not None:
        company_name = " ".join(tokens[company_start_idx:])
        head_tokens = tokens[:company_start_idx]

    role_indices: List[int] = []
    for idx, tok in enumerate(head_tokens):
        normalized = re.sub(r"[^a-zA-Z0-9]", "", tok).lower()
        if normalized in _ROLE_KEYWORDS and idx > 0:
            # Keep honorific + at least one name token before role
            if idx == 1 and re.sub(r"[^a-zA-Z]", "", head_tokens[0]).lower() in _HONORIFICS:
                continue
            role_indices.append(idx)

    pic_role: Optional[str] = None
    name_tokens = head_tokens
    if role_indices:
        first_role_idx = role_indices[0]
        pic_role = " ".join(head_tokens[first_role_idx:])
        name_tokens = head_tokens[:first_role_idx]

    pic_name = " ".join(name_tokens).strip() or None

    # Handle case where last token is a company suffix without prefix
    if company_name is None and len(tokens) >= 3:
        last_norm = re.sub(r"[^a-zA-Z0-9]", "", tokens[-1]).lower()
        if last_norm in _COMPANY_SUFFIXES and not role_indices:
            company_name = tokens[-1]

    return pic_name, pic_role, company_name


def build_soft_warmup_draft(
    pic_name: Optional[str],
    pic_role: Optional[str],
    company_name: Optional[str],
) -> str:
    """Generate a non-salesy, relationship-first warm-up message for an old contact."""
    greeting_target = pic_name or "Kak"
    context_parts = []
    if pic_role:
        context_parts.append(pic_role)
    if company_name:
        context_parts.append(company_name)
    context_str = f" di {' '.join(context_parts)}" if context_parts else ""

    return (
        f"Halo {greeting_target}, apa kabar? Lama tidak bertegur sapa. "
        f"Kebetulan saya sedang merapikan daftar kontak dan teringat dulu kita sempat "
        f"berkomunikasi{context_str}. Semoga aktivitas dan kesehatannya lancar selalu ya!"
    )


def _generate_channel_drafts(
    lead: Lead, channel: ChannelType, custom_context: Optional[str] = None
) -> List[OutreachVariation]:
    """Generate channel-tailored cold outreach variations."""
    pic = lead.pic_name or "Bapak/Ibu"
    role = lead.pic_role or "tim terkait"
    company = lead.company_name or "perusahaan Bapak/Ibu"
    extra = f" {custom_context.strip()}" if custom_context else ""

    if channel == ChannelType.WHATSAPP:
        return [
            OutreachVariation(
                angle="Direct & Conversational",
                message=(
                    f"Halo {pic}, salam kenal! Saya lihat {company} sedang aktif berkembang. "
                    f"Sebagai {role}, apakah saat ini tim masih handle follow-up prospek secara manual? "
                    f"Kami bantu otomasi respon prospek 24/7 via AI CRM.{extra} Boleh saya kirimkan demo singkat 2 menit?"
                ),
            ),
            OutreachVariation(
                angle="Pain-Point Question",
                message=(
                    f"Selamat pagi/siang {pic} ({company}). Singkat saja, banyak tim {role} sering kehilangan "
                    f"lead hangat saat jam offline. Mau lihat bagaimana AI kami otomatis booking meeting "
                    f"langsung ke kalender sales?{extra}"
                ),
            ),
        ]

    if channel == ChannelType.EMAIL:
        return [
            OutreachVariation(
                angle="Executive Value Proposition",
                subject=f"Kolaborasi Efisiensi Pipeline & Auto-Booking untuk {company}",
                message=(
                    f"Halo {pic},\n\n"
                    f"Semoga email ini menemui Anda dalam keadaan baik. Saya menghubungi Anda selaku {role} di {company}.\n\n"
                    f"Kami mengembangkan AI Gamified Sales CRM yang membantu tim sales menjaga disiplin data prospek "
                    f"sekaligus memastikan pesan masuk tetap terjawab dan ter-booking otomatis saat tim sedang offline.{extra}\n\n"
                    f"Apakah Anda berkenan berdiskusi singkat 15 menit minggu ini?\n\n"
                    f"Salam hangat,\nTim Sales CRM"
                ),
            ),
            OutreachVariation(
                angle="Case Study / ROI",
                subject=f"Ide peningkatan respon prospek untuk tim {company}",
                message=(
                    f"Yth. {pic},\n\n"
                    f"Tim B2B serupa {company} berhasil mempercepat respon prospek hingga 3x lipat dengan "
                    f"omnichannel outreach dan AI auto-responder.{extra}\n\n"
                    f"Jika relevan bagi prioritas {role} kuartal ini, saya siap berbagi studi kasusnya.\n\n"
                    f"Terima kasih,\nTim Sales CRM"
                ),
            ),
        ]

    if channel == ChannelType.LINKEDIN:
        return [
            OutreachVariation(
                angle="Professional Networking",
                message=(
                    f"Halo {pic}, senang bisa terhubung! Saya mengikuti perkembangan {company} dan "
                    f"peran Anda sebagai {role}. Kebetulan kami banyak berdiskusi dengan leader B2B soal "
                    f"otomasi outreach lintas channel & AI meeting booking.{extra} Senang jika bisa bertukar insight."
                ),
            ),
            OutreachVariation(
                angle="Soft Insight Share",
                message=(
                    f"Hi {pic}, terima kasih sudah accept koneksi! Melihat fokus {company} saat ini, "
                    f"apakah otomasi follow-up sales masuk radar tim {role} tahun ini?{extra}"
                ),
            ),
        ]

    if channel == ChannelType.INSTAGRAM:
        return [
            OutreachVariation(
                angle="Casual Visual DM",
                message=(
                    f"Halo kak {pic} / tim {company}! Keren banget konten & branding-nya 🙌 "
                    f"Kebetulan kami bantu brand & tim B2B kelola DM masuk + auto-booking jadwal meeting "
                    f"biar gak ada prospek yang terlewat.{extra} Boleh info lebih lanjut via chat?"
                ),
            ),
            OutreachVariation(
                angle="Quick Hook",
                message=(
                    f"Hi {pic}! Suka banget sama update terbaru {company}. Kalau DM & WA lagi ramai, "
                    f"mau coba lihat cara AI bantu balas & jadwalkan meeting otomatis?{extra}"
                ),
            ),
        ]

    if channel == ChannelType.TIKTOK:
        return [
            OutreachVariation(
                angle="Ultra-Short Creator/Brand DM",
                message=(
                    f"Halo {pic} ({company})! Kontennya fyp terus nih 🔥 Kalau lagi banyak lead masuk dari TikTok, "
                    f"kami punya AI CRM yang langsung tangkap & booking-in jadwal ketemu otomatis.{extra} Mau intip demonya?"
                ),
            ),
            OutreachVariation(
                angle="Speed-to-Lead",
                message=(
                    f"Hi kak {pic}! Biar komen & DM TikTok {company} langsung jadi meeting terkonfirmasi tanpa nunggu admin online, "
                    f"yuk ngobrol 10 menit!{extra}"
                ),
            ),
        ]

    # Marketplace (Tokopedia / Shopee / B2B catalog chat)
    return [
        OutreachVariation(
            angle="Marketplace B2B Seller Chat",
            message=(
                f"Halo {pic} / Admin {company}, salam sukses untuk tokonya! Kami perhatikan katalog {company} "
                f"sangat potensial untuk order B2B berulang. Kami bisa bantu follow-up buyer besar secara otomatis "
                f"lewat WA & jadwal kunjungan.{extra} Apakah bisa terhubung dengan PIC terkait?"
            ),
        ),
        OutreachVariation(
            angle="Repeat Order Efficiency",
            message=(
                f"Selamat pagi/siang tim {company}. Jika banyak inquiry grosir masuk di chat marketplace saat malam hari, "
                f"AI kami bisa bantu jawab katalog & jadwalkan meeting otomatis.{extra} Tertarik coba?"
            ),
        ),
    ]


@router.get("/leads", response_model=List[Lead])
def list_leads(
    tenant_id: Optional[str] = None,
    sales_id: Optional[int] = None,
    stage: Optional[LeadStage] = None,
    session: Session = Depends(get_session),
) -> List[Lead]:
    """List leads with optional filters for tenant, assigned salesperson, and stage."""
    statement = select(Lead)
    if tenant_id:
        statement = statement.where(Lead.tenant_id == tenant_id)
    if sales_id is not None:
        statement = statement.where(Lead.assigned_sales_id == sales_id)
    if stage is not None:
        statement = statement.where(Lead.stage == stage)
    return list(session.exec(statement).all())


@router.get("/leads/{lead_id}")
def get_lead_detail(lead_id: int, session: Session = Depends(get_session)) -> dict:
    """Retrieve a single lead along with its message logs."""
    lead = session.get(Lead, lead_id)
    if not lead:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Lead with id {lead_id} not found",
        )
    messages = session.exec(
        select(MessageLog)
        .where(MessageLog.lead_id == lead_id)
        .order_by(MessageLog.timestamp.asc())
    ).all()
    return {"lead": lead, "messages": list(messages)}


@router.post(
    "/leads",
    response_model=LeadMutationResponse,
    status_code=status.HTTP_201_CREATED,
)
def create_lead(
    payload: LeadCreate, session: Session = Depends(get_session)
) -> LeadMutationResponse:
    """Create a new lead, validate contact fields, and award XP to assigned salesperson."""
    if payload.assigned_sales_id is not None:
        if not session.get(Salesperson, payload.assigned_sales_id):
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Assigned salesperson {payload.assigned_sales_id} not found",
            )

    lead = Lead(**payload.model_dump())
    xp_earned, breakdown = evaluate_lead_xp_and_flags(lead)

    session.add(lead)
    salesperson = award_xp(session, lead.assigned_sales_id, xp_earned)
    session.commit()
    session.refresh(lead)
    if salesperson:
        session.refresh(salesperson)

    return LeadMutationResponse(
        lead=lead,
        xp_earned=xp_earned,
        xp_breakdown=breakdown,
        new_total_xp=salesperson.total_xp if salesperson else None,
        new_badge=salesperson.badge if salesperson else None,
    )


@router.put("/leads/{lead_id}", response_model=LeadMutationResponse)
def update_lead(
    lead_id: int, payload: LeadUpdate, session: Session = Depends(get_session)
) -> LeadMutationResponse:
    """Update lead fields and award incremental XP for newly verified/added fields."""
    lead = session.get(Lead, lead_id)
    if not lead:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Lead with id {lead_id} not found",
        )

    had_company = bool(lead.company_name and lead.company_name.strip())
    was_wa_verified = bool(lead.wa_verified)
    was_email_verified = bool(lead.email_verified)
    had_social = bool(lead.social_handle and lead.social_handle.strip())

    updates = payload.model_dump(exclude_unset=True)
    if "assigned_sales_id" in updates and updates["assigned_sales_id"] is not None:
        if not session.get(Salesperson, updates["assigned_sales_id"]):
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Assigned salesperson {updates['assigned_sales_id']} not found",
            )

    for key, value in updates.items():
        setattr(lead, key, value)

    xp_earned, breakdown = evaluate_lead_xp_and_flags(
        lead,
        had_company=had_company,
        was_wa_verified=was_wa_verified,
        was_email_verified=was_email_verified,
        had_social=had_social,
    )

    session.add(lead)
    salesperson = award_xp(session, lead.assigned_sales_id, xp_earned)
    session.commit()
    session.refresh(lead)
    if salesperson:
        session.refresh(salesperson)

    return LeadMutationResponse(
        lead=lead,
        xp_earned=xp_earned,
        xp_breakdown=breakdown,
        new_total_xp=salesperson.total_xp if salesperson else None,
        new_badge=salesperson.badge if salesperson else None,
    )


@router.post("/leads/phonebook-sync", response_model=PhonebookSyncResponse)
def sync_phonebook_contacts(
    payload: Union[PhonebookSyncRequest, List[PhonebookContactInput]],
    sales_id: Optional[int] = Query(default=None),
    tenant_id: str = Query(default="tenant-demo"),
    session: Session = Depends(get_session),
) -> PhonebookSyncResponse:
    """Parse raw mobile contacts, create WARM_UP leads with soft drafts, and award +10 XP each."""
    if isinstance(payload, PhonebookSyncRequest):
        contacts = payload.contacts
        target_sales_id = payload.sales_id if payload.sales_id is not None else sales_id
        target_tenant = payload.tenant_id or tenant_id
    else:
        contacts = payload
        target_sales_id = sales_id
        target_tenant = tenant_id

    if target_sales_id is None:
        first_sales = session.exec(
            select(Salesperson).where(Salesperson.tenant_id == target_tenant)
        ).first() or session.exec(select(Salesperson)).first()
        if first_sales:
            target_sales_id = first_sales.id
            target_tenant = first_sales.tenant_id
    elif not session.get(Salesperson, target_sales_id):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Salesperson with id {target_sales_id} not found",
        )

    results: List[PhonebookSyncItemResult] = []
    valid_count = 0
    total_xp_earned = 0

    for item in contacts:
        pic_name, pic_role, company_name = parse_phonebook_raw_name(item.raw_name)
        wa_valid, cleaned_phone = validate_indonesian_whatsapp(item.phone)

        if not pic_name or not wa_valid or not cleaned_phone:
            reason = (
                "Nama kontak tidak boleh kosong"
                if not pic_name
                else "Nomor WhatsApp tidak valid (harus diawali 08 atau +628, 10-14 digit)"
            )
            results.append(
                PhonebookSyncItemResult(
                    raw_name=item.raw_name,
                    phone=item.phone,
                    is_valid=False,
                    reason=reason,
                    pic_name=pic_name,
                    pic_role=pic_role,
                    company_name=company_name,
                )
            )
            continue

        warmup_draft = build_soft_warmup_draft(pic_name, pic_role, company_name)
        new_lead = Lead(
            tenant_id=target_tenant,
            assigned_sales_id=target_sales_id,
            company_name=company_name,
            pic_name=pic_name,
            pic_role=pic_role,
            whatsapp=cleaned_phone,
            wa_verified=True,
            preferred_channel=ChannelType.WHATSAPP,
            stage=LeadStage.WARM_UP,
            notes=f"Phonebook sync warm-up draft: {warmup_draft}",
        )
        session.add(new_lead)
        session.flush()

        valid_count += 1
        total_xp_earned += XP_PHONEBOOK_SYNC
        results.append(
            PhonebookSyncItemResult(
                raw_name=item.raw_name,
                phone=cleaned_phone,
                is_valid=True,
                lead_id=new_lead.id,
                pic_name=pic_name,
                pic_role=pic_role,
                company_name=company_name,
                warmup_draft=warmup_draft,
                xp_earned=XP_PHONEBOOK_SYNC,
            )
        )

    salesperson = award_xp(session, target_sales_id, total_xp_earned)
    session.commit()
    if salesperson:
        session.refresh(salesperson)

    return PhonebookSyncResponse(
        synced_count=len(contacts),
        valid_count=valid_count,
        total_xp_earned=total_xp_earned,
        new_total_xp=salesperson.total_xp if salesperson else None,
        new_badge=salesperson.badge if salesperson else None,
        results=results,
    )


@router.post("/leads/{lead_id}/generate-outreach", response_model=GenerateOutreachResponse)
def generate_outreach(
    lead_id: int,
    payload: Optional[GenerateOutreachRequest] = None,
    session: Session = Depends(get_session),
) -> GenerateOutreachResponse:
    """Generate cold outreach draft variations tailored to the target channel style."""
    lead = session.get(Lead, lead_id)
    if not lead:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Lead with id {lead_id} not found",
        )

    salesperson = (
        session.get(Salesperson, lead.assigned_sales_id)
        if lead.assigned_sales_id is not None
        else None
    )
    if salesperson is not None:
        enforce_pro_or_trial(session, salesperson, "Omnichannel Cold Outreach Generator")
        session.commit()

    target_channel = (
        payload.channel
        if payload and payload.channel is not None
        else lead.preferred_channel
    )
    custom_context = payload.custom_context if payload else None

    variations = _generate_channel_drafts(lead, target_channel, custom_context)
    all_channels_preview = {
        ch.value: _generate_channel_drafts(lead, ch, custom_context)[0].message
        for ch in ChannelType
    }

    return GenerateOutreachResponse(
        lead_id=lead_id,
        channel=target_channel,
        variations=variations,
        all_channels_preview=all_channels_preview,
    )
