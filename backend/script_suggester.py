from fastapi import APIRouter
from pydantic import BaseModel
from typing import Optional, Dict, Any

router = APIRouter(prefix="/scripts", tags=["AI Script Suggester (FORD, SPIN, BANT)"])

class ScriptSuggestionRequest(BaseModel):
    prospect_name: str
    company_name: Optional[str] = "perusahaan Bapak/Ibu"
    role_title: Optional[str] = "PIC / Decision Maker"
    industry: Optional[str] = "Manufaktur & Bisnis"
    relationship_type: str = "OLD_FRIEND"  # OLD_FRIEND, COLD_PROSPECT, EVENT_CONNECTION
    product_solution: str = "sistem efisiensi operasional & label/packaging terintegrasi"
    ford_hint: Optional[str] = None        # Misal: "Hobi gowes / baru pindah kantor / punya anak kecil"

@router.post("/suggest")
def generate_sales_and_warmup_scripts(req: ScriptSuggestionRequest) -> Dict[str, Any]:
    name = req.prospect_name.strip() or "Rekan"
    comp = req.company_name.strip() if req.company_name else "perusahaan Bapak/Ibu"
    role = req.role_title.strip() if req.role_title else "PIC"
    ind = req.industry.strip() if req.industry else "industri terkait"
    sol = req.product_solution.strip()
    ford_note = req.ford_hint.strip() if req.ford_hint else "kesibukan & kabar keluarga akhir-akhir ini"

    # 1. WHATSAPP SCRIPT (Berbasis FORD: Family, Occupation, Recreation, Dreams)
    if req.relationship_type == "OLD_FRIEND":
        wa_script = (
            f"Halo {name}, apa kabar? Sehat ya sekeluarga? 😊\n\n"
            f"Tiba-tiba keingat lo nih soal {ford_note}. Lagi sibuk banget nggak di {comp}? "
            f"Kalau nanti pas jam santai, boleh izin telpon bentar 2-3 menit? "
            f"Pengen nyapa & denger kabar aja kok, nggak ada perlu apa-apa."
        )
    else:
        wa_script = (
            f"Halo Pak/Bu {name} ({role} - {comp}), salam kenal! Saya lihat aktivitas {comp} di bidang {ind} berkembang pesat.\n\n"
            f"Izin menyapa singkat saja Pak/Bu—kalau ada waktu luang 3 menit sore ini atau besok, "
            f"bolehkah saya telepon sebentar untuk berkenalan dan bertukar insight soal operasional {ind}?"
        )

    # 2. CALL SCRIPT (Tahap 1: FORD Ice-Breaking -> Tahap 2: SPIN Selling -> Tahap 3: BANT Halus)
    call_script = {
        "stage_1_ford_basa_basi": [
            f"[F - Family]: 'Gimana kabar keluarga di rumah, {name}? Semua sehat-sehat ya?'",
            f"[O - Occupation]: 'Sekarang di {comp} lagi pegang proyek atau target apa yang paling menyita waktu?'",
            f"[R - Recreation]: 'Di tengah sibuknya kerjaan, masih sempat {ford_note} nggak nih?'",
            f"[D - Dreams]: 'Target besar {name} atau tim {comp} di tahun ini pengen ngejar pencapaian apa?'"
        ],
        "stage_2_spin_discovery": [
            f"[S - Situation]: 'Boleh cerita dikit, alur kerja {ind} di {comp} saat ini sudah pakai sistem/vendor seperti apa?'",
            f"[P - Problem]: 'Dari proses yang jalan sekarang, bagian mana yang paling sering bikin tim lapangan atau admin keteteran?'",
            f"[I - Implication]: 'Kalau kendala itu kejadian pas orderan lagi tinggi, biasanya ngefek ke lembur tim atau komplain pengiriman ya?'",
            f"[N - Need-Payoff]: 'Seandainya proses itu bisa dipangkas otomatis pakai {sol}, seberapa membantu buat target tim {comp} bulan ini?'"
        ],
        "stage_3_bant_qualification": [
            "[N - Need]: 'Jadi prioritas utama yang paling mendesak dibenahi saat ini adalah bagian tersebut ya Pak/Bu?'",
            "[A - Authority]: 'Kalau nanti kita buatkan simulasi/penawaran singkat, biasanya selain Bapak/Ibu, siapa lagi di tim yang ikut review?'",
            "[T - Timeline]: 'Untuk rencana implementasi atau evaluasi vendor baru, targetnya mulai jalan di kuartal ini atau bulan depan?'",
            "[B - Budget]: 'Supaya estimasi yang saya siapkan pas dengan plafon operasional di {comp}, ada kisaran anggaran khusus yang biasa dialokasikan?'"
        ]
    }

    # 3. COLD EMAIL SCRIPT (Struktur SPIN + BANT Call-to-Action)
    cold_email = {
        "subject_options": [
            f"Ide singkat efisiensi operasional {ind} di {comp}",
            f"Pertanyaan singkat untuk {role} {comp}",
            f"Bantu tim {comp} pangkas bottleneck {ind}"
        ],
        "body": (
            f"Halo Pak/Bu {name},\n\n"
            f"Saya mengikuti perkembangan {comp} di sektor {ind} dan sangat mengapresiasi ekspansi tim Anda belakangan ini.\n\n"
            f"[SPIN - Situation & Problem]\n"
            f"Saat berdiskusi dengan beberapa {role} di industri {ind}, tantangan yang paling sering muncul adalah "
            f"proses manual yang memakan waktu dan berisiko menimbulkan selisih data saat volume pekerjaan meningkat.\n\n"
            f"[SPIN - Implication & Need-Payoff]\n"
            f"Jika dibiarkan, hal ini sering berdampak pada biaya lembur dan keterlambatan distribusi. "
            f"Kami membantu perusahaan serupa melalui {sol} sehingga tim bisa bekerja jauh lebih cepat dan terukur.\n\n"
            f"[BANT - Soft Qualification & CTA]\n"
            f"Jika ini termasuk prioritas evaluasi {comp} dalam 1-2 bulan ke depan, apakah Bapak/Ibu (atau rekan tim terkait) "
            f"berkenan berdiskusi singkat 10 menit via Google Meet Kamis ini pukul 10.00 atau 14.00 WIB?\n\n"
            f"Salam hangat,\n"
            f"[Nama Anda]"
        )
    }

    return {
        "status": "SUCCESS",
        "xp_bonus": 10,
        "prospect_summary": f"{name} ({role} @ {comp})",
        "whatsapp_script": wa_script,
        "call_script": call_script,
        "cold_email": cold_email
    }
