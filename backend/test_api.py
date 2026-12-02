"""End-to-end API verification tests using FastAPI TestClient."""

from __future__ import annotations

import os
import sys
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from sqlmodel import SQLModel, create_engine

BACKEND_DIR = Path(__file__).resolve().parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

# Ensure tests run offline deterministically without external Gemini calls
os.environ["GEMINI_API_KEY"] = ""
TEST_DB_PATH = BACKEND_DIR / "test_crm_mvp.db"
os.environ["DATABASE_URL"] = f"sqlite:///{TEST_DB_PATH.as_posix()}"

import database  # noqa: E402
import main  # noqa: E402
from seed_data import seed_database_if_empty  # noqa: E402


@pytest.fixture(name="client")
def client_fixture():
    """Provide a fresh seeded database and TestClient for each test."""
    if TEST_DB_PATH.exists():
        TEST_DB_PATH.unlink()

    test_engine = create_engine(
        f"sqlite:///{TEST_DB_PATH.as_posix()}",
        connect_args={"check_same_thread": False},
    )
    database.engine = test_engine
    import ai_agent
    import seed_data

    ai_agent.engine = test_engine
    seed_data.engine = test_engine

    SQLModel.metadata.create_all(test_engine)
    seed_database_if_empty()

    with TestClient(main.app) as test_client:
        yield test_client

    test_engine.dispose()
    if TEST_DB_PATH.exists():
        TEST_DB_PATH.unlink()


def test_seed_data_and_leaderboard(client: TestClient) -> None:
    resp = client.get("/leaderboard/tenant-demo")
    assert resp.status_code == 200
    leaderboard = resp.json()
    assert len(leaderboard) == 3
    assert [row["name"] for row in leaderboard] == ["Alfan", "Riska", "Fiky"]
    assert leaderboard[0]["rank"] == 1
    assert leaderboard[0]["badge"] == "Pipeline Builder"

    leads_resp = client.get("/leads")
    assert leads_resp.status_code == 200
    assert len(leads_resp.json()) == 8


def test_create_and_update_lead_xp_and_validation(client: TestClient) -> None:
    # Fiky starts at 85 XP (id=3)
    # Valid full lead: +5 (company) +25 (WA) +20 (corp email) +15 (social) = +65 XP
    payload = {
        "tenant_id": "tenant-demo",
        "assigned_sales_id": 3,
        "company_name": "PT Sukses Sentosa",
        "pic_name": "Andi Wijaya",
        "pic_role": "IT Manager",
        "whatsapp": "081234567890",
        "email": "andi@suksessentosa.co.id",
        "social_handle": "linkedin.com/in/andiwijaya",
        "preferred_channel": "whatsapp",
    }
    res = client.post("/leads", json=payload)
    assert res.status_code == 201
    data = res.json()
    assert data["xp_earned"] == 65
    assert data["new_total_xp"] == 85 + 65  # 150 XP
    assert data["new_badge"] == "Lead Explorer"
    assert data["lead"]["wa_verified"] is True
    assert data["lead"]["email_verified"] is True

    # Lead with invalid landline and gmail.com -> only +5 XP for company_name
    invalid_payload = {
        "tenant_id": "tenant-demo",
        "assigned_sales_id": 3,
        "company_name": "CV Berkah Abadi",
        "pic_name": "Budi",
        "whatsapp": "0215551234",
        "email": "budi@gmail.com",
        "preferred_channel": "email",
    }
    res2 = client.post("/leads", json=invalid_payload)
    assert res2.status_code == 201
    data2 = res2.json()
    assert data2["xp_earned"] == 5
    assert data2["lead"]["wa_verified"] is False
    assert data2["lead"]["email_verified"] is False
    lead2_id = data2["lead"]["id"]

    # Update lead2 with valid +628 WA (+25) and corporate email (+20) => +45 XP
    upd_res = client.put(
        f"/leads/{lead2_id}",
        json={"whatsapp": "+6281299887766", "email": "budi@berkahabadi.id"},
    )
    assert upd_res.status_code == 200
    upd_data = upd_res.json()
    assert upd_data["xp_earned"] == 45
    assert upd_data["new_total_xp"] == 150 + 5 + 45  # 200 XP
    assert upd_data["lead"]["wa_verified"] is True
    assert upd_data["lead"]["email_verified"] is True

    # Re-updating notes only should award 0 XP (no duplicate farming)
    upd_notes = client.put(f"/leads/{lead2_id}", json={"notes": "Follow up Jumat"})
    assert upd_notes.status_code == 200
    assert upd_notes.json()["xp_earned"] == 0


def test_phonebook_sync_and_outreach_generation(client: TestClient) -> None:
    # Sync raw phonebook list with query param sales_id=2 (Riska starts at 280 XP)
    sync_res = client.post(
        "/leads/phonebook-sync?sales_id=2",
        json=[
            {"raw_name": "Pak Budi Purchasing PT Maju", "phone": "081234567890"},
            {"raw_name": "Kontak Invalid", "phone": "021889977"},
        ],
    )
    assert sync_res.status_code == 200
    sync_data = sync_res.json()
    assert sync_data["synced_count"] == 2
    assert sync_data["valid_count"] == 1
    assert sync_data["total_xp_earned"] == 10
    assert sync_data["new_total_xp"] == 290

    valid_item = sync_data["results"][0]
    assert valid_item["is_valid"] is True
    assert valid_item["pic_name"] == "Pak Budi"
    assert valid_item["pic_role"] == "Purchasing"
    assert valid_item["company_name"] == "PT Maju"
    assert "Halo Pak Budi" in valid_item["warmup_draft"]

    # Generate omnichannel outreach for newly created lead (FREE tier has 5x trial)
    lead_id = valid_item["lead_id"]
    for ch in ["whatsapp", "email", "linkedin", "instagram", "tiktok"]:
        outreach_res = client.post(
            f"/leads/{lead_id}/generate-outreach",
            json={"channel": ch},
        )
        assert outreach_res.status_code == 200
        outreach_data = outreach_res.json()
        assert outreach_data["channel"] == ch
        assert len(outreach_data["variations"]) >= 2
        if ch == "email":
            assert outreach_data["variations"][0]["subject"] is not None

    # 6th trial call on FREE tier hits 402 Payment Required
    sixth_res = client.post(
        f"/leads/{lead_id}/generate-outreach",
        json={"channel": "marketplace"},
    )
    assert sixth_res.status_code == 402

    # PRO user (Alfan, lead 1) can generate marketplace outreach without limits
    pro_res = client.post(
        "/leads/1/generate-outreach",
        json={"channel": "marketplace"},
    )
    assert pro_res.status_code == 200
    assert pro_res.json()["channel"] == "marketplace"


def test_toggle_offline_and_ai_auto_booking(client: TestClient) -> None:
    # Lead 1 is assigned to Alfan (id=1, initially online=True, total_xp=620)
    # 1) When online, incoming message should NOT trigger AI reply
    online_msg = client.post(
        "/webhook/incoming-message",
        json={
            "lead_id": 1,
            "channel": "whatsapp",
            "message": "Halo, boleh info harga paketnya?",
        },
    )
    assert online_msg.status_code == 200
    assert online_msg.json()["sales_is_online"] is True
    assert online_msg.json()["ai_replied"] is False

    # 2) Toggle Alfan offline
    toggle_res = client.post("/sales/1/toggle-online")
    assert toggle_res.status_code == 200
    assert toggle_res.json()["is_online"] is False

    # 3) Prospect asks pricing while Alfan is offline -> AI replies with catalog
    pricing_msg = client.post(
        "/webhook/incoming-message",
        json={
            "lead_id": 1,
            "channel": "whatsapp",
            "message": "Berapa harga paket dan fitur CRM-nya?",
        },
    )
    assert pricing_msg.status_code == 200
    pricing_data = pricing_msg.json()
    assert pricing_data["sales_is_online"] is False
    assert pricing_data["ai_replied"] is True
    assert pricing_data["outbound_message"]["is_ai_generated"] is True
    assert "Paket Growth" in pricing_data["outbound_message"]["content"]

    # 4) Prospect requests online meeting at 10:00 -> AI checks availability & books!
    booking_msg = client.post(
        "/webhook/incoming-message",
        json={
            "lead_id": 1,
            "channel": "whatsapp",
            "message": "Oke saya mau meeting online besok jam 10:00 ya",
        },
    )
    assert booking_msg.status_code == 200
    booking_data = booking_msg.json()
    assert booking_data["ai_replied"] is True
    assert "check_sales_availability" in booking_data["tool_calls_executed"]
    assert "book_appointment" in booking_data["tool_calls_executed"]
    assert booking_data["appointment"] is not None
    assert booking_data["appointment"]["meeting_type"] == "ONLINE_MEET"
    assert (
        booking_data["appointment"]["meeting_link_or_location"]
        == "https://meet.google.com/abc-defg-hij"
    )
    assert booking_data["xp_awarded"] == 75
    assert booking_data["new_total_xp"] == 620 + 75  # 695 XP

    # Verify Lead stage updated to MEETING_BOOKED
    lead_detail = client.get("/leads/1").json()
    assert lead_detail["lead"]["stage"] == "MEETING_BOOKED"

    # 5) Test OFFLINE_VISIT auto-booking on Lead 2 (+120 XP)
    offline_visit_msg = client.post(
        "/webhook/incoming-message",
        json={
            "lead_id": 2,
            "channel": "whatsapp",
            "message": "Bisa kunjungan offline visit ke kantor kami besok jam 14:00?",
        },
    )
    assert offline_visit_msg.status_code == 200
    visit_data = offline_visit_msg.json()
    assert visit_data["appointment"]["meeting_type"] == "OFFLINE_VISIT"
    assert visit_data["xp_awarded"] == 120
    assert visit_data["new_total_xp"] == 695 + 120  # 815 XP


def test_daily_humanized_call_quest_permission_flow(client: TestClient) -> None:
    # 1) Fetch 4 polite no-pitch templates
    tpl_res = client.get("/warmup/templates")
    assert tpl_res.status_code == 200
    templates = tpl_res.json()
    assert len(templates) == 4
    assert {t["id"] for t in templates} == {
        "kontak_lama",
        "kenalan_event",
        "kontak_sibuk",
        "business_owner",
    }

    # 2) Fetch Daily Quest for Alfan (PRO, sales_id=1, starts at 620 XP)
    quest_res = client.get("/warmup/daily-quest?sales_id=1")
    assert quest_res.status_code == 200
    quest_data = quest_res.json()
    assert quest_data["subscription_tier"] == "PRO"
    assert quest_data["daily_limit"] == 20
    assert quest_data["total_quests"] >= 5
    assert len(quest_data["four_phase_guide"]) == 4
    first_card = quest_data["quests"][0]
    assert first_card["status"] == "READY_TO_ASK"
    quest_id = first_card["quest_id"]

    # 3) Logging call BEFORE sending WA permission must be rejected (400)
    premature_call = client.post(
        "/warmup/log-call",
        json={"quest_id": quest_id, "life_business_update": "Coba langsung"},
    )
    assert premature_call.status_code == 400

    # 4) Step 1: Send WA Permisi (+10 XP) -> status becomes PERMISSION_SENT
    custom_msg = first_card["rendered_templates"]["kontak_lama"]
    perm_res = client.post(
        "/warmup/send-permission",
        json={
            "quest_id": quest_id,
            "template_id": "kontak_lama",
            "message": custom_msg,
        },
    )
    assert perm_res.status_code == 200
    perm_data = perm_res.json()
    assert perm_data["xp_earned"] == 10
    assert perm_data["new_total_xp"] == 630
    assert perm_data["quest"]["status"] == "PERMISSION_SENT"
    assert perm_data["whatsapp_url"].startswith("https://wa.me/62")

    # 5) Step 2: Log Call (+30 XP) + Life/Business Update (+20 XP) => +50 XP
    call_res = client.post(
        "/warmup/log-call",
        json={
            "quest_id": quest_id,
            "completed_phases": ["phase_1", "phase_2", "phase_3", "phase_4"],
            "life_business_update": "Pak Budi baru ekspansi gudang ke Surabaya dan anak keduanya masuk kuliah.",
        },
    )
    assert call_res.status_code == 200
    call_data = call_res.json()
    assert call_data["xp_earned"] == 50
    assert call_data["xp_breakdown"] == {
        "call_completed": 30,
        "life_business_update": 20,
    }
    assert call_data["new_total_xp"] == 680
    assert call_data["quest"]["status"] == "CALL_COMPLETED"
    assert len(call_data["quest"]["completed_phases"]) == 4


def test_realtime_permission_reply_notification_flow(client: TestClient) -> None:
    # 1) Register FCM device token for Alfan (sales_id=1)
    reg_res = client.post(
        "/sales/1/register-device",
        json={"fcm_device_token": "fcm-token-alfan-pixel-9"},
    )
    assert reg_res.status_code == 200
    assert reg_res.json()["fcm_device_token"] == "fcm-token-alfan-pixel-9"
    assert reg_res.json()["registered"] is True

    # Toggle Alfan offline to prove Offline Auto-Reply is suppressed for PERMISSION_SENT leads
    client.post("/sales/1/toggle-online", json={"is_online": False})

    # 2) Send WA permission for quest #1 (lead_id=1) -> PERMISSION_SENT
    quest_data = client.get("/warmup/daily-quest?sales_id=1").json()
    quest_1 = quest_data["quests"][0]
    quest_2 = quest_data["quests"][1]

    client.post("/warmup/send-permission", json={"quest_id": quest_1["quest_id"]})
    client.post("/warmup/send-permission", json={"quest_id": quest_2["quest_id"]})

    # 3) Prospect 2 defers ("Maaf lagi rapat, nanti sore atau besok aja ya") -> PERMISSION_DEFERRED
    defer_res = client.post(
        "/webhook/incoming-message",
        json={
            "lead_id": quest_2["lead_id"],
            "channel": "whatsapp",
            "message": "Maaf lagi rapat, nanti sore atau besok aja ya",
        },
    )
    assert defer_res.status_code == 200
    defer_data = defer_res.json()
    assert defer_data["ai_replied"] is False
    assert defer_data["warmup_intent"] == "PERMISSION_DEFERRED"
    assert defer_data["warmup_status"] == "PERMISSION_DEFERRED"
    assert defer_data["push_notification"] is None

    # 4) Prospect 1 grants permission with time ("Boleh, siap telpon aja jam 2 ya")
    grant_res = client.post(
        "/webhook/incoming-message",
        json={
            "lead_id": quest_1["lead_id"],
            "channel": "whatsapp",
            "message": "Boleh, siap telpon aja jam 2 ya",
        },
    )
    assert grant_res.status_code == 200
    grant_data = grant_res.json()
    assert grant_data["ai_replied"] is False
    assert grant_data["outbound_message"] is None
    assert grant_data["warmup_intent"] == "PERMISSION_GRANTED"
    assert grant_data["warmup_status"] == "READY_TO_CALL"
    assert grant_data["suggested_call_time"] == "14:00"
    assert grant_data["push_notification"]["sent"] is True
    assert grant_data["push_notification"]["priority"] == "high"
    assert grant_data["push_notification"]["device_token"] == "fcm-token-alfan-pixel-9"
    assert grant_data["push_notification"]["data"]["badge"] == "IZIN TELEPON DITERIMA"
    assert grant_data["push_notification"]["data"]["quest_id"] == str(quest_1["quest_id"])

    # 5) Complete call from READY_TO_CALL status (+50 XP)
    call_res = client.post(
        "/warmup/log-call",
        json={
            "quest_id": quest_1["quest_id"],
            "completed_phases": ["phase_1", "phase_2"],
            "life_business_update": "Diskusi lancar, akan ekspansi Q2.",
        },
    )
    assert call_res.status_code == 200
    assert call_res.json()["xp_earned"] == 50
    assert call_res.json()["quest"]["status"] == "CALL_COMPLETED"


def test_crowdsourced_directory_mining_and_freemium_gates(client: TestClient) -> None:
    # 1) FREE tier (Riska, sales_id=2) daily quest capped at 3 random contacts
    free_quest = client.get("/warmup/daily-quest?sales_id=2")
    assert free_quest.status_code == 200
    assert free_quest.json()["subscription_tier"] == "FREE"
    assert free_quest.json()["daily_limit"] == 3
    assert free_quest.json()["total_quests"] == 3

    # FREE user cannot use PRO tag filter on daily quest (402)
    tag_blocked = client.get("/warmup/daily-quest?sales_id=2&tag=Purchasing")
    assert tag_blocked.status_code == 402

    # PRO user (Alfan, sales_id=1) can filter daily quest by tag
    pro_tag_quest = client.get("/warmup/daily-quest?sales_id=1&tag=Procurement")
    assert pro_tag_quest.status_code == 200
    assert pro_tag_quest.json()["total_quests"] >= 1

    # 2) Mine & sync enriched contact (+15 XP & +1 lookup credit)
    # Riska starts at 280 XP, 5 lookup_credits
    mine_res = client.post(
        "/contacts/mine-and-sync",
        json={
            "sales_id": 2,
            "contacts": [
                {
                    "raw_name": "Pak Dani Arsitek Bandung",
                    "phone": "081388990011",
                    "profession": "Arsitek",
                    "company_name": "Studio Ruang Nusantara",
                    "city": "Bandung",
                }
            ],
        },
    )
    assert mine_res.status_code == 200
    mine_data = mine_res.json()
    assert mine_data["enriched_count"] == 1
    assert mine_data["total_xp_earned"] == 15
    assert mine_data["total_credits_earned"] == 1
    assert mine_data["new_total_xp"] == 295
    assert mine_data["new_lookup_credits"] == 6
    assert mine_data["results"][0]["contributor_count"] >= 20

    # 3) FREE directory search: masked numbers + max 3 searches/day
    for expected_used in (1, 2, 3):
        search_res = client.get("/directory/search?query=Arsitek&sales_id=2")
        assert search_res.status_code == 200
        sdata = search_res.json()
        assert sdata["daily_lookup_used"] == expected_used
        assert len(sdata["results"]) >= 1
        assert sdata["results"][0]["is_masked"] is True
        assert "****" in sdata["results"][0]["phone_display"]
        assert sdata["results"][0]["can_add_to_outreach"] is False

    # 4th FREE search on same day is blocked with 402
    fourth_search = client.get("/directory/search?query=Purchasing&sales_id=2")
    assert fourth_search.status_code == 402

    # 4) PRO directory search (sales_id=1): unlimited, unmasked, and can add to Outreach
    pro_search = client.get("/directory/search?query=Arsitek&sales_id=1")
    assert pro_search.status_code == 200
    pdata = pro_search.json()
    assert pdata["subscription_tier"] == "PRO"
    assert pdata["results"][0]["is_masked"] is False
    assert "****" not in pdata["results"][0]["phone_display"]
    assert pdata["results"][0]["can_add_to_outreach"] is True

    profile_id = pdata["results"][0]["id"]
    add_res = client.post(
        f"/directory/{profile_id}/add-to-outreach", json={"sales_id": 1}
    )
    assert add_res.status_code == 200
    assert add_res.json()["lead"]["whatsapp"] == "081388990011"

    # 5) Switch Riska FREE -> PRO via /sales/2/subscription & verify profile endpoint
    switch_res = client.post(
        "/sales/2/subscription", json={"subscription_tier": "PRO"}
    )
    assert switch_res.status_code == 200
    assert switch_res.json()["subscription_tier"] == "PRO"
    assert "Anti-Doomscroller" in switch_res.json()["social_badges"]
