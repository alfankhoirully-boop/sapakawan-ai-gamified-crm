"""Gamification engine, contact validation rules, and leaderboard endpoints."""

from __future__ import annotations

import re
from typing import Dict, List, Optional, Tuple

from fastapi import APIRouter, Depends, HTTPException, status
from sqlmodel import Session, select

from database import get_session
from models import (
    DailyWarmupQuest,
    Lead,
    LeaderboardEntry,
    MeetingType,
    Salesperson,
    SalespersonCreate,
    SubscriptionSwitchRequest,
    SubscriptionTier,
    ToggleOnlineRequest,
    WarmupQuestStatus,
)

router = APIRouter(tags=["Gamification & Sales"])

# XP Constants
XP_COMPANY_NAME = 5
XP_WHATSAPP_VERIFIED = 25
XP_CORPORATE_EMAIL = 20
XP_SOCIAL_HANDLE = 15
XP_PHONEBOOK_SYNC = 10
XP_DIRECTORY_ENRICH = 15
XP_ONLINE_MEET = 75
XP_OFFLINE_VISIT = 120
FREE_PRO_TRIAL_LIMIT = 5

BLOCKED_FREE_EMAIL_DOMAINS = {"gmail.com", "yahoo.com", "hotmail.com"}

_WA_PATTERN = re.compile(r"^(?:08\d{8,12}|\+628\d{7,12})$")
_EMAIL_PATTERN = re.compile(r"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$")


def normalize_whatsapp(phone: Optional[str]) -> Optional[str]:
    """Strip whitespace, hyphens, and dots from a phone number string."""
    if not phone:
        return None
    cleaned = re.sub(r"[\s\-.()]", "", phone.strip())
    return cleaned or None


def validate_indonesian_whatsapp(phone: Optional[str]) -> Tuple[bool, Optional[str]]:
    """Validate Indonesian WhatsApp number starting with 08 or +628 (10-14 digits)."""
    cleaned = normalize_whatsapp(phone)
    if not cleaned:
        return False, None
    is_valid = bool(_WA_PATTERN.match(cleaned))
    return is_valid, cleaned


def validate_corporate_email(email: Optional[str]) -> Tuple[bool, Optional[str]]:
    """Validate email syntax and reject free domains (gmail, yahoo, hotmail)."""
    if not email:
        return False, None
    cleaned = email.strip().lower()
    if not _EMAIL_PATTERN.match(cleaned):
        return False, cleaned
    domain = cleaned.rsplit("@", 1)[1]
    if domain in BLOCKED_FREE_EMAIL_DOMAINS:
        return False, cleaned
    return True, cleaned


def calculate_badge(total_xp: int) -> str:
    """Determine gamification badge tier from total XP."""
    if total_xp >= 1000:
        return "Apex Closer"
    if total_xp >= 500:
        return "Pipeline Builder"
    if total_xp >= 100:
        return "Lead Explorer"
    return "Rookie Hunter"


def award_xp(
    session: Session, sales_id: Optional[int], xp_amount: int
) -> Optional[Salesperson]:
    """Add XP to a salesperson and update their badge automatically."""
    if sales_id is None or xp_amount <= 0:
        if sales_id is not None:
            return session.get(Salesperson, sales_id)
        return None

    salesperson = session.get(Salesperson, sales_id)
    if not salesperson:
        return None

    salesperson.total_xp += xp_amount
    salesperson.badge = calculate_badge(salesperson.total_xp)
    session.add(salesperson)
    return salesperson


def evaluate_lead_xp_and_flags(
    lead: Lead,
    *,
    had_company: bool = False,
    was_wa_verified: bool = False,
    was_email_verified: bool = False,
    had_social: bool = False,
) -> Tuple[int, Dict[str, int]]:
    """Validate lead contact fields, update verification flags, and return incremental XP.

    On creation, pass default False flags so all newly verified fields award XP.
    On updates, pass previous flags so XP is only granted for newly completed/verified fields.
    """
    breakdown: Dict[str, int] = {}

    has_company = bool(lead.company_name and lead.company_name.strip())
    if has_company and not had_company:
        breakdown["company_name"] = XP_COMPANY_NAME

    wa_valid, cleaned_wa = validate_indonesian_whatsapp(lead.whatsapp)
    if cleaned_wa is not None:
        lead.whatsapp = cleaned_wa
    lead.wa_verified = wa_valid
    if wa_valid and not was_wa_verified:
        breakdown["whatsapp_verified"] = XP_WHATSAPP_VERIFIED

    email_valid, cleaned_email = validate_corporate_email(lead.email)
    if cleaned_email is not None:
        lead.email = cleaned_email
    lead.email_verified = email_valid
    if email_valid and not was_email_verified:
        breakdown["corporate_email_verified"] = XP_CORPORATE_EMAIL

    has_social = bool(lead.social_handle and lead.social_handle.strip())
    if has_social and not had_social:
        breakdown["social_handle"] = XP_SOCIAL_HANDLE

    total_xp = sum(breakdown.values())
    return total_xp, breakdown


def get_meeting_xp(meeting_type: MeetingType) -> int:
    """Return XP reward for a confirmed appointment type."""
    if meeting_type == MeetingType.OFFLINE_VISIT:
        return XP_OFFLINE_VISIT
    return XP_ONLINE_MEET


def compute_social_badges(session: Session, salesperson: Salesperson) -> List[str]:
    """Compute earned human-first social networking badges."""
    badges = ["Anti-Doomscroller"]
    if salesperson.total_xp >= 100 or salesperson.streak_days >= 3:
        badges.append("Warm Connector")
    if salesperson.total_xp >= 500 or salesperson.lookup_credits >= 8:
        badges.append("Super Connector")
    completed_calls = len(
        session.exec(
            select(DailyWarmupQuest).where(
                DailyWarmupQuest.sales_id == salesperson.id,
                DailyWarmupQuest.status == WarmupQuestStatus.CALL_COMPLETED,
            )
        ).all()
    )
    if completed_calls >= 1 or salesperson.streak_days >= 7:
        badges.append("Empathetic Listener")
    if salesperson.subscription_tier == SubscriptionTier.PRO:
        badges.append("Pro Copilot")
    return badges


def enforce_pro_or_trial(
    session: Session, salesperson: Optional[Salesperson], feature_name: str
) -> Dict[str, Optional[int | str]]:
    """Enforce PRO tier or 5x FREE trial quota; raises HTTP 402 when exhausted."""
    if salesperson is None:
        return {"tier": "FREE", "trial_remaining": FREE_PRO_TRIAL_LIMIT}

    if salesperson.subscription_tier == SubscriptionTier.PRO:
        return {"tier": "PRO", "trial_remaining": None}

    if salesperson.pro_trial_used >= FREE_PRO_TRIAL_LIMIT:
        raise HTTPException(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            detail=(
                f"Upgrade to Pro required: kuota trial gratis ({FREE_PRO_TRIAL_LIMIT}x) "
                f"untuk {feature_name} telah habis."
            ),
        )

    salesperson.pro_trial_used += 1
    session.add(salesperson)
    remaining = max(0, FREE_PRO_TRIAL_LIMIT - salesperson.pro_trial_used)
    return {"tier": "FREE", "trial_remaining": remaining}


@router.get("/sales", response_model=List[Salesperson])
def list_salespersons(
    tenant_id: Optional[str] = None, session: Session = Depends(get_session)
) -> List[Salesperson]:
    """List salespersons, optionally filtered by tenant_id."""
    statement = select(Salesperson)
    if tenant_id:
        statement = statement.where(Salesperson.tenant_id == tenant_id)
    return list(session.exec(statement).all())


@router.post("/sales", response_model=Salesperson, status_code=status.HTTP_201_CREATED)
def create_salesperson(
    payload: SalespersonCreate, session: Session = Depends(get_session)
) -> Salesperson:
    """Create a new salesperson account."""
    salesperson = Salesperson(
        tenant_id=payload.tenant_id,
        name=payload.name,
        email=payload.email,
        is_online=payload.is_online,
        subscription_tier=payload.subscription_tier,
        lookup_credits=10 if payload.subscription_tier == SubscriptionTier.PRO else 5,
        total_xp=0,
        streak_days=1,
        badge=calculate_badge(0),
    )
    session.add(salesperson)
    session.commit()
    session.refresh(salesperson)
    return salesperson


@router.get("/sales/{sales_id}")
def get_salesperson_profile(
    sales_id: int, session: Session = Depends(get_session)
) -> dict:
    """Return salesperson profile, freemium quotas, and earned social badges."""
    salesperson = session.get(Salesperson, sales_id)
    if not salesperson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Salesperson with id {sales_id} not found",
        )
    return {
        "id": salesperson.id,
        "tenant_id": salesperson.tenant_id,
        "name": salesperson.name,
        "email": salesperson.email,
        "is_online": salesperson.is_online,
        "total_xp": salesperson.total_xp,
        "streak_days": salesperson.streak_days,
        "badge": salesperson.badge,
        "social_badges": compute_social_badges(session, salesperson),
        "subscription_tier": salesperson.subscription_tier.value,
        "lookup_credits": salesperson.lookup_credits,
        "daily_lookup_used": salesperson.daily_lookup_used,
        "daily_lookup_limit": None
        if salesperson.subscription_tier == SubscriptionTier.PRO
        else 3,
        "pro_trial_used": salesperson.pro_trial_used,
        "pro_trial_limit": None
        if salesperson.subscription_tier == SubscriptionTier.PRO
        else FREE_PRO_TRIAL_LIMIT,
        "pro_trial_remaining": None
        if salesperson.subscription_tier == SubscriptionTier.PRO
        else max(0, FREE_PRO_TRIAL_LIMIT - salesperson.pro_trial_used),
    }


@router.post("/sales/{sales_id}/subscription")
def switch_subscription_tier(
    sales_id: int,
    payload: Optional[SubscriptionSwitchRequest] = None,
    session: Session = Depends(get_session),
) -> dict:
    """Switch or toggle a user's subscription tier between FREE and PRO."""
    salesperson = session.get(Salesperson, sales_id)
    if not salesperson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Salesperson with id {sales_id} not found",
        )

    if payload is not None and payload.subscription_tier is not None:
        salesperson.subscription_tier = payload.subscription_tier
    else:
        salesperson.subscription_tier = (
            SubscriptionTier.FREE
            if salesperson.subscription_tier == SubscriptionTier.PRO
            else SubscriptionTier.PRO
        )

    session.add(salesperson)
    session.commit()
    session.refresh(salesperson)
    return get_salesperson_profile(sales_id, session)


@router.post("/sales/{sales_id}/toggle-online", response_model=Salesperson)
def toggle_sales_online(
    sales_id: int,
    payload: Optional[ToggleOnlineRequest] = None,
    session: Session = Depends(get_session),
) -> Salesperson:
    """Toggle (or explicitly set) a salesperson's online availability status."""
    salesperson = session.get(Salesperson, sales_id)
    if not salesperson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Salesperson with id {sales_id} not found",
        )

    if payload is not None and payload.is_online is not None:
        salesperson.is_online = payload.is_online
    else:
        salesperson.is_online = not salesperson.is_online

    session.add(salesperson)
    session.commit()
    session.refresh(salesperson)
    return salesperson


@router.get("/leaderboard/{tenant_id}", response_model=List[LeaderboardEntry])
def get_leaderboard(
    tenant_id: str, session: Session = Depends(get_session)
) -> List[LeaderboardEntry]:
    """Return salespersons in a tenant ranked by total_xp descending."""
    statement = (
        select(Salesperson)
        .where(Salesperson.tenant_id == tenant_id)
        .order_by(Salesperson.total_xp.desc(), Salesperson.streak_days.desc())
    )
    sales_list = session.exec(statement).all()
    return [
        LeaderboardEntry(
            rank=idx,
            id=sp.id,  # type: ignore[arg-type]
            tenant_id=sp.tenant_id,
            name=sp.name,
            email=sp.email,
            is_online=sp.is_online,
            total_xp=sp.total_xp,
            streak_days=sp.streak_days,
            badge=sp.badge,
        )
        for idx, sp in enumerate(sales_list, start=1)
    ]
