from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional
from datetime import datetime

router = APIRouter(prefix="/onboarding", tags=["Onboarding & ICP Enrichment"])

class UserOnboardingProfile(BaseModel):
    user_id: str
    full_name: str
    email: str
    city: str
    job_title: str
    company_name: Optional[str] = None
    industry: str
    user_goal: str                 # "NETWORKING", "B2B_SALES", "RECRUITING", "FOUNDER"
    target_icp_roles: List[str]    # Misal: ["Purchasing", "Owner / CEO", "IT Manager"]
    target_icp_industries: List[str] # Misal: ["Manufaktur", "F&B", "Konstruksi"]
    target_icp_cities: List[str]   # Misal: ["Bandung", "Jakarta", "Karawang"]

USER_PROFILES_STORE = {}

@router.post("/save-profile-icp")
def save_user_profile_and_icp(payload: UserOnboardingProfile):
    # Hitung XP awal berdasarkan kelengkapan data diri & ICP
    xp_bonus = 20
    if payload.email:
        xp_bonus += 15
    if payload.company_name:
        xp_bonus += 15
    if len(payload.target_icp_roles) >= 2:
        xp_bonus += 25

    record = payload.model_dump()
    record["xp_awarded"] = xp_bonus
    record["updated_at"] = datetime.utcnow().isoformat()
    USER_PROFILES_STORE[payload.user_id] = record

    return {
        "status": "SUCCESS",
        "message": "Profil & parameter ICP berhasil disimpan untuk personalisasi AI & rekomendasi kontak.",
        "xp_awarded": xp_bonus,
        "profile": record
    }

@router.get("/profile/{user_id}")
def get_user_profile(user_id: str):
    return USER_PROFILES_STORE.get(user_id, {"status": "NOT_FOUND"})
