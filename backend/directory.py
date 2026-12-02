"""Crowdsourced Contact Directory, phonebook data mining, and lookup quota engine."""

from __future__ import annotations

import hashlib
import json
import re
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional, Tuple

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field as PydanticField
from sqlmodel import Session, select

from database import get_session
from gamification import (
    XP_DIRECTORY_ENRICH,
    XP_PHONEBOOK_SYNC,
    award_xp,
    validate_indonesian_whatsapp,
)
from models import (
    ChannelType,
    GlobalContactProfile,
    Lead,
    LeadStage,
    Salesperson,
    SubscriptionTier,
)
from outreach_and_warmup import parse_phonebook_raw_name

router = APIRouter(tags=["Crowdsourced Directory"])

FREE_DAILY_DIRECTORY_LIMIT = 3

_CITY_KEYWORDS = {
    "jakarta": "Jakarta",
    "jaksel": "Jakarta Selatan",
    "jakpus": "Jakarta Pusat",
    "jakbar": "Jakarta Barat",
    "jaktim": "Jakarta Timur",
    "surabaya": "Surabaya",
    "sby": "Surabaya",
    "bandung": "Bandung",
    "bdg": "Bandung",
    "medan": "Medan",
    "semarang": "Semarang",
    "yogyakarta": "Yogyakarta",
    "jogja": "Yogyakarta",
    "makassar": "Makassar",
    "denpasar": "Denpasar",
    "bali": "Bali",
    "tangerang": "Tangerang",
    "bekasi": "Bekasi",
    "depok": "Depok",
    "bogor": "Bogor",
    "malang": "Malang",
    "batam": "Batam",
    "balikpapan": "Balikpapan",
    "palembang": "Palembang",
}

_INDUSTRY_RULES: List[Tuple[Tuple[str, ...], str]] = [
    (("purchasing", "procurement", "supply", "logistik", "gudang", "buyer"), "Supply Chain & Manufaktur"),
    (("arsitek", "architect", "interior", "kontraktor", "konstruksi", "properti"), "Arsitektur & Konstruksi"),
    (("it", "software", "tech", "digital", "developer", "cto", "saas", "data"), "Teknologi & Digital"),
    (("kopi", "cafe", "roastery", "resto", "f&b", "kuliner", "catering"), "Food & Beverage"),
    (("medika", "klinik", "dokter", "rs", "farmasi", "kesehatan"), "Kesehatan & Medis"),
    (("beauty", "skincare", "kosmetik", "fashion", "retail", "toko"), "Retail & E-Commerce"),
    (("agro", "tani", "pertanian", "perkebunan"), "Agribisnis"),
    (("hr", "hrd", "people", "rekruitmen", "talent"), "SDM & Konsultasi"),
    (("finance", "akunting", "pajak", "bank", "fintech"), "Keuangan & Perbankan"),
    (("marketing", "brand", "iklan", "media", "kreatif"), "Pemasaran & Industri Kreatif"),
]


def normalize_phone_e164_digits(phone: str) -> str:
    """Convert Indonesian local/international numbers to canonical 628... digits."""
    digits = re.sub(r"\D", "", phone or "")
    if not digits:
        return ""
    if digits.startswith("0"):
        return "62" + digits[1:]
    if not digits.startswith("62"):
        return "62" + digits
    return digits


def to_local_display_phone(phone: str) -> str:
    """Convert canonical 628... digits to local 08... format."""
    e164 = normalize_phone_e164_digits(phone)
    if e164.startswith("62"):
        return "0" + e164[2:]
    return e164


def mask_phone_number(phone: str) -> str:
    """Partially mask a phone number for FREE tier privacy (e.g. 0812-****-7890)."""
    local = to_local_display_phone(phone)
    if len(local) <= 8:
        return local[:3] + "-****"
    return f"{local[:4]}-****-{local[-4:]}"


def compute_phone_hash(phone: str) -> str:
    """Compute SHA-256 hash of canonical phone digits for anonymous aggregation."""
    e164 = normalize_phone_e164_digits(phone)
    return hashlib.sha256(e164.encode("utf-8")).hexdigest()


def infer_industry_from_text(*texts: Optional[str]) -> Optional[str]:
    """Infer business industry from role, company, or tag keywords."""
    combined = " ".join(t for t in texts if t).lower()
    if not combined:
        return None
    for keywords, industry in _INDUSTRY_RULES:
        if any(kw in combined for kw in keywords):
            return industry
    return "Jasa & Bisnis Umum"


def extract_city_from_text(*texts: Optional[str]) -> Optional[str]:
    """Extract Indonesian city name from unstructured contact labels."""
    combined = " ".join(t for t in texts if t).lower()
    for kw, city in _CITY_KEYWORDS.items():
        if re.search(rf"\b{re.escape(kw)}\b", combined):
            return city
    return None


def parse_tags_json(raw: Optional[str]) -> List[str]:
    if not raw:
        return []
    try:
        parsed = json.loads(raw)
        if isinstance(parsed, list):
            return [str(t) for t in parsed if str(t).strip()]
    except json.JSONDecodeError:
        pass
    return []


def merge_tags(existing: List[str], new_tags: List[Optional[str]]) -> List[str]:
    seen = {t.lower() for t in existing}
    merged = list(existing)
    for raw_tag in new_tags:
        if not raw_tag:
            continue
        cleaned = raw_tag.strip()
        if cleaned and cleaned.lower() not in seen:
            seen.add(cleaned.lower())
            merged.append(cleaned)
    return merged


def upsert_global_contact_profile(
    session: Session,
    *,
    phone: str,
    normalized_name: str,
    tags: List[Optional[str]],
    inferred_industry: Optional[str] = None,
    city: Optional[str] = None,
    increment_contributor: bool = True,
) -> GlobalContactProfile:
    """Insert or enrich a GlobalContactProfile keyed by anonymous phone_hash."""
    p_hash = compute_phone_hash(phone)
    e164 = normalize_phone_e164_digits(phone)
    masked = mask_phone_number(phone)

    profile = session.exec(
        select(GlobalContactProfile).where(GlobalContactProfile.phone_hash == p_hash)
    ).first()

    if profile is None:
        clean_tags = merge_tags([], tags)
        profile = GlobalContactProfile(
            phone_hash=p_hash,
            display_phone_masked=masked,
            raw_phone_e164=e164,
            normalized_name=normalized_name,
            aggregated_tags=json.dumps(clean_tags),
            inferred_industry=inferred_industry,
            city=city,
            contributor_count=1,
        )
        session.add(profile)
        return profile

    existing_tags = parse_tags_json(profile.aggregated_tags)
    updated_tags = merge_tags(existing_tags, tags)
    profile.aggregated_tags = json.dumps(updated_tags)
    if normalized_name and len(normalized_name) > len(profile.normalized_name):
        profile.normalized_name = normalized_name
    if inferred_industry:
        profile.inferred_industry = inferred_industry
    if city:
        profile.city = city
    if increment_contributor:
        profile.contributor_count += 1
    session.add(profile)
    return profile


class MineContactItemInput(BaseModel):
    raw_name: str
    phone: str
    profession: Optional[str] = None
    company_name: Optional[str] = None
    industry: Optional[str] = None
    city: Optional[str] = None
    tags: List[str] = PydanticField(default_factory=list)


class MineAndSyncRequest(BaseModel):
    sales_id: int = 1
    tenant_id: str = "tenant-demo"
    contacts: List[MineContactItemInput]


class MinedContactResult(BaseModel):
    raw_name: str
    phone_masked: str
    is_valid: bool
    reason: Optional[str] = None
    normalized_name: Optional[str] = None
    profession: Optional[str] = None
    company_name: Optional[str] = None
    inferred_industry: Optional[str] = None
    city: Optional[str] = None
    aggregated_tags: List[str] = []
    contributor_count: int = 0
    xp_earned: int = 0
    credits_earned: int = 0
    profile_id: Optional[int] = None
    lead_id: Optional[int] = None


class MineAndSyncResponse(BaseModel):
    sales_id: int
    mined_count: int
    enriched_count: int
    total_xp_earned: int
    total_credits_earned: int
    new_total_xp: int
    new_lookup_credits: int
    new_badge: str
    results: List[MinedContactResult]


class DirectoryProfileItem(BaseModel):
    id: int
    phone_hash: str
    phone_display: str
    is_masked: bool
    normalized_name: str
    aggregated_tags: List[str]
    inferred_industry: Optional[str] = None
    city: Optional[str] = None
    contributor_count: int
    can_add_to_outreach: bool


class DirectorySearchResponse(BaseModel):
    query: str
    subscription_tier: str
    lookup_credits: int
    daily_lookup_used: int
    daily_lookup_limit: Optional[int] = None
    results: List[DirectoryProfileItem]


class AddToOutreachRequest(BaseModel):
    sales_id: int = 1


@router.post("/contacts/mine-and-sync", response_model=MineAndSyncResponse)
def mine_and_sync_contacts(
    payload: MineAndSyncRequest,
    session: Session = Depends(get_session),
) -> MineAndSyncResponse:
    """Mine phonebook contacts into GlobalContactProfile and reward +15 XP & +1 credit for enriched entries."""
    salesperson = session.get(Salesperson, payload.sales_id)
    if not salesperson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Salesperson with id {payload.sales_id} not found",
        )

    results: List[MinedContactResult] = []
    total_xp_earned = 0
    total_credits_earned = 0
    enriched_count = 0
    mined_count = 0

    for item in payload.contacts:
        wa_valid, cleaned_phone = validate_indonesian_whatsapp(item.phone)
        parsed_name, parsed_role, parsed_company = parse_phonebook_raw_name(
            item.raw_name
        )

        final_name = parsed_name or item.raw_name.strip()
        final_role = (item.profession or "").strip() or parsed_role
        final_company = (item.company_name or "").strip() or parsed_company
        final_city = (item.city or "").strip() or extract_city_from_text(
            item.raw_name, item.city
        )
        final_industry = (item.industry or "").strip() or infer_industry_from_text(
            final_role, final_company, item.raw_name, " ".join(item.tags)
        )

        if not wa_valid or not cleaned_phone or not final_name:
            results.append(
                MinedContactResult(
                    raw_name=item.raw_name,
                    phone_masked=mask_phone_number(item.phone),
                    is_valid=False,
                    reason="Nomor HP Indonesia tidak valid atau nama kosong",
                )
            )
            continue

        tags_to_merge: List[Optional[str]] = [
            final_role,
            final_company,
            final_industry,
            final_city,
            *item.tags,
        ]
        profile = upsert_global_contact_profile(
            session,
            phone=cleaned_phone,
            normalized_name=final_name,
            tags=tags_to_merge,
            inferred_industry=final_industry,
            city=final_city,
        )

        # Upsert local Lead for the salesperson
        existing_lead = session.exec(
            select(Lead).where(
                Lead.assigned_sales_id == salesperson.id,
                Lead.whatsapp == cleaned_phone,
            )
        ).first()
        if existing_lead is None:
            lead = Lead(
                tenant_id=salesperson.tenant_id,
                assigned_sales_id=salesperson.id,
                company_name=final_company,
                pic_name=final_name,
                pic_role=final_role,
                whatsapp=cleaned_phone,
                wa_verified=True,
                preferred_channel=ChannelType.WHATSAPP,
                stage=LeadStage.WARM_UP,
                notes=f"Community Industry: {final_industry or '-'} | Kota: {final_city or '-'}",
            )
            session.add(lead)
            session.flush()
        else:
            if final_role:
                existing_lead.pic_role = final_role
            if final_company:
                existing_lead.company_name = final_company
            session.add(existing_lead)
            lead = existing_lead

        session.flush()
        session.refresh(profile)

        # +15 XP & +1 lookup credit when user provides or enriches profession/industry info
        has_profession_or_industry = bool(
            (item.profession and item.profession.strip())
            or (item.industry and item.industry.strip())
            or final_role
        )
        if has_profession_or_industry:
            xp_for_item = XP_DIRECTORY_ENRICH
            credits_for_item = 1
            enriched_count += 1
        else:
            xp_for_item = XP_PHONEBOOK_SYNC
            credits_for_item = 0

        total_xp_earned += xp_for_item
        total_credits_earned += credits_for_item
        mined_count += 1

        results.append(
            MinedContactResult(
                raw_name=item.raw_name,
                phone_masked=profile.display_phone_masked,
                is_valid=True,
                normalized_name=profile.normalized_name,
                profession=final_role,
                company_name=final_company,
                inferred_industry=profile.inferred_industry,
                city=profile.city,
                aggregated_tags=parse_tags_json(profile.aggregated_tags),
                contributor_count=profile.contributor_count,
                xp_earned=xp_for_item,
                credits_earned=credits_for_item,
                profile_id=profile.id,
                lead_id=lead.id,
            )
        )

    if total_xp_earned > 0:
        award_xp(session, salesperson.id, total_xp_earned)
    if total_credits_earned > 0:
        salesperson.lookup_credits += total_credits_earned
        session.add(salesperson)

    session.commit()
    session.refresh(salesperson)

    return MineAndSyncResponse(
        sales_id=salesperson.id,  # type: ignore[arg-type]
        mined_count=mined_count,
        enriched_count=enriched_count,
        total_xp_earned=total_xp_earned,
        total_credits_earned=total_credits_earned,
        new_total_xp=salesperson.total_xp,
        new_lookup_credits=salesperson.lookup_credits,
        new_badge=salesperson.badge,
        results=results,
    )


@router.get("/directory/search", response_model=DirectorySearchResponse)
def search_directory(
    query: str = Query(default=""),
    sales_id: int = Query(default=1),
    consume_credit: bool = Query(default=True),
    session: Session = Depends(get_session),
) -> DirectorySearchResponse:
    """Search crowdsourced professional contact directory with FREE vs PRO gating."""
    salesperson = session.get(Salesperson, sales_id)
    if not salesperson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Salesperson with id {sales_id} not found",
        )

    today = datetime.now(timezone.utc).date()
    if salesperson.daily_lookup_date != today:
        salesperson.daily_lookup_date = today
        salesperson.daily_lookup_used = 0
        session.add(salesperson)

    is_pro = salesperson.subscription_tier == SubscriptionTier.PRO
    cleaned_query = query.strip()

    if not is_pro and consume_credit and cleaned_query:
        if salesperson.daily_lookup_used >= FREE_DAILY_DIRECTORY_LIMIT:
            raise HTTPException(
                status_code=status.HTTP_402_PAYMENT_REQUIRED,
                detail=(
                    "Kuota pencarian gratis harian (3x/hari) telah habis. "
                    "Upgrade ke Pro Tier untuk pencarian tanpa batas!"
                ),
            )
        if salesperson.lookup_credits <= 0:
            raise HTTPException(
                status_code=status.HTTP_402_PAYMENT_REQUIRED,
                detail=(
                    "Lookup Credit Anda habis. Lengkapi info kontak teman (+1 Kredit) "
                    "atau upgrade ke Pro Tier!"
                ),
            )
        salesperson.daily_lookup_used += 1
        salesperson.lookup_credits -= 1
        session.add(salesperson)

    all_profiles = list(
        session.exec(
            select(GlobalContactProfile).order_by(
                GlobalContactProfile.contributor_count.desc(),
                GlobalContactProfile.id.asc(),
            )
        ).all()
    )

    q_lower = cleaned_query.lower()
    q_digits = normalize_phone_e164_digits(cleaned_query) if any(c.isdigit() for c in cleaned_query) else ""

    matched: List[GlobalContactProfile] = []
    for prof in all_profiles:
        if not q_lower:
            matched.append(prof)
            continue
        tags = parse_tags_json(prof.aggregated_tags)
        haystack = " ".join(
            [
                prof.normalized_name,
                prof.inferred_industry or "",
                prof.city or "",
                " ".join(tags),
            ]
        ).lower()
        phone_match = bool(
            q_digits and prof.raw_phone_e164 and q_digits in prof.raw_phone_e164
        )
        if q_lower in haystack or phone_match:
            matched.append(prof)

    session.commit()
    session.refresh(salesperson)

    items = [
        DirectoryProfileItem(
            id=prof.id,  # type: ignore[arg-type]
            phone_hash=prof.phone_hash,
            phone_display=to_local_display_phone(prof.raw_phone_e164 or "")
            if is_pro and prof.raw_phone_e164
            else prof.display_phone_masked,
            is_masked=not is_pro,
            normalized_name=prof.normalized_name,
            aggregated_tags=parse_tags_json(prof.aggregated_tags),
            inferred_industry=prof.inferred_industry,
            city=prof.city,
            contributor_count=prof.contributor_count,
            can_add_to_outreach=is_pro,
        )
        for prof in matched
    ]

    return DirectorySearchResponse(
        query=cleaned_query,
        subscription_tier=salesperson.subscription_tier.value,
        lookup_credits=salesperson.lookup_credits,
        daily_lookup_used=salesperson.daily_lookup_used,
        daily_lookup_limit=None if is_pro else FREE_DAILY_DIRECTORY_LIMIT,
        results=items,
    )


@router.post("/directory/{profile_id}/add-to-outreach")
def add_directory_profile_to_outreach(
    profile_id: int,
    payload: AddToOutreachRequest,
    session: Session = Depends(get_session),
) -> Dict[str, Any]:
    """Import a GlobalContactProfile into the salesperson's Outreach pipeline (PRO feature)."""
    salesperson = session.get(Salesperson, payload.sales_id)
    if not salesperson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Salesperson with id {payload.sales_id} not found",
        )

    if salesperson.subscription_tier != SubscriptionTier.PRO:
        raise HTTPException(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            detail="Upgrade to Pro untuk membuka nomor penuh dan menambahkan kontak direktori ke Outreach.",
        )

    profile = session.get(GlobalContactProfile, profile_id)
    if not profile:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"GlobalContactProfile {profile_id} not found",
        )

    local_phone = to_local_display_phone(profile.raw_phone_e164 or "")
    tags = parse_tags_json(profile.aggregated_tags)
    existing = session.exec(
        select(Lead).where(
            Lead.assigned_sales_id == salesperson.id,
            Lead.whatsapp == local_phone,
        )
    ).first()
    if existing is not None:
        return {"already_exists": True, "lead": existing}

    lead = Lead(
        tenant_id=salesperson.tenant_id,
        assigned_sales_id=salesperson.id,
        pic_name=profile.normalized_name,
        pic_role=tags[0] if tags else None,
        company_name=profile.inferred_industry,
        whatsapp=local_phone,
        wa_verified=bool(local_phone),
        preferred_channel=ChannelType.WHATSAPP,
        stage=LeadStage.NEW,
        notes=f"Imported from Crowdsourced Directory ({profile.city or 'Indonesia'})",
    )
    session.add(lead)
    session.commit()
    session.refresh(lead)
    return {"already_exists": False, "lead": lead}
