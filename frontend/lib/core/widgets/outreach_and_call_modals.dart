import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/duo_theme.dart';

class OutreachAndCallModals {
  /// 1. MODAL TEMPLATE SIAP COPAS (Cold WA, Cold Email, DM, LinkedIn Connect)
  static void showCopyPasteTemplates({
    required BuildContext context,
    required String targetName,
    required String targetRole,
    required String targetCompany,
    String targetIndustry = "industri & operasional",
    String hashtagHint = "#Networking",
    VoidCallback? onActionCompleted,
  }) {
    final name = targetName.trim().isEmpty ? "Rekan" : targetName.trim();
    final role = targetRole.trim().isEmpty ? "PIC" : targetRole.trim();
    final comp = targetCompany.trim().isEmpty ? "perusahaan Bapak/Ibu" : targetCompany.trim();

    final templates = [
      {
        "channel": "Cold / Warm WA",
        "icon": Icons.chat_rounded,
        "color": DuoPalette.featherGreen,
        "badge": "FORD Permisi",
        "content":
            "Halo Pak/Bu $name ($role - $comp), salam kenal! 👋\n\n"
            "Saya lihat kiprah $comp di bidang $targetIndustry ($hashtagHint) sangat aktif belakangan ini. "
            "Izin menyapa singkat saja Pak/Bu—kalau ada waktu luang 2-3 menit hari ini atau besok, "
            "bolehkah saya telepon sebentar untuk berkenalan & bertukar insight? Terima kasih banyak 🙏"
      },
      {
        "channel": "Cold Email",
        "icon": Icons.mark_email_unread_rounded,
        "color": DuoPalette.foxOrange,
        "badge": "SPIN + BANT",
        "content":
            "Subjek: Ide singkat efisiensi operasional $targetIndustry di $comp\n\n"
            "Halo Pak/Bu $name,\n\n"
            "Saya mengikuti perkembangan $comp dan mengapresiasi ekspansi tim Anda belakangan ini.\n\n"
            "Saat berdiskusi dengan beberapa $role di sektor $targetIndustry, tantangan yang paling sering muncul adalah "
            "proses manual yang memakan waktu serta berisiko menimbulkan selisih data saat volume pekerjaan meningkat.\n\n"
            "Kami membantu tim serupa memangkas bottleneck tersebut secara terukur. Jika hal ini masuk prioritas evaluasi $comp "
            "dalam 1-2 bulan ke depan, apakah Bapak/Ibu berkenan diskusi singkat 10 menit via Google Meet Kamis ini pukul 10.00 atau 14.00 WIB?\n\n"
            "Salam hangat,\n[Nama Anda]"
      },
      {
        "channel": "DM (LI / IG / TikTok)",
        "icon": Icons.send_rounded,
        "color": const Color(0xFFE1306C),
        "badge": "Humanized DM",
        "content":
            "Halo Kak / Pak/Bu $name! Salam kenal dari sesama praktisi di ekosistem $targetIndustry 🙌\n\n"
            "Keren banget perkembangan $comp ($hashtagHint) belakangan ini. Senang bisa terhubung di sini, sukses terus untuk proyek & timnya ya!"
      },
      {
        "channel": "Connect LinkedIn",
        "icon": Icons.person_add_alt_1_rounded,
        "color": DuoPalette.macawBlue,
        "badge": "< 300 Karakter",
        "content":
            "Halo Pak/Bu $name, salam kenal! Saya sangat mengapresiasi kiprah Anda sebagai $role di $comp ($hashtagHint). Senang bisa terhubung dan bertukar insight seputar $targetIndustry."
      },
    ];

    int selectedTab = 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final active = templates[selectedTab];
          final activeColor = active['color'] as Color;
          final textContent = active['content'] as String;

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.78,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            decoration: const BoxDecoration(
              color: DuoPalette.snowWhite,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(color: DuoPalette.swanGray, borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "TEMPLATE SIAP COPAS",
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: DuoPalette.macawBlue),
                          ),
                          Text(
                            "$name • $comp",
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: activeColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        active['badge'] as String,
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5, color: activeColor),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Selector 4 Kanal (WA, Email, DM, LinkedIn Connect)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(templates.length, (i) {
                      final t = templates[i];
                      final isSelected = selectedTab == i;
                      final col = t['color'] as Color;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          avatar: Icon(t['icon'] as IconData, size: 17, color: isSelected ? Colors.white : col),
                          label: Text(t['channel'] as String),
                          selected: isSelected,
                          selectedColor: col,
                          backgroundColor: DuoPalette.polarBg,
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: isSelected ? Colors.white : DuoPalette.eelDark,
                          ),
                          onSelected: (_) => setModalState(() => selectedTab = i),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 14),

                // Kotak Teks Siap Copas
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: DuoPalette.polarBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: activeColor.withOpacity(0.5), width: 2),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        textContent,
                        style: const TextStyle(fontSize: 13.5, height: 1.5, color: DuoPalette.eelDark),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Tombol Salin Sekali Klik
                Duo3DButton(
                  label: "Salin Template ${active['channel']} (+10 XP)",
                  icon: Icons.copy_all_rounded,
                  color: activeColor,
                  shadowColor: DuoPalette.eelDark.withOpacity(0.35),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: textContent));
                    Navigator.pop(ctx);
                    onActionCompleted?.call();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: activeColor,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        content: Text(
                          "Template ${active['channel']} disalin ke clipboard! (+10 XP)",
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// 2. MODAL CALL SCRIPT INTERAKTIF SAAT TOMBOL TELEPON DITEKAN
  static void showLiveCallScript({
    required BuildContext context,
    required String targetName,
    required String targetRole,
    required String targetCompany,
    required String phoneNumber,
    String fordHint = "kesibukan & kabar keluarga",
    VoidCallback? onCallFinished,
  }) {
    final name = targetName.trim().isEmpty ? "Rekan" : targetName.trim();
    final comp = targetCompany.trim().isEmpty ? "perusahaan Bapak/Ibu" : targetCompany.trim();

    final List> callSteps = [
      {
        "phase": "FASE 1 • FORD BASA-BASI HANGAT (0 - 60 Detik)",
        "color": DuoPalette.featherGreen,
        "checked": false,
        "lines": [
          "\"Halo Pak/Bu $name, terima kasih sudah angkat teleponnya! Gimana kabar keluarga di rumah, sehat semua ya?\"",
          "\"Sekarang di $comp lagi pegang proyek atau target apa yang paling seru?\"",
          "\"Di tengah kesibukan, masih sempat $fordHint nggak nih?\""
        ]
      },
      {
        "phase": "FASE 2 • SPIN SELLING DISCOVERY (1 - 3 Menit)",
        "color": DuoPalette.macawBlue,
        "checked": false,
        "lines": [
          "[Situation]: \"Boleh cerita dikit, alur operasional di $comp saat ini pakai sistem/vendor seperti apa?\"",
          "[Problem]: \"Dari proses yang jalan sekarang, bagian mana yang paling sering bikin tim keteteran?\"",
          "[Implication & Payoff]: \"Kalau itu bisa dipangkas otomatis, seberapa ngebantu buat target tim $comp kuartal ini?\""
        ]
      },
      {
        "phase": "FASE 3 • BANT QUALIFICATION & CLOSING (30 Detik)",
        "color": DuoPalette.foxOrange,
        "checked": false,
        "lines": [
          "[Need & Timeline]: \"Kalau kita buatkan simulasi/contoh singkat, target evaluasi di $comp bulan ini atau kuartal depan?\"",
          "[Authority]: \"Biasanya selain Bapak/Ibu, siapa lagi di tim yang ikut review supaya saya kirimkan ke semuanya?\""
        ]
      },
    ];

    int secondsElapsed = 0;
    Timer? callTimer;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          callTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
            if (ctx.mounted) {
              setModalState(() => secondsElapsed++);
            }
          });

          final mins = (secondsElapsed ~/ 60).toString().padLeft(2, '0');
          final secs = (secondsElapsed % 60).toString().padLeft(2, '0');

          return PopScope(
            onPopInvokedWithResult: (_, __) => callTimer?.cancel(),
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.88,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              decoration: const BoxDecoration(
                color: DuoPalette.snowWhite,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(color: DuoPalette.swanGray, borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Header Panggilan Berlangsung + Live Timer
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: DuoPalette.eelDark,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(
                            color: DuoPalette.featherGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Telepon: $name",
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
                              ),
                              Text(
                                "$targetRole • $comp ($phoneNumber)",
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            "$mins:$secs",
                            style: const TextStyle(
                              color: DuoPalette.beeYellow,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Panduan Call Script 3 Fase (Bisa dicentang saat ngobrol)
                  Expanded(
                    child: ListView.builder(
                      itemCount: callSteps.length,
                      itemBuilder: (_, idx) {
                        final step = callSteps[idx];
                        final col = step['color'] as Color;
                        final checked = step['checked'] as bool;
                        final lines = step['lines'] as List<String>;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: DuoCard(
                            borderColor: checked ? DuoPalette.featherGreen : col,
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        step['phase'] as String,
                                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: col),
                                      ),
                                    ),
                                    Checkbox(
                                      value: checked,
                                      activeColor: DuoPalette.featherGreen,
                                      onChanged: (v) => setModalState(() => step['checked'] = v ?? false),
                                    ),
                                  ],
                                ),
                                ...lines.map(
                                  (line) => Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Text(
                                      "• $line",
                                      style: const TextStyle(fontSize: 13, height: 1.4, color: DuoPalette.eelDark),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Bar Tombol Salin Nomor & Selesai Telepon (+35 XP)
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Duo3DButton(
                          label: "Salin No HP",
                          icon: Icons.copy_rounded,
                          color: DuoPalette.macawBlue,
                          shadowColor: DuoPalette.macawBlueShadow,
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: phoneNumber));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: DuoPalette.macawBlue,
                                behavior: SnackBarBehavior.floating,
                                content: Text("Nomor $phoneNumber disalin untuk dial!", style: const TextStyle(fontWeight: FontWeight.w800)),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: Duo3DButton(
                          label: "Selesai Telpon (+35 XP)",
                          icon: Icons.call_end_rounded,
                          color: DuoPalette.featherGreen,
                          shadowColor: DuoPalette.maskGreen,
                          onPressed: () {
                            callTimer?.cancel();
                            Navigator.pop(ctx);
                            onCallFinished?.call();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: DuoPalette.featherGreen,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                content: Text(
                                  "Panggilan dengan $name ($mins:$secs) selesai! +35 XP ditambahkan.",
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
