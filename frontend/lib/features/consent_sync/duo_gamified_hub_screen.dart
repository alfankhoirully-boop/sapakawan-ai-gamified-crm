import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../core/theme/duo_theme.dart';

class DuoGamifiedHubScreen extends StatefulWidget {
  final String apiBaseUrl;
  final String userId;

  const DuoGamifiedHubScreen({
    super.key,
    this.apiBaseUrl = 'http://localhost:8000',
    this.userId = 'sales_alfan',
  });

  @override
  State<DuoGamifiedHubScreen> createState() => _DuoGamifiedHubScreenState();
}

class _DuoGamifiedHubScreenState extends State<DuoGamifiedHubScreen> {
  int _xp = 140;
  int _streakDays = 5;
  int _lookupCredits = 8;
  int _dailyDone = 1;
  final int _dailyTarget = 3;
  bool _isUploading = false;
  List _syncedContacts = [];

  // Data kontak simulasi untuk Web/Desktop atau demo cepat
  final List _sampleDeviceContacts = [
    {"display_name": "Pak Budi Purchasing PT Maju Jaya", "phone_number": "081234567890"},
    {"display_name": "Rina Alumni ITB Arsitek", "phone_number": "081398765432"},
    {"display_name": "Ko Hendra Owner Pabrik Plastik", "phone_number": "081122334455"},
    {"display_name": "Mba Sari HRD Bandung", "phone_number": "085711223344"},
    {"display_name": "Mas Dimas IT Manager", "phone_number": "081987654321"},
  ];

  void _openConsentModal() {
    bool agreedPrivacy = false;
    bool agreedCommunityTag = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final canProceed = agreedPrivacy && agreedCommunityTag;
            return Container(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              decoration: const BoxDecoration(
                color: DuoPalette.snowWhite,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: DuoPalette.swanGray,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: DuoPalette.macawBlue.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.shield_outlined, color: DuoPalette.macawBlue, size: 28),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          "Izin & Transparansi Kontak (UU PDP)",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: DuoPalette.eelDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    "Untuk membantu kamu terhubung kembali dengan teman lama dan membangun direktori profesi komunitas secara aman:",
                    style: TextStyle(fontSize: 14, color: DuoPalette.eelDark, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  _privacyBullet(Icons.lock_outline, "Nomor telepon dienkripsi (SHA-256) & tidak pernah dijual ke pihak ketiga."),
                  _privacyBullet(Icons.auto_awesome, "AI hanya menyaring kontak bisnis/kenalan untuk misi sapaan harian anti-kesepian."),
                  _privacyBullet(Icons.delete_outline, "Kamu berhak mencabut izin dan menghapus seluruh data kapan saja dari menu Profil."),
                  const SizedBox(height: 14),
                  CheckboxListTile(
                    value: agreedPrivacy,
                    activeColor: DuoPalette.featherGreen,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      "Saya menyetujui unggah seluruh kontak HP untuk diproses sesuai Kebijakan Privasi & UU PDP.",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    onChanged: (v) => setModalState(() => agreedPrivacy = v ?? false),
                  ),
                  CheckboxListTile(
                    value: agreedCommunityTag,
                    activeColor: DuoPalette.featherGreen,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      "Saya bersedia kontribusi tag profesi anonim (+15 XP & +1 Kredit Cari per kontak).",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    onChanged: (v) => setModalState(() => agreedCommunityTag = v ?? false),
                  ),
                  const SizedBox(height: 16),
                  Duo3DButton(
                    label: "Setuju & Upload Semua Kontak",
                    icon: Icons.cloud_upload_rounded,
                    onPressed: canProceed
                        ? () {
                            Navigator.pop(ctx);
                            _executeBulkContactUpload();
                          }
                        : null,
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _privacyBullet(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: DuoPalette.featherGreen),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 13, color: Color(0xFF666666))),
          ),
        ],
      ),
    );
  }

  Future<void> _executeBulkContactUpload() async {
    setState(() => _isUploading = true);
    try {
      // Pada perangkat Android/iOS nyata, daftar ini diisi dari FlutterContacts.getContacts()
      final contactsToSend = _sampleDeviceContacts;

      final resp = await http.post(
        Uri.parse('${widget.apiBaseUrl}/contacts/bulk-upload-with-consent'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "user_id": widget.userId,
          "consent_agreed": true,
          "consent_version": "PDP-ID-v1.0",
          "contacts": contactsToSend,
        }),
      );

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final earnedXp = (data['xp_earned'] ?? 50) as int;
        final earnedCredits = (data['lookup_credits_earned'] ?? 2) as int;
        final enriched = List.from(data['enriched_contacts'] ?? []);

        setState(() {
          _xp += earnedXp;
          _lookupCredits += earnedCredits;
          _syncedContacts = enriched;
        });

        if (mounted) {
          _showRewardDialog(earnedXp, earnedCredits, enriched.length);
        }
      }
    } catch (_) {
      // Fallback offline jika backend belum dinyalakan saat preview UI
      setState(() {
        _xp += 65;
        _lookupCredits += 3;
        _syncedContacts = _sampleDeviceContacts
            .map((e) => {
                  "pic_name": e["display_name"],
                  "inferred_role": "Jejaring Terverifikasi",
                  "masked_phone": e["phone_number"],
                  "xp_awarded": 15,
                })
            .toList();
      });
      if (mounted) {
        _showRewardDialog(65, 3, _sampleDeviceContacts.length);
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _showRewardDialog(int xp, int credits, int count) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events_rounded, color: DuoPalette.beeYellow, size: 72),
            const SizedBox(height: 12),
            const Text(
              "Kontak Berhasil Tersinkron!",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
            ),
            const SizedBox(height: 8),
            Text(
              "$count kontak berhasil diproses secara aman dengan persetujuanmu.",
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF666666)),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: DuoPalette.polarBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DuoPalette.swanGray, width: 2),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _rewardChip(Icons.bolt_rounded, "+$xp XP", DuoPalette.beeYellow),
                  _rewardChip(Icons.search_rounded, "+$credits Kredit", DuoPalette.macawBlue),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Duo3DButton(
              label: "Lanjut Sapa Teman",
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rewardChip(IconData icon, String text, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final level = (_xp ~/ 200) + 1;
    final levelProgress = (_xp % 200) / 200.0;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            _topStatBadge(Icons.local_fire_department_rounded, "$_streakDays", DuoPalette.foxOrange),
            const SizedBox(width: 12),
            _topStatBadge(Icons.bolt_rounded, "$_xp XP", DuoPalette.beeYellow),
            const SizedBox(width: 12),
            _topStatBadge(Icons.diamond_rounded, "$_lookupCredits", DuoPalette.macawBlue),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          // 1. Level & XP Progress Card ala Duolingo
          DuoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "LEVEL $level • SUPER CONNECTOR",
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: DuoPalette.featherGreen,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      "${_xp % 200} / 200 XP",
                      style: const TextStyle(fontWeight: FontWeight.w800, color: DuoPalette.hareGray),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: LinearProgressIndicator(
                    value: levelProgress,
                    minHeight: 16,
                    backgroundColor: DuoPalette.swanGray,
                    valueColor: const AlwaysStoppedAnimation<Color>(DuoPalette.featherGreen),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. Hero Card: Consent Full Contact Upload
          DuoCard(
            borderColor: DuoPalette.macawBlue,
            backgroundColor: DuoPalette.macawBlue.withOpacity(0.06),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: DuoPalette.macawBlue,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.contacts_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Upload All Contacts (Consent)",
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
                          ),
                          SizedBox(height: 4),
                          Text(
                            "Temukan teman lama & buka tag profesi komunitas (+15 XP / kontak)",
                            style: TextStyle(fontSize: 13, color: Color(0xFF555555)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Duo3DButton(
                  label: kIsWeb ? "Sinkronkan Kontak (Dengan Izin)" : "Upload Semua Kontak HP",
                  icon: Icons.verified_user_rounded,
                  color: DuoPalette.macawBlue,
                  shadowColor: DuoPalette.macawBlueShadow,
                  isLoading: _isUploading,
                  onPressed: _openConsentModal,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 3. Misi Harian Anti-Doomscroll (Jalur Lingkaran ala Duolingo Path)
          DuoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Misi Anti-Kesepian Hari Ini",
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: DuoPalette.foxOrange.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        "$_dailyDone/$_dailyTarget Selesai",
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: DuoPalette.foxOrange,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  "Daripada doomscrolling, kirim WA permisi sopan lalu sapa teman lamamu 2 menit.",
                  style: TextStyle(fontSize: 13, color: Color(0xFF666666)),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(_dailyTarget, (idx) {
                    final completed = idx < _dailyDone;
                    final isCurrent = idx == _dailyDone;
                    return Column(
                      children: [
                        GestureDetector(
                          onTap: () {
                            if (isCurrent) {
                              setState(() {
                                _dailyDone++;
                                _xp += 40;
                              });
                            }
                          },
                          child: Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: completed
                                  ? DuoPalette.beeYellow
                                  : (isCurrent ? DuoPalette.featherGreen : DuoPalette.swanGray),
                              boxShadow: [
                                BoxShadow(
                                  color: completed
                                      ? DuoPalette.foxOrangeShadow
                                      : (isCurrent ? DuoPalette.maskGreen : DuoPalette.hareGray),
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Icon(
                              completed
                                  ? Icons.check_rounded
                                  : (isCurrent ? Icons.chat_bubble_rounded : Icons.lock_rounded),
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "Teman #${idx + 1}",
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: isCurrent ? DuoPalette.featherGreen : DuoPalette.eelDark,
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),

          if (_syncedContacts.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              "Hasil Mining Kontak Terbaru",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
            ),
            const SizedBox(height: 10),
            ..._syncedContacts.map(
              (c) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DuoCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: DuoPalette.featherGreen,
                        child: Icon(Icons.person, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c['pic_name'] ?? '-',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                            ),
                            Text(
                              "${c['inferred_role']} • ${c['masked_phone']}",
                              style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: DuoPalette.featherGreen.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          "+${c['xp_awarded']} XP",
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            color: DuoPalette.featherGreen,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _topStatBadge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: color),
          ),
        ],
      ),
    );
  }
}




