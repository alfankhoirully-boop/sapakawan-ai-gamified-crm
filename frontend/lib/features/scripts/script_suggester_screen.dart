import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../core/theme/duo_theme.dart';

class ScriptSuggesterScreen extends StatefulWidget {
  final String apiBaseUrl;

  const ScriptSuggesterScreen({
    super.key,
    this.apiBaseUrl = 'http://localhost:8000',
  });

  @override
  State<ScriptSuggesterScreen> createState() => _ScriptSuggesterScreenState();
}

class _ScriptSuggesterScreenState extends State<ScriptSuggesterScreen> {
  final TextEditingController _nameCtrl = TextEditingController(text: "Pak Budi");
  final TextEditingController _companyCtrl = TextEditingController(text: "PT Maju Jaya Kemasan");
  final TextEditingController _roleCtrl = TextEditingController(text: "Purchasing Manager");
  final TextEditingController _industryCtrl = TextEditingController(text: "Manufaktur & Packaging");
  final TextEditingController _solutionCtrl = TextEditingController(text: "label barcode industrial & sistem ERP/WMS terintegrasi");
  final TextEditingController _fordHintCtrl = TextEditingController(text: "hobi gowes akhir pekan & baru buka cabang gudang");

  String _relationType = "OLD_FRIEND";
  bool _isLoading = false;
  Map<String, dynamic>? _generatedData;

  @override
  void initState() {
    super.initState();
    _generateScripts();
  }

  Future<void> _generateScripts() async {
    setState(() => _isLoading = true);
    try {
      final resp = await http.post(
        Uri.parse('${widget.apiBaseUrl}/scripts/suggest'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "prospect_name": _nameCtrl.text.trim(),
          "company_name": _companyCtrl.text.trim(),
          "role_title": _roleCtrl.text.trim(),
          "industry": _industryCtrl.text.trim(),
          "relationship_type": _relationType,
          "product_solution": _solutionCtrl.text.trim(),
          "ford_hint": _fordHintCtrl.text.trim(),
        }),
      );

      if (resp.statusCode == 200) {
        setState(() => _generatedData = jsonDecode(resp.body));
      }
    } catch (_) {
      // Fallback lokal jika backend belum menyala
      final n = _nameCtrl.text.trim().isEmpty ? "Rekan" : _nameCtrl.text.trim();
      final c = _companyCtrl.text.trim().isEmpty ? "perusahaan" : _companyCtrl.text.trim();
      final r = _roleCtrl.text.trim();
      final s = _solutionCtrl.text.trim();
      final f = _fordHintCtrl.text.trim();

      setState(() {
        _generatedData = {
          "whatsapp_script": _relationType == "OLD_FRIEND"
              ? "Halo $n, apa kabar? Sehat ya sekeluarga? 😊\n\nTiba-tiba keingat lo nih soal $f. Lagi sibuk banget nggak di $c? Kalau nanti pas santai, boleh izin telpon bentar 2-3 menit? Pengen nyapa & denger kabar aja kok, nggak ada perlu apa-apa."
              : "Halo Pak/Bu $n ($r - $c), salam kenal!\n\nIzin menyapa singkat saja—kalau ada waktu luang 3 menit sore ini, bolehkah saya telepon sebentar untuk berkenalan dan bertukar insight operasional?",
          "call_script": {
            "stage_1_ford_basa_basi": [
              "[F - Family]: 'Gimana kabar keluarga di rumah, $n? Semua sehat-sehat ya?'",
              "[O - Occupation]: 'Sekarang di $c lagi pegang proyek atau target apa yang paling menyita waktu?'",
              "[R - Recreation]: 'Di tengah sibuknya kerjaan, masih sempat $f nggak nih?'",
              "[D - Dreams]: 'Target besar $n atau tim $c di tahun ini pengen ngejar pencapaian apa?'"
            ],
            "stage_2_spin_discovery": [
              "[S - Situation]: 'Boleh cerita dikit, alur operasional di $c saat ini sudah pakai sistem/vendor seperti apa?'",
              "[P - Problem]: 'Dari proses yang jalan sekarang, bagian mana yang paling sering bikin tim keteteran?'",
              "[I - Implication]: 'Kalau kendala itu kejadian pas orderan lagi tinggi, biasanya ngefek ke lembur tim atau komplain ya?'",
              "[N - Need-Payoff]: 'Seandainya proses itu bisa dipangkas pakai $s, seberapa membantu buat target tim $c?'"
            ],
            "stage_3_bant_qualification": [
              "[N - Need]: 'Jadi prioritas utama yang paling mendesak dibenahi saat ini adalah bagian tersebut ya?'",
              "[A - Authority]: 'Kalau nanti kita buatkan simulasi singkat, biasanya selain Bapak/Ibu, siapa lagi yang ikut review?'",
              "[T - Timeline]: 'Untuk rencana evaluasi vendor/sistem baru, targetnya mulai jalan di kuartal ini atau bulan depan?'",
              "[B - Budget]: 'Supaya estimasi yang saya siapkan pas dengan plafon di $c, ada kisaran anggaran khusus yang dialokasikan?'"
            ]
          },
          "cold_email": {
            "subject_options": [
              "Ide singkat efisiensi operasional di $c",
              "Pertanyaan singkat untuk $r $c"
            ],
            "body": "Halo Pak/Bu $n,\n\nSaya mengikuti perkembangan $c dan sangat mengapresiasi ekspansi tim Anda belakangan ini.\n\n[SPIN - Problem & Implication]\nBanyak $r mengeluhkan proses manual yang memakan waktu dan berisiko menimbulkan selisih data saat volume meningkat.\n\n[SPIN - Need-Payoff]\nKami membantu perusahaan serupa melalui $s agar tim bekerja lebih cepat dan terukur.\n\n[BANT - CTA]\nJika ini masuk prioritas evaluasi $c dalam 1-2 bulan ke depan, apakah Bapak/Ibu berkenan diskusi singkat 10 menit via Google Meet Kamis ini?\n\nSalam hangat,\n[Nama Anda]"
          }
        };
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: DuoPalette.featherGreen,
        behavior: SnackBarBehavior.floating,
        content: Text("$label berhasil disalin! (+10 XP)", style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final callData = _generatedData?['call_script'] as Map<String, dynamic>?;
    final emailData = _generatedData?['cold_email'] as Map<String, dynamic>?;

    return Scaffold(
      appBar: AppBar(
        title: const Text("AI Script Suggester"),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          // Form Input Target Prospek
          DuoCard(
            borderColor: DuoPalette.macawBlue,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "GENERATOR SCRIPT (FORD • SPIN • BANT)",
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: DuoPalette.macawBlue),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Text("Teman Lama / Kenalan"),
                        selected: _relationType == "OLD_FRIEND",
                        selectedColor: DuoPalette.featherGreen.withOpacity(0.2),
                        onSelected: (_) {
                          setState(() => _relationType = "OLD_FRIEND");
                          _generateScripts();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text("Prospek Baru (Cold)"),
                        selected: _relationType == "COLD_PROSPECT",
                        selectedColor: DuoPalette.foxOrange.withOpacity(0.2),
                        onSelected: (_) {
                          setState(() => _relationType = "COLD_PROSPECT");
                          _generateScripts();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _inputBox(_nameCtrl, "Nama Target")),
                    const SizedBox(width: 10),
                    Expanded(child: _inputBox(_roleCtrl, "Jabatan / PIC")),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _inputBox(_companyCtrl, "Perusahaan")),
                    const SizedBox(width: 10),
                    Expanded(child: _inputBox(_industryCtrl, "Industri")),
                  ],
                ),
                const SizedBox(height: 10),
                _inputBox(_fordHintCtrl, "Konteks FORD (Hobi / Keluarga / Kabar Terakhir)"),
                const SizedBox(height: 10),
                _inputBox(_solutionCtrl, "Solusi / Nilai yang Kamu Tawarkan"),
                const SizedBox(height: 14),
                Duo3DButton(
                  label: "Racik Ulang Script WA, Call & Email",
                  icon: Icons.auto_awesome_rounded,
                  color: DuoPalette.macawBlue,
                  shadowColor: DuoPalette.macawBlueShadow,
                  isLoading: _isLoading,
                  onPressed: _generateScripts,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (_generatedData != null) ...[
            // 1. WHATSAPP SCRIPT (FORD WARM-UP)
            DuoCard(
              borderColor: DuoPalette.featherGreen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "1. WA SCRIPT (FORD BASA-BASI HANGAT)",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: DuoPalette.maskGreen),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy_rounded, color: DuoPalette.featherGreen),
                        onPressed: () => _copyToClipboard(_generatedData!['whatsapp_script'], "Script WA"),
                      )
                    ],
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DuoPalette.polarBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _generatedData!['whatsapp_script'] ?? '',
                      style: const TextStyle(fontSize: 13.5, height: 1.45, color: DuoPalette.eelDark),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 2. CALL SCRIPT (FORD -> SPIN SELLING -> BANT)
            if (callData != null)
              DuoCard(
                borderColor: DuoPalette.foxOrange,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            "2. CALL SCRIPT (FORD → SPIN → BANT)",
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: DuoPalette.foxOrangeShadow),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy_rounded, color: DuoPalette.foxOrange),
                          onPressed: () {
                            final allCall = [
                              "--- TAHAP 1: FORD BASA-BASI ---",
                              ...(callData['stage_1_ford_basa_basi'] as List),
                              "\n--- TAHAP 2: SPIN SELLING ---",
                              ...(callData['stage_2_spin_discovery'] as List),
                              "\n--- TAHAP 3: BANT QUALIFICATION ---",
                              ...(callData['stage_3_bant_qualification'] as List),
                            ].join("\n");
                            _copyToClipboard(allCall, "Call Script Lengkap");
                          },
                        )
                      ],
                    ),
                    _scriptSectionTitle("Tahap A: Basa-Basi Empatik (FORD)", DuoPalette.featherGreen),
                    ...(callData['stage_1_ford_basa_basi'] as List).map((line) => _bulletText(line.toString())),
                    const SizedBox(height: 10),
                    _scriptSectionTitle("Tahap B: Gali Kebutuhan (SPIN Selling)", DuoPalette.macawBlue),
                    ...(callData['stage_2_spin_discovery'] as List).map((line) => _bulletText(line.toString())),
                    const SizedBox(height: 10),
                    _scriptSectionTitle("Tahap C: Validasi Kesiapan (BANT)", DuoPalette.beetlePurple),
                    ...(callData['stage_3_bant_qualification'] as List).map((line) => _bulletText(line.toString())),
                  ],
                ),
              ),
            const SizedBox(height: 16),

            // 3. COLD EMAIL SCRIPT (SPIN + BANT CTA)
            if (emailData != null)
              DuoCard(
                borderColor: DuoPalette.beetlePurple,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "3. COLD EMAIL (SPIN + BANT CTA)",
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: Color(0xFF8E44AD)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy_rounded, color: DuoPalette.beetlePurple),
                          onPressed: () => _copyToClipboard(emailData['body'], "Cold Email Script"),
                        )
                      ],
                    ),
                    Text(
                      "Opsi Subjek: ${(emailData['subject_options'] as List).join(' | ')}",
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: DuoPalette.macawBlue),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: DuoPalette.polarBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        emailData['body'] ?? '',
                        style: const TextStyle(fontSize: 13, height: 1.45, color: DuoPalette.eelDark),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _inputBox(TextEditingController ctrl, String label) {
    return TextField(
      controller: ctrl,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        filled: true,
        fillColor: DuoPalette.polarBg,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _scriptSectionTitle(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(title, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: color)),
    );
  }

  Widget _bulletText(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text("• $text", style: const TextStyle(fontSize: 13, height: 1.4, color: DuoPalette.eelDark)),
    );
  }
}
