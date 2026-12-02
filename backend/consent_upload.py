from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field
from typing import List, Optional
from datetime import datetime
import hashlib
import re

router = APIRouter(prefix="/contacts", tags=["Consent Bulk Upload"])

class RawPhoneContact(BaseModel):
    display_name: str
    phone_number: str
    company_hint: Optional[str] = None
    role_hint: Optional[str] = None

class ConsentBulkUploadRequest(BaseModel):
    user_id: str
    consent_agreed: bool = Field(..., description="Wajib True sebagai persetujuan eksplisit UU PDP")
    consent_version: str = "PDP-ID-v1.0"
    contacts: List[RawPhoneContact]

def normalize_id_phone(phone: str) -> Optional[str]:
    digits = re.sub(r"\D", "", phone)
    if digits.startswith("62"):
        digits = "0" + digits[2:]
    if digits.startswith("08") and 10 <= len(digits) <= 14:
        return digits
    return None

def parse_contact_metadata(raw_name: str):
    # Heuristik ringan untuk memisahkan nama PIC, jabatan, dan perusahaan
    tokens = raw_name.strip().split()
    role_keywords = ["purchasing", "procurement", "hrd", "manager", "direktur", "owner", "ceo", "it", "finance", "marketing", "buyer", "logistik"]
    found_role = None
    found_company = None

    lower_name = raw_name.lower()
    for rk in role_keywords:
        if rk in lower_name:
            found_role = rk.capitalize()
            break

    if "pt " in lower_name or "cv " in lower_name or "tbk" in lower_name:
        idx = lower_name.find("pt ")
        if idx == -1:
            idx = lower_name.find("cv ")
        if idx != -1:
            found_company = raw_name[idx:].strip()

    clean_pic = tokens[0] if len(tokens) == 1 else " ".join(tokens[:2])
    return clean_pic, found_role, found_company

# Penyimpanan in-memory fallback agar langsung kompatibel dengan main.py yang ada
CONSENT_AUDIT_LOGS = []

@router.post("/bulk-upload-with-consent")
def bulk_upload_contacts_with_consent(payload: ConsentBulkUploadRequest):
    if not payload.consent_agreed:
        raise HTTPException(
            status_code=400,
            detail="Persetujuan eksplisit (consent_agreed=True) wajib diberikan sebelum memproses buku telepon."
        )

    valid_contacts = []
    seen_hashes = set()

    for c in payload.contacts:
        norm_phone = normalize_id_phone(c.phone_number)
        if not norm_phone:
            continue
        phone_hash = hashlib.sha256(norm_phone.encode()).hexdigest()[:16]
        if phone_hash in seen_hashes:
            continue
        seen_hashes.add(phone_hash)

        pic, role, company = parse_contact_metadata(c.display_name)
        valid_contacts.append({
            "phone_hash": phone_hash,
            "masked_phone": f"{norm_phone[:4]}-****-{norm_phone[-4:]}",
            "raw_phone": norm_phone,
            "pic_name": pic,
            "inferred_role": c.role_hint or role or "Kenalan / Profesional",
            "inferred_company": c.company_hint or company or "Jejaring Pribadi",
            "xp_awarded": 15 if (c.role_hint or role or company) else 10
        })

    total_xp = sum(item["xp_awarded"] for item in valid_contacts)
    credits_earned = max(1, len(valid_contacts) // 2)

    audit_entry = {
        "user_id": payload.user_id,
        "consent_version": payload.consent_version,
        "agreed_at": datetime.utcnow().isoformat(),
        "total_uploaded": len(payload.contacts),
        "valid_processed": len(valid_contacts)
    }
    CONSENT_AUDIT_LOGS.append(audit_entry)

    return {
        "status": "SUCCESS",
        "message": f"Berhasil menyinkronkan {len(valid_contacts)} kontak dengan persetujuan privasi.",
        "consent_receipt": audit_entry,
        "xp_earned": total_xp,
        "lookup_credits_earned": credits_earned,
        "enriched_contacts": valid_contacts
    }
