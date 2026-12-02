"""SQLModel database models and Pydantic schemas for the AI Gamified Sales CRM."""

from __future__ import annotations

from datetime import date, datetime, timezone
from enum import Enum
from typing import Dict, List, Optional

from pydantic import BaseModel, ConfigDict, field_validator
from sqlmodel import Field, SQLModel


class ChannelType(str, Enum):
    """Supported omnichannel outreach and messaging channels."""

    WHATSAPP = "whatsapp"
    EMAIL = "email"
    LINKEDIN = "linkedin"
    INSTAGRAM = "instagram"
    TIKTOK = "tiktok"
    MARKETPLACE = "marketplace"


class LeadStage(str, Enum):
    """Sales pipeline stages for leads."""

    NEW = "NEW"
    WARM_UP = "WARM_UP"
    OUTREACH_SENT = "OUTREACH_SENT"
    REPLIED = "REPLIED"
    MEETING_BOOKED = "MEETING_BOOKED"
    WON = "WON"


class MessageDirection(str, Enum):
    """Direction of a message relative to the CRM."""

    INBOUND = "INBOUND"
    OUTBOUND = "OUTBOUND"


class MeetingType(str, Enum):
    """Supported appointment meeting formats."""

    ONLINE_MEET = "ONLINE_MEET"
    OFFLINE_VISIT = "OFFLINE_VISIT"


class AppointmentStatus(str, Enum):
    """Status of a scheduled appointment."""

    CONFIRMED = "CONFIRMED"
    COMPLETED = "COMPLETED"


class SubscriptionTier(str, Enum):
    """Freemium subscription tiers."""

    FREE = "FREE"
    PRO = "PRO"


class WarmupQuestStatus(str, Enum):
    """Sequential workflow statuses for Daily Humanized Call Quest."""

    READY_TO_ASK = "READY_TO_ASK"
    PERMISSION_SENT = "PERMISSION_SENT"
    READY_TO_CALL = "READY_TO_CALL"
    PERMISSION_DEFERRED = "PERMISSION_DEFERRED"
    CALL_COMPLETED = "CALL_COMPLETED"


# ---------------------------------------------------------------------------
# Database Table Models
# ---------------------------------------------------------------------------


class Salesperson(SQLModel, table=True):
    """Sales representative participating in gamified CRM workflows."""

    id: Optional[int] = Field(default=None, primary_key=True)
    tenant_id: str = Field(default="tenant-demo", index=True)
    name: str
    email: str
    is_online: bool = Field(default=True)
    total_xp: int = Field(default=0)
    streak_days: int = Field(default=1)
    badge: str = Field(default="Rookie Hunter")
    fcm_device_token: Optional[str] = Field(default=None)
    subscription_tier: SubscriptionTier = Field(default=SubscriptionTier.FREE)
    lookup_credits: int = Field(default=5)
    daily_lookup_used: int = Field(default=0)
    daily_lookup_date: Optional[date] = Field(default=None)
    pro_trial_used: int = Field(default=0)


class Lead(SQLModel, table=True):
    """B2B sales prospect with verification flags and omnichannel metadata."""

    id: Optional[int] = Field(default=None, primary_key=True)
    tenant_id: str = Field(default="tenant-demo", index=True)
    assigned_sales_id: Optional[int] = Field(
        default=None, foreign_key="salesperson.id", index=True
    )
    company_name: Optional[str] = Field(default=None)
    pic_name: Optional[str] = Field(default=None)
    pic_role: Optional[str] = Field(default=None)
    whatsapp: Optional[str] = Field(default=None)
    wa_verified: bool = Field(default=False)
    email: Optional[str] = Field(default=None)
    email_verified: bool = Field(default=False)
    social_handle: Optional[str] = Field(default=None)
    preferred_channel: ChannelType = Field(default=ChannelType.WHATSAPP)
    stage: LeadStage = Field(default=LeadStage.NEW)
    notes: Optional[str] = Field(default=None)


class MessageLog(SQLModel, table=True):
    """Historical omnichannel inbound/outbound message log for a lead."""

    id: Optional[int] = Field(default=None, primary_key=True)
    lead_id: int = Field(foreign_key="lead.id", index=True)
    channel: ChannelType
    direction: MessageDirection
    content: str
    is_ai_generated: bool = Field(default=False)
    timestamp: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))


class Appointment(SQLModel, table=True):
    """Confirmed or completed meeting booked between a salesperson and lead."""

    id: Optional[int] = Field(default=None, primary_key=True)
    lead_id: int = Field(foreign_key="lead.id", index=True)
    sales_id: int = Field(foreign_key="salesperson.id", index=True)
    meeting_type: MeetingType
    scheduled_time: datetime
    meeting_link_or_location: str
    status: AppointmentStatus = Field(default=AppointmentStatus.CONFIRMED)


class DailyWarmupQuest(SQLModel, table=True):
    """Daily humanized warm-up call quest item enforcing pre-call WA permission."""

    id: Optional[int] = Field(default=None, primary_key=True)
    tenant_id: str = Field(default="tenant-demo", index=True)
    sales_id: int = Field(foreign_key="salesperson.id", index=True)
    lead_id: int = Field(foreign_key="lead.id", index=True)
    quest_date: date = Field(
        default_factory=lambda: datetime.now(timezone.utc).date(), index=True
    )
    status: WarmupQuestStatus = Field(default=WarmupQuestStatus.READY_TO_ASK)
    permission_template_id: Optional[str] = Field(default=None)
    permission_message_sent: Optional[str] = Field(default=None)
    permission_sent_at: Optional[datetime] = Field(default=None)
    suggested_call_time: Optional[str] = Field(default=None)
    last_permission_reply: Optional[str] = Field(default=None)
    call_logged_at: Optional[datetime] = Field(default=None)
    completed_phases: Optional[str] = Field(default=None)
    life_business_update: Optional[str] = Field(default=None)
    xp_earned: int = Field(default=0)


class GlobalContactProfile(SQLModel, table=True):
    """Crowdsourced anonymous community contact directory profile."""

    id: Optional[int] = Field(default=None, primary_key=True)
    phone_hash: str = Field(unique=True, index=True)
    display_phone_masked: str
    raw_phone_e164: Optional[str] = Field(default=None)
    normalized_name: str = Field(index=True)
    aggregated_tags: str = Field(default="[]")
    inferred_industry: Optional[str] = Field(default=None, index=True)
    city: Optional[str] = Field(default=None, index=True)
    contributor_count: int = Field(default=1)


# ---------------------------------------------------------------------------
# API Request / Response Schemas
# ---------------------------------------------------------------------------


def _normalize_channel(value: object) -> object:
    if isinstance(value, str):
        return value.strip().lower()
    return value


def _normalize_upper_enum(value: object) -> object:
    if isinstance(value, str):
        return value.strip().upper()
    return value


class SalespersonCreate(BaseModel):
    tenant_id: str = "tenant-demo"
    name: str
    email: str
    is_online: bool = True
    subscription_tier: SubscriptionTier = SubscriptionTier.FREE


class SubscriptionSwitchRequest(BaseModel):
    subscription_tier: Optional[SubscriptionTier] = None

    @field_validator("subscription_tier", mode="before")
    @classmethod
    def normalize_tier(cls, v: object) -> object:
        return _normalize_upper_enum(v)


class ToggleOnlineRequest(BaseModel):
    is_online: Optional[bool] = None


class LeaderboardEntry(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    rank: int
    id: int
    tenant_id: str
    name: str
    email: str
    is_online: bool
    total_xp: int
    streak_days: int
    badge: str


class LeadCreate(BaseModel):
    tenant_id: str = "tenant-demo"
    assigned_sales_id: Optional[int] = None
    company_name: Optional[str] = None
    pic_name: Optional[str] = None
    pic_role: Optional[str] = None
    whatsapp: Optional[str] = None
    email: Optional[str] = None
    social_handle: Optional[str] = None
    preferred_channel: ChannelType = ChannelType.WHATSAPP
    stage: LeadStage = LeadStage.NEW
    notes: Optional[str] = None

    @field_validator("preferred_channel", mode="before")
    @classmethod
    def normalize_channel(cls, v: object) -> object:
        return _normalize_channel(v)

    @field_validator("stage", mode="before")
    @classmethod
    def normalize_stage(cls, v: object) -> object:
        return _normalize_upper_enum(v)


class LeadUpdate(BaseModel):
    assigned_sales_id: Optional[int] = None
    company_name: Optional[str] = None
    pic_name: Optional[str] = None
    pic_role: Optional[str] = None
    whatsapp: Optional[str] = None
    email: Optional[str] = None
    social_handle: Optional[str] = None
    preferred_channel: Optional[ChannelType] = None
    stage: Optional[LeadStage] = None
    notes: Optional[str] = None

    @field_validator("preferred_channel", mode="before")
    @classmethod
    def normalize_channel(cls, v: object) -> object:
        return _normalize_channel(v)

    @field_validator("stage", mode="before")
    @classmethod
    def normalize_stage(cls, v: object) -> object:
        return _normalize_upper_enum(v)


class LeadMutationResponse(BaseModel):
    lead: Lead
    xp_earned: int
    xp_breakdown: Dict[str, int]
    new_total_xp: Optional[int] = None
    new_badge: Optional[str] = None


class PhonebookContactInput(BaseModel):
    raw_name: str
    phone: str


class PhonebookSyncRequest(BaseModel):
    tenant_id: str = "tenant-demo"
    sales_id: Optional[int] = None
    contacts: List[PhonebookContactInput]


class PhonebookSyncItemResult(BaseModel):
    raw_name: str
    phone: str
    is_valid: bool
    reason: Optional[str] = None
    lead_id: Optional[int] = None
    pic_name: Optional[str] = None
    pic_role: Optional[str] = None
    company_name: Optional[str] = None
    warmup_draft: Optional[str] = None
    xp_earned: int = 0


class PhonebookSyncResponse(BaseModel):
    synced_count: int
    valid_count: int
    total_xp_earned: int
    new_total_xp: Optional[int] = None
    new_badge: Optional[str] = None
    results: List[PhonebookSyncItemResult]


class GenerateOutreachRequest(BaseModel):
    channel: Optional[ChannelType] = None
    custom_context: Optional[str] = None

    @field_validator("channel", mode="before")
    @classmethod
    def normalize_channel(cls, v: object) -> object:
        return _normalize_channel(v)


class OutreachVariation(BaseModel):
    angle: str
    subject: Optional[str] = None
    message: str


class GenerateOutreachResponse(BaseModel):
    lead_id: int
    channel: ChannelType
    variations: List[OutreachVariation]
    all_channels_preview: Dict[str, str]


class IncomingMessageRequest(BaseModel):
    lead_id: int
    channel: ChannelType = ChannelType.WHATSAPP
    message: str

    @field_validator("channel", mode="before")
    @classmethod
    def normalize_channel(cls, v: object) -> object:
        return _normalize_channel(v)


class IncomingMessageResponse(BaseModel):
    inbound_message: MessageLog
    sales_is_online: bool
    ai_replied: bool
    outbound_message: Optional[MessageLog] = None
    tool_calls_executed: List[str] = []
    appointment: Optional[Appointment] = None
    xp_awarded: int = 0
    new_total_xp: Optional[int] = None
    new_badge: Optional[str] = None
    warmup_intent: Optional[str] = None
    warmup_status: Optional[str] = None
    suggested_call_time: Optional[str] = None
    push_notification: Optional[Dict[str, object]] = None
