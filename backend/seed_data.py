"""Initial database seeding for Human-First Social Networking & Sales Copilot MVP."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone

from sqlmodel import Session, select

from database import engine
from directory import (
    infer_industry_from_text,
    upsert_global_contact_profile,
)
from gamification import calculate_badge
from models import (
    ChannelType,
    GlobalContactProfile,
    Lead,
    LeadStage,
    MessageDirection,
    MessageLog,
    Salesperson,
    SubscriptionTier,
)


def seed_community_directory_if_empty(session: Session) -> int:
    """Seed crowdsourced community GlobalContactProfile entries when table is empty."""
    existing = session.exec(select(GlobalContactProfile)).first()
    if existing is not None:
        return 0

    community_contacts = [
        {
            "phone": "081234567890",
            "name": "Budi Santoso",
            "tags": ["Purchasing", "Head of Procurement", "PT Maju Nusantara", "Vendor B2B"],
            "industry": "Supply Chain & Manufaktur",
            "city": "Jakarta Selatan",
            "contributors": 14,
        },
        {
            "phone": "081199887766",
            "name": "Dewi Lestari",
            "tags": ["VP Operations", "Logistik", "PT Sinar Logistik"],
            "industry": "Supply Chain & Manufaktur",
            "city": "Surabaya",
            "contributors": 9,
        },
        {
            "phone": "081355667788",
            "name": "Rendra Wijaya",
            "tags": ["Founder", "Software House", "CV Karya Digital"],
            "industry": "Teknologi & Digital",
            "city": "Bandung",
            "contributors": 11,
        },
        {
            "phone": "082144556677",
            "name": "Nadia Putri",
            "tags": ["Brand Manager", "Kopi Senja Roastery", "F&B"],
            "industry": "Food & Beverage",
            "city": "Yogyakarta",
            "contributors": 7,
        },
        {
            "phone": "085677889900",
            "name": "Kevin Pratama",
            "tags": ["Growth Lead", "Live Commerce", "GlowUp Beauty"],
            "industry": "Retail & E-Commerce",
            "city": "Jakarta Barat",
            "contributors": 6,
        },
        {
            "phone": "081922334455",
            "name": "Hendra Gunawan",
            "tags": ["Owner", "Supplier Teknik", "Toko Teknik Jaya"],
            "industry": "Supply Chain & Manufaktur",
            "city": "Tangerang",
            "contributors": 8,
        },
        {
            "phone": "081277665544",
            "name": "Siti Rahma",
            "tags": ["Purchasing Manager", "PT Agro Makmur", "Agri-Tech"],
            "industry": "Agribisnis",
            "city": "Bogor",
            "contributors": 12,
        },
        {
            "phone": "081700112233",
            "name": "Dr. Arman Hakim",
            "tags": ["Direktur Operasional", "Klinik Medika", "Kesehatan"],
            "industry": "Kesehatan & Medis",
            "city": "Jakarta Pusat",
            "contributors": 10,
        },
        {
            "phone": "081388990011",
            "name": "Arif Pratama",
            "tags": ["Arsitek", "Principal Architect", "Studio Ruang Nusantara"],
            "industry": "Arsitektur & Konstruksi",
            "city": "Bandung",
            "contributors": 19,
        },
        {
            "phone": "081511223344",
            "name": "Maya Kusuma",
            "tags": ["Arsitek Interior", "Desain Komersial", "Kusuma Studio"],
            "industry": "Arsitektur & Konstruksi",
            "city": "Jakarta Selatan",
            "contributors": 8,
        },
    ]

    for item in community_contacts:
        prof = upsert_global_contact_profile(
            session,
            phone=item["phone"],  # type: ignore[arg-type]
            normalized_name=item["name"],  # type: ignore[arg-type]
            tags=item["tags"],  # type: ignore[arg-type]
            inferred_industry=item["industry"]  # type: ignore[arg-type]
            or infer_industry_from_text(*item["tags"]),  # type: ignore[arg-type]
            city=item["city"],  # type: ignore[arg-type]
            increment_contributor=False,
        )
        prof.contributor_count = int(item["contributors"])  # type: ignore[arg-type]
        session.add(prof)

    session.commit()
    return len(community_contacts)


def seed_database_if_empty(session: Session | None = None) -> bool:
    """Populate initial users, leads, message logs, and community directory when DB is empty."""
    owns_session = session is None
    db = session or Session(engine)

    try:
        existing_sales = db.exec(select(Salesperson)).first()
        if existing_sales is not None:
            seed_community_directory_if_empty(db)
            return False

        tenant_id = "tenant-demo"

        salespersons = [
            Salesperson(
                tenant_id=tenant_id,
                name="Alfan",
                email="alfan@omnipulse.id",
                is_online=True,
                total_xp=620,
                streak_days=7,
                badge=calculate_badge(620),
                subscription_tier=SubscriptionTier.PRO,
                lookup_credits=10,
            ),
            Salesperson(
                tenant_id=tenant_id,
                name="Riska",
                email="riska@omnipulse.id",
                is_online=True,
                total_xp=280,
                streak_days=4,
                badge=calculate_badge(280),
                subscription_tier=SubscriptionTier.FREE,
                lookup_credits=5,
            ),
            Salesperson(
                tenant_id=tenant_id,
                name="Fiky",
                email="fiky@omnipulse.id",
                is_online=False,
                total_xp=85,
                streak_days=2,
                badge=calculate_badge(85),
                subscription_tier=SubscriptionTier.FREE,
                lookup_credits=5,
            ),
        ]
        for sp in salespersons:
            db.add(sp)
        db.flush()

        alfan, riska, fiky = salespersons

        leads = [
            Lead(
                tenant_id=tenant_id,
                assigned_sales_id=alfan.id,
                company_name="PT Maju Nusantara",
                pic_name="Budi Santoso",
                pic_role="Head of Procurement",
                whatsapp="081234567890",
                wa_verified=True,
                email="budi.santoso@majunusantara.co.id",
                email_verified=True,
                social_handle="linkedin.com/in/budisantoso-proc",
                preferred_channel=ChannelType.WHATSAPP,
                stage=LeadStage.OUTREACH_SENT,
                notes="Teman lama dari konferensi pengadaan 2024.",
            ),
            Lead(
                tenant_id=tenant_id,
                assigned_sales_id=alfan.id,
                company_name="PT Sinar Logistik",
                pic_name="Dewi Lestari",
                pic_role="VP Operations",
                whatsapp="+6281199887766",
                wa_verified=True,
                email="dewi@sinarlogistik.id",
                email_verified=True,
                social_handle="linkedin.com/in/dewilestari-ops",
                preferred_channel=ChannelType.EMAIL,
                stage=LeadStage.REPLIED,
                notes="Sudah membalas email, minta dikirimkan proposal harga Growth.",
            ),
            Lead(
                tenant_id=tenant_id,
                assigned_sales_id=alfan.id,
                company_name="CV Karya Digital",
                pic_name="Rendra Wijaya",
                pic_role="Founder",
                whatsapp="081355667788",
                wa_verified=True,
                email="rendra@karyadigital.com",
                email_verified=True,
                social_handle="@rendra.digital",
                preferred_channel=ChannelType.LINKEDIN,
                stage=LeadStage.MEETING_BOOKED,
                notes="Demo minggu ini via Google Meet.",
            ),
            Lead(
                tenant_id=tenant_id,
                assigned_sales_id=riska.id,
                company_name="Kopi Senja Roastery",
                pic_name="Nadia Putri",
                pic_role="Brand Manager",
                whatsapp="082144556677",
                wa_verified=True,
                email=None,
                email_verified=False,
                social_handle="@kopisenja.id",
                preferred_channel=ChannelType.INSTAGRAM,
                stage=LeadStage.WARM_UP,
                notes="Kenalan komunitas kopi Yogyakarta.",
            ),
            Lead(
                tenant_id=tenant_id,
                assigned_sales_id=riska.id,
                company_name="GlowUp Beauty Store",
                pic_name="Kevin Pratama",
                pic_role="Growth Lead",
                whatsapp="085677889900",
                wa_verified=True,
                email="kevin@glowupbeauty.co.id",
                email_verified=True,
                social_handle="@glowup.official",
                preferred_channel=ChannelType.TIKTOK,
                stage=LeadStage.OUTREACH_SENT,
                notes="Lead dari live commerce TikTok.",
            ),
            Lead(
                tenant_id=tenant_id,
                assigned_sales_id=riska.id,
                company_name="Toko Teknik Jaya",
                pic_name="Hendra Gunawan",
                pic_role="Owner",
                whatsapp="081922334455",
                wa_verified=True,
                email=None,
                email_verified=False,
                social_handle="tokopedia.com/teknikjaya",
                preferred_channel=ChannelType.MARKETPLACE,
                stage=LeadStage.NEW,
                notes="Supplier B2B perkakas industri di marketplace.",
            ),
            Lead(
                tenant_id=tenant_id,
                assigned_sales_id=fiky.id,
                company_name="PT Agro Makmur",
                pic_name="Siti Rahma",
                pic_role="Purchasing Manager",
                whatsapp="+6281277665544",
                wa_verified=True,
                email="siti.rahma@agromakmur.co.id",
                email_verified=True,
                social_handle="linkedin.com/in/sitirahma-agro",
                preferred_channel=ChannelType.WHATSAPP,
                stage=LeadStage.WARM_UP,
                notes="Kontak lama pameran agri-tech 2025.",
            ),
            Lead(
                tenant_id=tenant_id,
                assigned_sales_id=fiky.id,
                company_name="PT Medika Sehat",
                pic_name="Dr. Arman Hakim",
                pic_role="Direktur Operasional",
                whatsapp="081700112233",
                wa_verified=True,
                email="arman@medikasehat.id",
                email_verified=True,
                social_handle="linkedin.com/in/armanhakim",
                preferred_channel=ChannelType.EMAIL,
                stage=LeadStage.WON,
                notes="Sudah closing Paket Growth tahunan.",
            ),
        ]
        for lead in leads:
            db.add(lead)
        db.flush()

        now = datetime.now(timezone.utc)
        messages = [
            MessageLog(
                lead_id=leads[0].id,  # type: ignore[arg-type]
                channel=ChannelType.WHATSAPP,
                direction=MessageDirection.OUTBOUND,
                content="Hai Pak Budi, apa kabar? Lama gak ngobrol nih!",
                is_ai_generated=False,
                timestamp=now - timedelta(hours=5),
            ),
            MessageLog(
                lead_id=leads[1].id,  # type: ignore[arg-type]
                channel=ChannelType.EMAIL,
                direction=MessageDirection.OUTBOUND,
                content="Halo Ibu Dewi, terlampir ringkasan solusi omnichannel CRM untuk tim operasional PT Sinar Logistik.",
                is_ai_generated=False,
                timestamp=now - timedelta(hours=4),
            ),
            MessageLog(
                lead_id=leads[1].id,  # type: ignore[arg-type]
                channel=ChannelType.EMAIL,
                direction=MessageDirection.INBOUND,
                content="Terima kasih infonya, boleh kirimkan estimasi biaya Paket Growth untuk 15 user?",
                is_ai_generated=False,
                timestamp=now - timedelta(hours=2),
            ),
            MessageLog(
                lead_id=leads[3].id,  # type: ignore[arg-type]
                channel=ChannelType.INSTAGRAM,
                direction=MessageDirection.OUTBOUND,
                content="Halo kak Nadia! Keren banget feed Kopi Senja, sukses terus untuk cabang barunya!",
                is_ai_generated=False,
                timestamp=now - timedelta(hours=1),
            ),
        ]
        for msg in messages:
            db.add(msg)

        db.commit()
        seed_community_directory_if_empty(db)
        return True
    finally:
        if owns_session:
            db.close()
