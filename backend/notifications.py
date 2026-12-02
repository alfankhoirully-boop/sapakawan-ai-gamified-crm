"""Push notifications (Firebase Admin FCM) and pre-call permission reply intent classifier."""

from __future__ import annotations

import json
import logging
import os
import re
from pathlib import Path
from typing import Any, Dict, Optional

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel
from sqlmodel import Session

from database import BASE_DIR, get_session
from models import Salesperson

logger = logging.getLogger("omnipulse.notifications")

router = APIRouter(tags=["Notifications & Devices"])

_firebase_initialized = False


class RegisterDeviceRequest(BaseModel):
    fcm_device_token: Optional[str] = None
    device_token: Optional[str] = None


class RegisterDeviceResponse(BaseModel):
    sales_id: int
    name: str
    fcm_device_token: str
    registered: bool


def _extract_suggested_call_time(message: str) -> Optional[str]:
    """Extract a human-readable call time suggestion from an Indonesian reply."""
    lower = message.lower()

    # Exact HH:MM or HH.MM pattern, e.g. "jam 14:00", "pukul 15.30"
    hhmm = re.search(r"(?:jam|pukul)?\s*\b(\d{1,2})[:.](\d{2})\b", lower)
    if hhmm:
        hh = int(hhmm.group(1))
        mm = int(hhmm.group(2))
        if 0 <= hh <= 23 and 0 <= mm <= 59:
            if hh < 12 and any(k in lower for k in ("siang", "sore", "petang")):
                hh += 12
            return f"{hh:02d}:{mm:02d}"

    # Hour-only Indonesian phrasing, e.g. "jam 2 ya", "jam 3 sore", "pukul 10"
    hour_only = re.search(r"(?:jam|pukul)\s*(\d{1,2})\b", lower)
    if hour_only:
        hh = int(hour_only.group(1))
        if 1 <= hh <= 23:
            # In Indonesian business hours, "jam 1".."jam 6" without "pagi"/"malam" means 13:00..18:00
            if 1 <= hh <= 6 and "pagi" not in lower and "subuh" not in lower:
                hh += 12
            elif 7 <= hh <= 11 and any(k in lower for k in ("malam", "malem")):
                hh += 12
            return f"{hh:02d}:00"

    if any(k in lower for k in ("sekarang", "skrg", "langsung")):
        return "Sekarang"
    if "habis dzuhur" in lower or "abis dzuhur" in lower:
        return "13:00"
    if "habis ashar" in lower or "abis ashar" in lower:
        return "16:00"
    if "sore" in lower:
        return "16:00"
    if "siang" in lower:
        return "13:00"
    if "pagi" in lower:
        return "09:00"

    return None


def _heuristic_classify_permission_reply(message: str) -> Dict[str, Optional[str]]:
    lower = message.lower().strip()
    suggested_time = _extract_suggested_call_time(message)

    defer_keywords = (
        "nanti",
        "sibuk",
        "lagi meeting",
        "sedang meeting",
        "lagi rapat",
        "sedang rapat",
        "belum bisa",
        "jangan sekarang",
        "jgn skrg",
        "minggu depan",
        "kapan-kapan",
        "kapan2",
        "tunda",
        "skip dulu",
        "besok aja",
        "besok saja",
        "lain waktu",
        "maaf belum",
        "di jalan",
        "lagi nyetir",
    )
    grant_keywords = (
        "boleh",
        "siap",
        "silakan",
        "silahkan",
        "oke",
        "ok",
        "baik",
        "bisa",
        "telpon",
        "telepon",
        "tlp",
        "call",
        "hubungi",
        "yuk",
        "monggo",
        "gas",
        "aman",
        "luang",
        "kosong",
    )

    has_defer = any(kw in lower for kw in defer_keywords)
    has_grant = any(kw in lower for kw in grant_keywords)

    if has_defer and not any(k in lower for k in ("boleh", "silakan", "silahkan", "siap")):
        return {
            "intent": "PERMISSION_DEFERRED",
            "suggested_call_time": suggested_time,
            "classifier_mode": "heuristic",
        }

    if has_grant or suggested_time is not None:
        return {
            "intent": "PERMISSION_GRANTED",
            "suggested_call_time": suggested_time,
            "classifier_mode": "heuristic",
        }

    return {
        "intent": "PERMISSION_DEFERRED",
        "suggested_call_time": suggested_time,
        "classifier_mode": "heuristic",
    }


def classify_permission_reply_intent(message: str) -> Dict[str, Optional[str]]:
    """Classify prospect reply to a pre-call WA permission message.

    Returns dict with keys:
      - intent: "PERMISSION_GRANTED" or "PERMISSION_DEFERRED"
      - suggested_call_time: extracted time string or None
      - classifier_mode: "gemini" or "heuristic"
    """
    api_key = os.getenv("GEMINI_API_KEY", "").strip()
    if not api_key or api_key.lower().startswith("your_"):
        return _heuristic_classify_permission_reply(message)

    try:
        from google import genai
        from google.genai import types

        client = genai.Client(api_key=api_key)
        model_name = os.getenv("GEMINI_MODEL", "gemini-2.5-flash")
        prompt = (
            "Klasifikasikan balasan WhatsApp prospek atas pesan permisi telepon.\n"
            'Balas HANYA JSON valid dengan format: {"intent": "PERMISSION_GRANTED"|"PERMISSION_DEFERRED", "suggested_call_time": string|null}.\n'
            f'Pesan prospek: "{message}"'
        )
        response = client.models.generate_content(
            model=model_name,
            contents=prompt,
            config=types.GenerateContentConfig(temperature=0.0),
        )
        raw = (response.text or "").strip()
        json_match = re.search(r"\{.*\}", raw, re.DOTALL)
        if json_match:
            parsed = json.loads(json_match.group(0))
            intent = str(parsed.get("intent", "")).upper()
            if intent in {"PERMISSION_GRANTED", "PERMISSION_DEFERRED"}:
                suggested = parsed.get("suggested_call_time") or _extract_suggested_call_time(message)
                return {
                    "intent": intent,
                    "suggested_call_time": str(suggested) if suggested else None,
                    "classifier_mode": "gemini",
                }
    except Exception:
        pass

    return _heuristic_classify_permission_reply(message)


def _get_firebase_credentials_path() -> Optional[Path]:
    env_path = os.getenv("FIREBASE_CREDENTIALS_PATH", "").strip()
    if env_path:
        candidate = Path(env_path)
        if candidate.exists():
            return candidate
    default_path = BASE_DIR / "firebase-credentials.json"
    if default_path.exists():
        return default_path
    return None


def send_high_priority_push_notification(
    device_token: Optional[str],
    title: str,
    body: str,
    data: Optional[Dict[str, str]] = None,
) -> Dict[str, Any]:
    """Send a high-priority FCM push notification, falling back to mock console log."""
    global _firebase_initialized

    payload_data = {k: str(v) for k, v in (data or {}).items()}
    creds_path = _get_firebase_credentials_path()

    if creds_path is not None and device_token:
        try:
            import firebase_admin
            from firebase_admin import credentials, messaging

            if not _firebase_initialized and not firebase_admin._apps:
                cred = credentials.Certificate(str(creds_path))
                firebase_admin.initialize_app(cred)
                _firebase_initialized = True

            msg = messaging.Message(
                notification=messaging.Notification(title=title, body=body),
                data=payload_data,
                token=device_token,
                android=messaging.AndroidConfig(
                    priority="high",
                    notification=messaging.AndroidNotification(
                        channel_id="warmup_permission_alerts",
                        priority="max",
                    ),
                ),
                apns=messaging.APNSConfig(
                    headers={"apns-priority": "10"},
                    payload=messaging.APNSPayload(
                        aps=messaging.Aps(sound="default", content_available=True)
                    ),
                ),
            )
            message_id = messaging.send(msg)
            logger.info("FCM high-priority notification sent: %s", message_id)
            return {
                "sent": True,
                "mode": "fcm",
                "priority": "high",
                "message_id": message_id,
                "device_token": device_token,
                "title": title,
                "body": body,
                "data": payload_data,
            }
        except Exception as exc:
            logger.warning("FCM send failed, falling back to mock log: %s", exc)

    # Mock / console log mode when firebase-credentials.json or token is absent
    mock_log = {
        "sent": True,
        "mode": "mock",
        "priority": "high",
        "device_token": device_token or "unregistered-mock-device",
        "title": title,
        "body": body,
        "data": payload_data,
    }
    logger.info("[MOCK FCM HIGH-PRIORITY PUSH] %s", json.dumps(mock_log))
    print(f"[MOCK FCM HIGH-PRIORITY PUSH] {json.dumps(mock_log)}")
    return mock_log


@router.post("/sales/{sales_id}/register-device", response_model=RegisterDeviceResponse)
def register_sales_device(
    sales_id: int,
    payload: RegisterDeviceRequest,
    session: Session = Depends(get_session),
) -> RegisterDeviceResponse:
    """Save a salesperson's mobile FCM device token for real-time push notifications."""
    salesperson = session.get(Salesperson, sales_id)
    if not salesperson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Salesperson with id {sales_id} not found",
        )

    token = (payload.fcm_device_token or payload.device_token or "").strip()
    if not token:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="fcm_device_token must not be empty",
        )

    salesperson.fcm_device_token = token
    session.add(salesperson)
    session.commit()
    session.refresh(salesperson)

    return RegisterDeviceResponse(
        sales_id=salesperson.id,  # type: ignore[arg-type]
        name=salesperson.name,
        fcm_device_token=token,
        registered=True,
    )
