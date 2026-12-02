import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../core/theme/duo_theme.dart';

class DailyQuestsAndJournalScreen extends StatefulWidget {
  final String apiBaseUrl;
  final String userId;

  const DailyQuestsAndJournalScreen({
    super.key,
    this.apiBaseUrl = 'http://localhost:8000',
    this.userId = 'sales_alfan',
  });

  @override
  State<DailyQuestsAndJournalScreen> createState() => _DailyQuestsAndJournalScreenState();
}

class _DailyQuestsAndJournalScreenState extends State<DailyQuestsAndJournalScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _totalXp = 310;

  // Target Harian (Bisa diedit user)
  int _targetCalls = 5;
  int _targetWa = 15;
  int _targetMeetings = 2;

  // Realisasi Aktivitas Hari Ini (Sinkron otomatis dengan Quest + bisa disesuaikan di Jurnal)
  int _actualCalls = 2;
  int _actualWa = 6;
  int _actualMeetings = 1;

  // Riwayat hasil Canvasing & Data Enrichment lapangan
  final List _canvasingHistory = [
    {
      "company": "PT Sinar Plastik Karawang",
      "pic": "Pak Hendra (Purchasing)",
      "wa": "0812-****-8891",
      "notes": "Butuh label barcode thermal & ribbon wax resin per bulan.",
      "xp": 130,
    }
  ];

  // 8 Daily Quests Omnichannel + Lapangan
  final List _quests = [
    {
      "code": "WA_SAPA",
      "title": "Sapa Teman Lama di WhatsApp",
      "subtitle": "WA permisi hangat sebelum telepon (tanpa jualan)",
      "icon": Icons.chat_bubble_rounded,
      "color": DuoPalette.featherGreen,
      "shadow": DuoPalette.maskGreen,
      "done": 2,
      "target": 5,
      "xp": 20,
      "template": "Halo Mas/Mba [Nama], apa kabar? Izin nyapa sebentar, boleh telpon 2 menit pas lagi santai? Cuma pengen denger kabar aja kok."
    },
    {
      "code": "CALL_WARM",
      "title": "Telepon Silaturahmi & Follow-Up",
      "subtitle": "Ngobrol langsung via telepon 2-3 menit",
      "icon": Icons.call_rounded,
      "color": const Color(0xFF00B894),
      "shadow": const Color(0xFF008B6E),
      "done": 1,
      "target": 3,
      "xp": 35,
      "template": "Fase 1: Tanya kabar & kesibukan.\nFase 2: Dengarkan situasi operasional/kerja mereka tanpa memotong dengan brosur."
    },
    {
      "code": "CANVASING",
      "title": "Canvasing Lapangan & Data Enrichment",
      "subtitle": "Survey lokasi, catat PIC, WA & kebutuhan (+Hingga 145 XP)",
      "icon": Icons.store_mall_directory_rounded,
      "color": DuoPalette.cardinalRed,
      "shadow": const Color(0xFFCC3B3B),
      "done": 1,
      "target": 2,
      "xp": 60,
      "template": "Kunjungi lokasi target, observasi operasional, sapa resepsionis/security dengan ramah, dan lengkapi data PIC untuk bonus XP enrichment."
    },
    {
      "code": "LI_GREET",
      "title": "Sapa Teman di LinkedIn",
      "subtitle": "Komentar postingan & kirim DM silaturahmi",
      "icon": Icons.forum_rounded,
      "color": DuoPalette.macawBlue,
      "shadow": DuoPalette.macawBlueShadow,
      "done": 0,
      "target": 3,
      "xp": 20,
      "template": "Halo Pak/Bu [Nama], keren banget insight/update terbarunya di LinkedIn! Semoga proyeknya lancar terus ya."
    },
    {
      "code": "LI_CONNECT",
      "title": "Connect Teman Baru LinkedIn",
      "subtitle": "Tambah jaringan sesuai target ICP-mu",
      "icon": Icons.person_add_alt_1_rounded,
      "color": DuoPalette.beetlePurple,
      "shadow": const Color(0xFFA55EEA),
      "done": 2,
      "target": 5,
      "xp": 15,
      "template": "Halo [Nama], salam kenal! Saya juga aktif di ekosistem [Industri]. Senang bisa terhubung dan saling bertukar insight di sini."
    },
    {
      "code": "IG_DM",
      "title": "Cold DM Instagram Target / Owner",
      "subtitle": "Reply IG Story / feed brand target dengan obrolan santai",
      "icon": Icons.camera_alt_rounded,
      "color": const Color(0xFFE1306C),
      "shadow": const Color(0xFFB01E50),
      "done": 0,
      "target": 5,
      "xp": 20,
      "template": "Halo Kak / Min [Nama Brand], keren banget aktivitas & produk barunya di IG! Salam kenal ya, senang lihat brand lokal makin maju 🙌"
    },
    {
      "code": "TIKTOK_DM",
      "title": "Cold DM TikTok Creator / Bisnis",
      "subtitle": "Apresiasi video terbaru mereka lalu sapa lewat DM",
      "icon": Icons.music_note_rounded,
      "color": const Color(0xFF1E272E),
      "shadow": const Color(0xFF000000),
      "done": 0,
      "target": 5,
      "xp": 20,
      "template": "Halo Kak [Nama], barusan nonton VT terbarunya, daging banget insight-nya! Salam kenal ya Kak, sukses terus konten & usahanya 🔥"
    },
    {
      "code": "COLD_EMAIL",
      "title": "Cold Email Target ICP",
      "subtitle": "Kirim email singkat berbasis solusi spesifik",
      "icon": Icons.mark_email_unread_rounded,
      "color": DuoPalette.foxOrange,
      "shadow": DuoPalette.foxOrangeShadow,
      "done": 1,
      "target": 5,
      "xp": 25,
      "template": "Subjek: Ide singkat efisiensi operasional di [Nama Perusahaan]\n\nHalo Pak/Bu [Nama], saya perhatikan tim di [Perusahaan] sedang ekspansi..."
    },
  ];

  // State Daily Journaling
  String _selectedMood = "ENERGIZED";
  final TextEditingController _winsCtrl = TextEditingController();
  final TextEditingController _challengeCtrl = TextEditingController();
  final TextEditingController _gratitudeCtrl = TextEditingController();
  final TextEditingController _tomorrowCtrl = TextEditingController();
  bool _isSavingJournal = false;

  final List _savedJournals = [
    {
      "date": "Kemarin • 20:45 WIB",
      "mood": "ENERGIZED",
      "stats": "Call: 5/5 • WA: 16/15 • Ketemu: 2/2",
      "wins": "Berhasil ngobrol santai 5 menit sama Pak Budi & dapat kartu nama Purchasing saat canvasing.",
      "tomorrow": "Follow up penawaran & kirim 5 LinkedIn connect."
    }
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _winsCtrl.dispose();
    _challengeCtrl.dispose();
    _gratitudeCtrl.dispose();
    _tomorrowCtrl.dispose();
    super.dispose();
  }

  // ===========================================================================
  // MODAL KHUSUS: FORM CANVASING LAPANGAN & DATA ENRICHMENT
  // ===========================================================================
  void _openCanvasingEnrichmentModal(int questIndex) {
    final companyCtrl = TextEditingController();
    final areaCtrl = TextEditingController(text: "Bandung Barat / Padalarang");
    final picNameCtrl = TextEditingController();
    final picRoleCtrl = TextEditingController();
    final picWaCtrl = TextEditingController();
    final picEmailCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String selectedIndustry = "Manufaktur & Pabrik";

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          // Hitung estimasi XP real-time berdasarkan kelengkapan data enrichment
          int previewXp = 60;
          if (picNameCtrl.text.trim().isNotEmpty) previewXp += 15;
          if (picRoleCtrl.text.trim().isNotEmpty) previewXp += 10;
          if (picWaCtrl.text.trim().length >= 10) previewXp += 25;
          if (picEmailCtrl.text.contains('@')) previewXp += 20;
          if (notesCtrl.text.trim().length >= 10) previewXp += 15;

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.86,
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
              decoration: const BoxDecoration(
                color: DuoPalette.snowWhite,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(color: DuoPalette.swanGray, borderRadius: BorderRadius.circular(10)),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          "Survey Canvasing & Data Enrichment",
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: DuoPalette.featherGreen.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          "+$previewXp XP",
                          style: const TextStyle(fontWeight: FontWeight.w900, color: DuoPalette.maskGreen),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "Lengkapi data PIC & hasil observasi lapangan untuk membuka bonus XP enrichment.",
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF666666)),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: ListView(
                      children: [
                        _modalInput(companyCtrl, "Nama Perusahaan / Toko Target *", "Contoh: PT Berkah Kemasan", onChanged: (_) => setModalState(() {})),
                        const SizedBox(height: 10),
                        _modalInput(areaCtrl, "Area / Kawasan Kunjungan *", "Contoh: Kawasan Industri Cimahi", onChanged: (_) => setModalState(() {})),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          value: selectedIndustry,
                          decoration: InputDecoration(
                            labelText: "Bidang Industri",
                            filled: true,
                            fillColor: DuoPalette.polarBg,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          items: ["Manufaktur & Pabrik", "F&B / Resto", "Retail / Gudang", "Logistik", "Konstruksi", "Lainnya"]
                              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setModalState(() => selectedIndustry = v!),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          "DATA ENRICHMENT PIC (OPSIONAL TAPI BONUS XP BESAR)",
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: DuoPalette.macawBlue),
                        ),
                        const SizedBox(height: 8),
                        _modalInput(picNameCtrl, "Nama PIC (+15 XP)", "Contoh: Ibu Ratna", onChanged: (_) => setModalState(() {})),
                        const SizedBox(height: 10),
                        _modalInput(picRoleCtrl, "Jabatan PIC (+10 XP)", "Contoh: Purchasing / Kepala Gudang", onChanged: (_) => setModalState(() {})),
                        const SizedBox(height: 10),
                        _modalInput(picWaCtrl, "Nomor WhatsApp PIC (+25 XP)", "Contoh: 081234567890", keyboard: TextInputType.phone, onChanged: (_) => setModalState(() {})),
                        const SizedBox(height: 10),
                        _modalInput(picEmailCtrl, "Email PIC (+20 XP)", "Contoh: ratna@perusahaan.co.id", keyboard: TextInputType.emailAddress, onChanged: (_) => setModalState(() {})),
                        const SizedBox(height: 10),
                        _modalInput(notesCtrl, "Hasil Observasi & Kebutuhan Lapangan (+15 XP)", "Contoh: Pakai printer barcode Zebra, butuh label ukuran 100x50mm...", maxLines: 3, onChanged: (_) => setModalState(() {})),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Duo3DButton(
                    label: "Simpan Hasil Canvasing (+$previewXp XP)",
                    icon: Icons.check_circle_rounded,
                    color: DuoPalette.cardinalRed,
                    shadowColor: const Color(0xFFCC3B3B),
                    onPressed: companyCtrl.text.trim().isEmpty
                        ? null
                        : () async {
                            Navigator.pop(ctx);
                            setState(() {
                              _quests[questIndex]['done'] = (_quests[questIndex]['done'] as int) + 1;
                              _actualMeetings += 1;
                              _totalXp += previewXp;
                              _canvasingHistory.insert(0, {
                                "company": companyCtrl.text.trim(),
                                "pic": "${picNameCtrl.text.trim().isEmpty ? 'PIC Belum Dicatat' : picNameCtrl.text.trim()} (${picRoleCtrl.text.trim()})",
                                "wa": picWaCtrl.text.trim().isEmpty ? "-" : picWaCtrl.text.trim(),
                                "notes": notesCtrl.text.trim(),
                                "xp": previewXp,
                              });
                            });

                            try {
                              await http.post(
                                Uri.parse('${widget.apiBaseUrl}/quests/canvasing-enrichment'),
                                headers: {'Content-Type': 'application/json'},
                                body: jsonEncode({
                                  "user_id": widget.userId,
                                  "company_name": companyCtrl.text.trim(),
                                  "industry": selectedIndustry,
                                  "area_location": areaCtrl.text.trim(),
                                  "pic_name": picNameCtrl.text.trim(),
                                  "pic_role": picRoleCtrl.text.trim(),
                                  "pic_whatsapp": picWaCtrl.text.trim(),
                                  "pic_email": picEmailCtrl.text.trim(),
                                  "field_notes": notesCtrl.text.trim(),
                                }),
                              );
                            } catch (_) {}
                          },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _modalInput(
    TextEditingController ctrl,
    String label,
    String hint, {
    TextInputType keyboard = TextInputType.text,
    int maxLines = 1,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboard,
      maxLines: maxLines,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: DuoPalette.polarBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: DuoPalette.swanGray, width: 2),
        ),
      ),
    );
  }

  // ===========================================================================
  // MODAL ATUR TARGET HARIAN (CALL, WA, KETEMU LANGSUNG)
  // ===========================================================================
  void _openEditDailyTargetsDialog() {
    int tempCall = _targetCalls;
    int tempWa = _targetWa;
    int tempMeet = _targetMeetings;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text("Atur Target Harianmu", style: TextStyle(fontWeight: FontWeight.w900)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _stepperRow("Target Telepon (Call)", tempCall, (v) => setDlgState(() => tempCall = v)),
              const SizedBox(height: 12),
              _stepperRow("Target Sapa WhatsApp", tempWa, (v) => setDlgState(() => tempWa = v)),
              const SizedBox(height: 12),
              _stepperRow("Target Ketemu / Canvasing", tempMeet, (v) => setDlgState(() => tempMeet = v)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Batal")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: DuoPalette.featherGreen, foregroundColor: Colors.white),
              onPressed: () async {
                setState(() {
                  _targetCalls = tempCall;
                  _targetWa = tempWa;
                  _targetMeetings = tempMeet;
                });
                Navigator.pop(ctx);
                try {
                  await http.post(
                    Uri.parse('${widget.apiBaseUrl}/quests/targets'),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({
                      "user_id": widget.userId,
                      "target_calls": tempCall,
                      "target_wa": tempWa,
                      "target_meetings": tempMeet,
                    }),
                  );
                } catch (_) {}
              },
              child: const Text("Simpan Target", style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepperRow(String label, int value, ValueChanged<int> onChanged) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.remove_circle_outline, color: DuoPalette.cardinalRed),
              onPressed: value > 1 ? () => onChanged(value - 1) : null,
            ),
            Text("$value", style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            IconButton(
              icon: const Icon(Icons.add_circle_outline, color: DuoPalette.featherGreen),
              onPressed: () => onChanged(value + 1),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _logQuestStep(int index) async {
    final q = _quests[index];
    if (q['code'] == 'CANVASING') {
      _openCanvasingEnrichmentModal(index);
      return;
    }

    if (q['done'] >= q['target']) return;

    setState(() {
      q['done'] = (q['done'] as int) + 1;
      int gained = q['xp'] as int;
      if (q['done'] == q['target']) gained += 30;
      _totalXp += gained;

      // Sinkronkan counter jurnal otomatis
      if (q['code'] == 'WA_SAPA') _actualWa += 1;
      if (q['code'] == 'CALL_WARM') _actualCalls += 1;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: DuoPalette.featherGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Text("Mantap! +${q['xp']} XP dari ${q['title']}", style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    );

    try {
      await http.post(
        Uri.parse('${widget.apiBaseUrl}/quests/complete-step'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({"user_id": widget.userId, "quest_code": q['code'], "increment": 1}),
      );
    } catch (_) {}
  }

  Future<void> _submitJournal() async {
    if (_winsCtrl.text.trim().isEmpty) return;
    setState(() => _isSavingJournal = true);

    final hitAllTargets = _actualCalls >= _targetCalls && _actualWa >= _targetWa && _actualMeetings >= _targetMeetings;
    final bonusXp = hitAllTargets ? 95 : 45;

    try {
      await http.post(
        Uri.parse('${widget.apiBaseUrl}/quests/journal'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "user_id": widget.userId,
          "mood": _selectedMood,
          "calls_completed": _actualCalls,
          "wa_sent_or_replied": _actualWa,
          "meetings_completed": _actualMeetings,
          "target_calls": _targetCalls,
          "target_wa": _targetWa,
          "target_meetings": _targetMeetings,
          "wins_today": _winsCtrl.text.trim(),
          "challenges_today": _challengeCtrl.text.trim(),
          "gratitude_or_lesson": _gratitudeCtrl.text.trim(),
          "tomorrow_top_priority": _tomorrowCtrl.text.trim(),
        }),
      );
    } catch (_) {}

    if (mounted) {
      setState(() {
        _isSavingJournal = false;
        _totalXp += bonusXp;
        _savedJournals.insert(0, {
          "date": "Hari Ini • Baru saja",
          "mood": _selectedMood,
          "stats": "Call: $_actualCalls/$_targetCalls • WA: $_actualWa/$_targetWa • Ketemu: $_actualMeetings/$_targetMeetings",
          "wins": _winsCtrl.text.trim(),
          "tomorrow": _tomorrowCtrl.text.trim().isEmpty ? "-" : _tomorrowCtrl.text.trim(),
        });
        _winsCtrl.clear();
        _challengeCtrl.clear();
        _gratitudeCtrl.clear();
        _tomorrowCtrl.clear();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: DuoPalette.featherGreen,
          behavior: SnackBarBehavior.floating,
          content: Text(
            hitAllTargets
                ? "TRIPLE TARGET HIT! Jurnal tersimpan +$bonusXp XP!"
                : "Jurnal & laporan aktivitas tersimpan! +$bonusXp XP ditambahkan.",
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalDone = _quests.fold<int>(0, (sum, q) => sum + (q['done'] as int));
    final totalTarget = _quests.fold<int>(0, (sum, q) => sum + (q['target'] as int));

    return Scaffold(
      appBar: AppBar(
        title: const Text("Misi Lapangan & Jurnal"),
        actions: [
          IconButton(
            tooltip: "Atur Target Harian",
            icon: const Icon(Icons.tune_rounded, color: DuoPalette.macawBlue),
            onPressed: _openEditDailyTargetsDialog,
          ),
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: DuoPalette.beeYellow.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.bolt_rounded, color: DuoPalette.foxOrange, size: 20),
                const SizedBox(width: 4),
                Text("$_totalXp XP", style: const TextStyle(fontWeight: FontWeight.w900, color: DuoPalette.foxOrange)),
              ],
            ),
          )
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: DuoPalette.featherGreen,
          indicatorWeight: 4,
          labelColor: DuoPalette.featherGreen,
          unselectedLabelColor: DuoPalette.hareGray,
          labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          tabs: const [
            Tab(icon: Icon(Icons.flag_rounded), text: "Quests & Canvasing"),
            Tab(icon: Icon(Icons.auto_stories_rounded), text: "Jurnal & Target"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildQuestsTab(totalDone, totalTarget),
          _buildJournalTab(),
        ],
      ),
    );
  }

  Widget _buildQuestsTab(int totalDone, int totalTarget) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        // Scoreboard Target Harian (Call, WA, Ketemu)
        DuoCard(
          borderColor: DuoPalette.macawBlue,
          backgroundColor: DuoPalette.macawBlue.withOpacity(0.06),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "TARGET KONEKSI HARI INI",
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: DuoPalette.macawBlueShadow),
                  ),
                  GestureDetector(
                    onTap: _openEditDailyTargetsDialog,
                    child: const Text(
                      "Ubah Target ✎",
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: DuoPalette.macawBlue),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _miniTargetBox("Call", _actualCalls, _targetCalls, Icons.call_rounded, DuoPalette.featherGreen)),
                  const SizedBox(width: 8),
                  Expanded(child: _miniTargetBox("Chat WA", _actualWa, _targetWa, Icons.chat_rounded, DuoPalette.macawBlue)),
                  const SizedBox(width: 8),
                  Expanded(child: _miniTargetBox("Ketemu", _actualMeetings, _targetMeetings, Icons.handshake_rounded, DuoPalette.cardinalRed)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Daftar 8 Quests
        ...List.generate(_quests.length, (i) {
          final q = _quests[i];
          final done = q['done'] as int;
          final target = q['target'] as int;
          final finished = done >= target;
          final isCanvasing = q['code'] == 'CANVASING';

          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: DuoCard(
              borderColor: isCanvasing ? DuoPalette.cardinalRed : (finished ? DuoPalette.beeYellow : DuoPalette.swanGray),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: (q['color'] as Color).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(q['icon'] as IconData, color: q['color'] as Color, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              q['title'],
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: DuoPalette.eelDark),
                            ),
                            const SizedBox(height: 3),
                            Text(q['subtitle'], style: const TextStyle(fontSize: 12.5, color: Color(0xFF666666))),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: finished ? DuoPalette.beeYellow : DuoPalette.polarBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          finished ? "SELESAI" : "$done/$target",
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            color: finished ? Colors.white : DuoPalette.eelDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Duo3DButton(
                    label: isCanvasing
                        ? "Input Survey & Data Enrichment (+60~145 XP)"
                        : (finished ? "Target Tercapai!" : "+1 Selesai (+${q['xp']} XP)"),
                    icon: isCanvasing ? Icons.add_location_alt_rounded : Icons.check_rounded,
                    color: finished && !isCanvasing ? DuoPalette.beeYellow : (q['color'] as Color),
                    shadowColor: finished && !isCanvasing ? DuoPalette.foxOrangeShadow : (q['shadow'] as Color),
                    onPressed: finished && !isCanvasing ? null : () => _logQuestStep(i),
                  ),
                ],
              ),
            ),
          );
        }),

        // Log Hasil Canvasing & Data Enrichment Hari Ini
        if (_canvasingHistory.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text(
            "Hasil Canvasing & Enrichment Terbaru",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
          ),
          const SizedBox(height: 10),
          ..._canvasingHistory.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DuoCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(item['company'], style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
                        ),
                        Text(
                          "+${item['xp']} XP",
                          style: const TextStyle(fontWeight: FontWeight.w900, color: DuoPalette.featherGreen),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text("PIC: ${item['pic']} • WA: ${item['wa']}", style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    if ((item['notes'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text("Catatan: ${item['notes']}", style: const TextStyle(fontSize: 12, color: Color(0xFF666666))),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _miniTargetBox(String label, int actual, int target, IconData icon, Color color) {
    final reached = actual >= target;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: DuoPalette.snowWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: reached ? DuoPalette.featherGreen : DuoPalette.swanGray, width: 2),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            "$actual / $target",
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: reached ? DuoPalette.maskGreen : DuoPalette.eelDark),
          ),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: DuoPalette.hareGray)),
        ],
      ),
    );
  }

  Widget _buildJournalTab() {
    final moods = [
      {"code": "ENERGIZED", "emoji": "🔥", "label": "Semangat"},
      {"code": "CALM", "emoji": "😊", "label": "Tenang"},
      {"code": "TIRED", "emoji": "😮‍💨", "label": "Lelah"},
      {"code": "STRESSED", "emoji": "🌧️", "label": "Butuh Jeda"},
    ];

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        // Card Rekap Angka Aktivitas Hari Ini (Call, WA, Ketemu Orang)
        DuoCard(
          borderColor: DuoPalette.featherGreen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Capaian Aktivitas Hari Ini",
                    style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
                  ),
                  TextButton(
                    onPressed: _openEditDailyTargetsDialog,
                    child: const Text("Edit Target", style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const Text(
                "Sesuaikan jumlah orang yang berhasil kamu hubungi & temui hari ini:",
                style: TextStyle(fontSize: 12.5, color: Color(0xFF666666)),
              ),
              const SizedBox(height: 12),
              _activityCounterRow(
                "Berhasil Call Orang",
                _actualCalls,
                _targetCalls,
                Icons.call_rounded,
                DuoPalette.featherGreen,
                (val) => setState(() => _actualCalls = val),
              ),
              const SizedBox(height: 10),
              _activityCounterRow(
                "Berhasil Sapa / Chat WA",
                _actualWa,
                _targetWa,
                Icons.chat_bubble_rounded,
                DuoPalette.macawBlue,
                (val) => setState(() => _actualWa = val),
              ),
              const SizedBox(height: 10),
              _activityCounterRow(
                "Berhasil Ketemu Orang (Meet/Visit)",
                _actualMeetings,
                _targetMeetings,
                Icons.handshake_rounded,
                DuoPalette.cardinalRed,
                (val) => setState(() => _actualMeetings = val),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Form Refleksi Harian
        DuoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Refleksi & Jurnal Harian (+45~95 XP)",
                style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: moods.map((m) {
                  final active = _selectedMood == m['code'];
                  return GestureDetector(
                    onTap: () => setState(() => _selectedMood = m['code']!),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: active ? DuoPalette.macawBlue.withOpacity(0.15) : DuoPalette.polarBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: active ? DuoPalette.macawBlue : DuoPalette.swanGray, width: 2),
                      ),
                      child: Column(
                        children: [
                          Text(m['emoji']!, style: const TextStyle(fontSize: 24)),
                          const SizedBox(height: 4),
                          Text(
                            m['label']!,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: active ? DuoPalette.macawBlueShadow : DuoPalette.eelDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              _journalInput(
                controller: _winsCtrl,
                label: "1. Siapa orang paling berkesan yang kamu ajak bicara / temui hari ini?",
                hint: "Catat nama & poin obrolan penting mereka...",
              ),
              const SizedBox(height: 12),
              _journalInput(
                controller: _challengeCtrl,
                label: "2. Kendala di lapangan / telepon hari ini?",
                hint: "Misal: PIC sedang rapat luar kota, dijadwalkan ulang Kamis...",
              ),
              const SizedBox(height: 12),
              _journalInput(
                controller: _gratitudeCtrl,
                label: "3. Hal yang disyukuri / pelajaran hari ini?",
                hint: "Misal: Bersyukur diberi kelancaran perjalanan & kesehatan...",
              ),
              const SizedBox(height: 12),
              _journalInput(
                controller: _tomorrowCtrl,
                label: "4. Target orang yang akan dihubungi / dikunjungi besok?",
                hint: "Misal: Follow up 3 penawaran & canvasing area Cihampelas/Cimahi...",
              ),
              const SizedBox(height: 18),
              Duo3DButton(
                label: "Simpan Jurnal & Rekap Harian",
                icon: Icons.bookmark_added_rounded,
                isLoading: _isSavingJournal,
                onPressed: _submitJournal,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text("Riwayat Jurnal & Capaian", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        ..._savedJournals.map(
          (j) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DuoCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(j['date'], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: DuoPalette.macawBlue)),
                      Text(j['mood'], style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: DuoPalette.maskGreen)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: DuoPalette.polarBg, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      j['stats'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: DuoPalette.eelDark),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text("✨ Win: ${j['wins']}", style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text("🎯 Besok: ${j['tomorrow']}", style: const TextStyle(fontSize: 13, color: Color(0xFF666666))),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _activityCounterRow(
    String title,
    int actual,
    int target,
    IconData icon,
    Color color,
    ValueChanged<int> onChanged,
  ) {
    final reached = actual >= target;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: DuoPalette.polarBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: reached ? DuoPalette.featherGreen : DuoPalette.swanGray, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                Text(
                  "Target: $target orang ${reached ? '✅ Tercapai!' : ''}",
                  style: TextStyle(fontSize: 11.5, color: reached ? DuoPalette.maskGreen : const Color(0xFF666666)),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, size: 22),
            onPressed: actual > 0 ? () => onChanged(actual - 1) : null,
          ),
          Text("$actual", style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: DuoPalette.featherGreen, size: 22),
            onPressed: () => onChanged(actual + 1),
          ),
        ],
      ),
    );
  }

  Widget _journalInput({
    required TextEditingController controller,
    required String label,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: DuoPalette.eelDark)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLines: 2,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: DuoPalette.hareGray),
            filled: true,
            fillColor: DuoPalette.polarBg,
            contentPadding: const EdgeInsets.all(12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: DuoPalette.swanGray, width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: DuoPalette.featherGreen, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}


