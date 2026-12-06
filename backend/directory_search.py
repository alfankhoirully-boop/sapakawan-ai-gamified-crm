from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import List, Optional
import re

router = APIRouter(prefix="/directory", tags=["Getcontact Hashtag Directory & Apollo Credits"])

class UnlockContactRequest(BaseModel):
    user_id: str
    contact_id: str

class AddTagRequest(BaseModel):
    user_id: str
    contact_id: str
    new_hashtag: str

# Database komunitas contoh (Seed Crowdsourced Directory)
COMMUNITY_DIRECTORY = [
    {
        "id": "cnt_01",
        "full_name": "Budi Santoso",
        "job_title": "Purchasing Manager",
        "company": "PT Sinar Kemasan Nusantara",
        "city": "Bandung Barat",
        "industry": "Manufaktur & Packaging",
        "raw_phone": "081221457890",
        "masked_phone": "0812-****-7890",
        "raw_email": "budi.purchasing@sinarkemasan.co.id",
        "masked_email": "b***@sinarkemasan.co.id",
        "trust_score": 98,
        "contributor_count": 24,
        "hashtags": ["#PurchasingManager", "#PackagingBandung", "#DecisionMaker", "#FastRespon"]
    },
    {
        "id": "cnt_02",
        "full_name": "Ratna Wijaya",
        "job_title": "Head of Procurement & GA",
        "company": "PT Agro Pangan Sejahtera",
        "city": "Karawang",
        "industry": "F&B Manufacturing",
        "raw_phone": "081398112233",
        "masked_phone": "0813-****-2233",
        "raw_email": "ratna.proc@agropangan.id",
        "masked_email": "r***@agropangan.id",
        "trust_score": 95,
        "contributor_count": 19,
        "hashtags": ["#Procurement", "#FoodManufacturing", "#KarawangIndustri", "#VendorLabel"]
    },
    {
        "id": "cnt_03",
        "full_name": "Hendra Gunawan",
        "job_title": "Owner & Director",
        "company": "CV Mitra Logistik Mandiri",
        "city": "Bandung",
        "industry": "Logistik & Distribusi",
        "raw_phone": "081122009988",
        "masked_phone": "0811-****-9988",
        "raw_email": "hendra@mitralogistik.co.id",
        "masked_email": "h***@mitralogistik.co.id",
        "trust_score": 96,
        "contributor_count": 31,
        "hashtags": ["#OwnerBisnis", "#LogistikBandung", "#GudangWMS", "#Networking"]
    },
    {
        "id": "cnt_04",
        "full_name": "Sari Kusuma",
        "job_title": "IT & ERP Manager",
        "company": "PT Tekstil Prima Jaya",
        "city": "Cimahi",
        "industry": "Tekstil & Garmen",
        "raw_phone": "085720334455",
        "masked_phone": "0857-****-4455",
        "raw_email": "sari.it@tekstilprima.com",
        "masked_email": "s***@tekstilprima.com",
        "trust_score": 92,
        "contributor_count": 14,
        "hashtags": ["#ITManager", "#SAPBusinessOne", "#OdooERP", "#CimahiPabrik"]
    },
    {
        "id": "cnt_05",
        "full_name": "Dimas Pratama",
        "job_title": "Founder & Brand Owner",
        "company": "Kopi & Roastery Nusantara",
        "city": "Bandung",
        "industry": "F&B / Retail",
        "raw_phone": "081910203040",
        "masked_phone": "0819-****-3040",
        "raw_email": "dimas@kopinusantara.id",
        "masked_email": "d***@kopinusantara.id",
        "trust_score": 94,
        "contributor_count": 17,
        "hashtags": ["#FounderFnB", "#RoasteryBandung", "#POSKasir", "#Kolaborasi"]
    }
]

USER_WALLETS = {}
USER_UNLOCKED_IDS = {}

def _get_user_credits(user_id: str) -> int:
    return USER_WALLETS.setdefault(user_id, 10)  # Default 10 kredit Apollo gratis

def _get_unlocked_set(user_id: str) -> set:
    return USER_UNLOCKED_IDS.setdefault(user_id, set())

@router.get("/search")
def search_directory(q: str = "", hashtag: str = "", user_id: str = "sales_alfan"):
    credits = _get_user_credits(user_id)
    unlocked = _get_unlocked_set(user_id)

    query = q.strip().lower()
    tag_filter = hashtag.strip().lower()
    if tag_filter and not tag_filter.startswith("#"):
        tag_filter = "#" + tag_filter

    results = []
    for item in COMMUNITY_DIRECTORY:
        match_q = True
        if query:
            digits_q = re.sub(r"\D", "", query)
            in_text = (
                query in item["full_name"].lower()
                or query in item["job_title"].lower()
                or query in item["company"].lower()
                or query in item["city"].lower()
                or any(query in t.lower() for t in item["hashtags"])
            )
            in_phone = bool(digits_q and digits_q in item["raw_phone"])
            match_q = in_text or in_phone

        match_tag = True
        if tag_filter:
            match_tag = any(tag_filter == t.lower() for t in item["hashtags"])

        if match_q and match_tag:
            is_unlocked = item["id"] in unlocked
            results.append({
                "id": item["id"],
                "full_name": item["full_name"],
                "job_title": item["job_title"],
                "company": item["company"],
                "city": item["city"],
                "industry": item["industry"],
                "phone": item["raw_phone"] if is_unlocked else item["masked_phone"],
                "email": item["raw_email"] if is_unlocked else item["masked_email"],
                "is_unlocked": is_unlocked,
                "trust_score": item["trust_score"],
                "contributor_count": item["contributor_count"],
                "hashtags": item["hashtags"],
            })

    # Kumpulkan trending hashtags
    trending_tags = [
        "#PurchasingManager",
        "#OwnerBisnis",
        "#Procurement",
        "#ITManager",
        "#PackagingBandung",
        "#FounderFnB",
        "#KarawangIndustri"
    ]

    return {
        "user_id": user_id,
        "remaining_credits": credits,
        "trending_hashtags": trending_tags,
        "total_found": len(results),
        "results": results
    }

@router.post("/unlock")
def unlock_contact_with_credit(payload: UnlockContactRequest):
    credits = _get_user_credits(payload.user_id)
    unlocked = _get_unlocked_set(payload.user_id)

    target = next((c for c in COMMUNITY_DIRECTORY if c["id"] == payload.contact_id), None)
    if not target:
        raise HTTPException(status_code=404, detail="Kontak tidak ditemukan di direktori.")

    if payload.contact_id in unlocked:
        return {
            "status": "ALREADY_UNLOCKED",
            "remaining_credits": credits,
            "phone": target["raw_phone"],
            "email": target["raw_email"]
        }

    if credits <= 0:
        raise HTTPException(
            status_code=402,
            detail="Kredit pencarian habis! Tambah kredit lewat Sync Kontak, Daily Streak, atau Upgrade Pro."
        )

    USER_WALLETS[payload.user_id] = credits - 1
    unlocked.add(payload.contact_id)

    return {
        "status": "UNLOCKED",
        "message": f"Kontak {target['full_name']} berhasil dibuka (-1 Kredit).",
        "remaining_credits": USER_WALLETS[payload.user_id],
        "phone": target["raw_phone"],
        "email": target["raw_email"]
    }

@router.post("/add-hashtag")
def contribute_hashtag(payload: AddTagRequest):
    target = next((c for c in COMMUNITY_DIRECTORY if c["id"] == payload.contact_id), None)
    if not target:
        raise HTTPException(status_code=404, detail="Kontak tidak ditemukan.")

    clean_tag = re.sub(r"[^a-zA-Z0-9_]", "", payload.new_hashtag)
    if not clean_tag:
        raise HTTPException(status_code=400, detail="Format hashtag tidak valid.")
    formatted_tag = f"#{clean_tag}"

    if formatted_tag.lower() not in [t.lower() for t in target["hashtags"]]:
        target["hashtags"].append(formatted_tag)
        target["contributor_count"] += 1

    # Reward +1 kredit & +15 XP karena berkontribusi tag baru (Getcontact-style)
    USER_WALLETS[payload.user_id] = _get_user_credits(payload.user_id) + 1

    return {
        "status": "SUCCESS",
        "message": f"Tag {formatted_tag} ditambahkan! Kamu dapat +1 Kredit Pencarian & +15 XP.",
        "remaining_credits": USER_WALLETS[payload.user_id],
        "hashtags": target["hashtags"]
    }
