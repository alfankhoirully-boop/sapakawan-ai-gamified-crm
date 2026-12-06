import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../core/theme/duo_theme.dart';
import '../navigation/main_navigation_shell.dart';

class OnboardingSwipeScreen extends StatefulWidget {
  final String apiBaseUrl;
  final String userId;

  const OnboardingSwipeScreen({
    super.key,
    this.apiBaseUrl = 'http://localhost:8000',
    this.userId = 'user_connected',
  });

  @override
  State<OnboardingSwipeScreen> createState() => _OnboardingSwipeScreenState();
}

class _OnboardingSwipeScreenState extends State<OnboardingSwipeScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isSubmitting = false;

  // Input ringkas 4 tahap
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _cityCtrl = TextEditingController(text: "Bandung");
  final TextEditingController _roleCtrl = TextEditingController();
  final TextEditingController _companyCtrl = TextEditingController();

  String _wellnessGoal = "ANTI_LONELINESS";
  final Set _selectedInterestTags = {"#WellnessMindset", "#KopdarSantai", "#BusinessOwner"};
  bool _consentPrivacy = true;
  bool _consentCommunity = true;

  // Kartu Nasihat (Wellness + Komunikasi + Networking) yang muncul & berubah di setiap Swipe!
  final List _swipeWisdomCards = [
    {
      "badge": "WELLNESS & KONEKSI • 1/4",
      "emoji": "🌿",
      "advice_title": "Nasihat Wellness: Obat Kesepian Bukan Layar, Tapi Suara",
      "advice_body":
          "Riset kesehatan mental menunjukkan 15 menit menggulir media sosial secara pasif meningkatkan rasa terisolasi, sedangkan 2 menit menyapa teman lama menurunkan hormon stres (kortisol) secara nyata.",
      "accent": DuoPalette.featherGreen,
    },
    {
      "badge": "SKILL KOMUNIKASI • 2/4",
      "emoji": "💬",
      "advice_title": "Nasihat Komunikasi: Gunakan Prinsip FORD (Bukan Langsung Jualan)",
      "advice_body":
          "Mulai obrolan dengan menanyakan kabar Family (keluarga), Occupation (kesibukan), Recreation (hobi), atau Dreams (impian). Manusia senang didengarkan dengan tulus sebelum diajak bekerja sama.",
      "accent": DuoPalette.macawBlue,
    },
    {
      "badge": "NETWORKING MANUSIAWI • 3/4",
      "emoji": "🤝",
      "advice_title": "Nasihat Networking: Beri Nilai (Giving Value) Sebelum Meminta",
      "advice_body":
          "Jaringan terkuat dibangun saat kamu berbagi informasi bermanfaat, apresiasi tulus, atau solusi kecil tanpa pamrih. Koneksi yang hangat akan membuka pintu rezeki pada waktunya.",
      "accent": DuoPalette.foxOrange,
    },
    {
      "badge": "DIGITAL BOUNDARIES • 4/4",
      "emoji": "🛡️",
      "advice_title": "Nasihat Digital Wellness: Sapa Dengan Izin (Permission-Based)",
      "advice_body":
          "Selalu kirim pesan permisi singkat sebelum menelepon ('Boleh telpon 2 menit pas lagi santai?'). Menghargai waktu orang lain membuatmu langsung dihormati sebagai pribadi berkelas.",
      "accent": DuoPalette.beetlePurple,
    },
  ];

  void _nextPage() {
    if (_currentPage < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishOnboarding();
    }
  }

  Future<void> _finishOnboarding() async {
    setState(() => _isSubmitting = true);
    try {
      await http.post(
        Uri.parse('${widget.apiBaseUrl}/onboarding/profile'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "user_id": widget.userId,
          "full_name": _nameCtrl.text.trim().isEmpty ? "Sahabat Connected" : _nameCtrl.text.trim(),
          "email": "member@connected.wellness",
          "city": _cityCtrl.text.trim(),
          "job_title": _roleCtrl.text.trim().isEmpty ? "Profesional" : _roleCtrl.text.trim(),
          "company_name": _companyCtrl.text.trim().isEmpty ? "Komunitas Connected" : _companyCtrl.text.trim(),
          "industry": "Wellness & Networking",
          "primary_goal": _wellnessGoal,
          "target_icp_roles": _selectedInterestTags.toList(),
          "target_icp_industries": ["Wellness", "Bisnis", "Kreatif"],
          "target_icp_cities": [_cityCtrl.text.trim()],
          "consent_phonebook_sync": _consentPrivacy && _consentCommunity,
        }),
      );
    } catch (_) {}

    if (mounted) {
      setState(() => _isSubmitting = false);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => MainNavigationShell(
            apiBaseUrl: widget.apiBaseUrl,
            userId: widget.userId,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentWisdom = _swipeWisdomCards[_currentPage];
    final accent = currentWisdom['accent'] as Color;

    return Scaffold(
      backgroundColor: DuoPalette.polarBg,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar: Brand "Connected" + Duolingo Progress Bar + Lewati
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: DuoPalette.featherGreen.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.spa_rounded, color: DuoPalette.featherGreen, size: 18),
                        SizedBox(width: 5),
                        Text(
                          "Connected",
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: DuoPalette.maskGreen),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: LinearProgressIndicator(
                        value: (_currentPage + 1) / 4,
                        minHeight: 12,
                        backgroundColor: DuoPalette.swanGray,
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    onPressed: _finishOnboarding,
                    child: const Text("Lewati", style: TextStyle(fontWeight: FontWeight.w800, color: DuoPalette.hareGray)),
                  ),
                ],
              ),
            ),

            // KARTU NASIHAT UTAMA DI SETIAP SWIPE (Komunikasi, Networking & Wellness)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: accent, width: 2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(currentWisdom['emoji'], style: const TextStyle(fontSize: 22)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            currentWisdom['badge'],
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5, color: accent, letterSpacing: 0.6),
                          ),
                        ),
                        const Text(
                          "Geser kartu →",
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: DuoPalette.hareGray),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      currentWisdom['advice_title'],
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: DuoPalette.eelDark),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      currentWisdom['advice_body'],
                      style: const TextStyle(fontSize: 12.5, height: 1.4, color: Color(0xFF444444)),
                    ),
                  ],
                ),
              ),
            ),

            // SIMPLE SWIPE AREA (Geser Kiri/Kanan)
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (idx) => setState(() => _currentPage = idx),
                children: [
                  _buildSlide1WellnessIdentity(),
                  _buildSlide2CommunicationFocus(),
                  _buildSlide3NetworkingCircles(),
                  _buildSlide4SafeContactSync(),
                ],
              ),
            ),

            // Bottom Action Button (Duolingo 3D Tactile Button)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Duo3DButton(
                label: _currentPage < 3 ? "Lanjut Swipe (+25 XP)" : "Mulai Hidup Lebih Connected!",
                icon: _currentPage < 3 ? Icons.swipe_rounded : Icons.spa_rounded,
                color: accent,
                shadowColor: DuoPalette.eelDark.withOpacity(0.35),
                isLoading: _isSubmitting,
                onPressed: _nextPage,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlide1WellnessIdentity() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      children: [
        DuoCard(
          borderColor: DuoPalette.featherGreen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Kenalan Dulu Yuk 🌱",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
              ),
              const SizedBox(height: 4),
              const Text(
                "Connected membantumu menjaga kesehatan mental & kehangatan sosial lewat kebiasaan menyapa 2 menit sehari.",
                style: TextStyle(fontSize: 13, color: Color(0xFF666666)),
              ),
              const SizedBox(height: 16),
              _simpleField(_nameCtrl, "Nama Panggilanmu", "Contoh: Alfan"),
              const SizedBox(height: 12),
              _simpleField(_cityCtrl, "Kota Domisili", "Contoh: Bandung"),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSlide2CommunicationFocus() {
    final goals = [
      {"code": "ANTI_LONELINESS", "title": "🌿 Anti-Doomscroll & Anti-Kesepian", "sub": "Ganti waktu scroll medsos dengan menyapa teman lama"},
      {"code": "WARM_NETWORKING", "title": "🤝 Silaturahmi & Peluang Kolaborasi", "sub": "Bangun komunikasi hangat dengan rekan kerja & klien"},
      {"code": "MINDFUL_HABIT", "title": "🧘 Mindful Communication & Jurnal", "sub": "Latih empati, mendengar aktif, dan refleksi syukur"},
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      children: [
        DuoCard(
          borderColor: DuoPalette.macawBlue,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Apa Fokus Wellness-mu?",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
              ),
              const SizedBox(height: 12),
              ...goals.map((g) {
                final active = _wellnessGoal == g['code'];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GestureDetector(
                    onTap: () => setState(() => _wellnessGoal = g['code']!),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: active ? DuoPalette.macawBlue.withOpacity(0.12) : DuoPalette.polarBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: active ? DuoPalette.macawBlue : DuoPalette.swanGray, width: 2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g['title']!, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                          const SizedBox(height: 3),
                          Text(g['sub']!, style: const TextStyle(fontSize: 12, color: Color(0xFF666666))),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 6),
              _simpleField(_roleCtrl, "Aktivitas / Profesi Saat Ini (Opsional)", "Contoh: Account Manager / Entrepreneur"),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSlide3NetworkingCircles() {
    final circles = [
      "#WellnessMindset",
      "#KopdarSantai",
      "#BusinessOwner",
      "#TechAndStartup",
      "#PurchasingManager",
      "#KomunitasLari",
      "#KopiManualBrew",
      "#KreatorEdukasi",
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      children: [
        DuoCard(
          borderColor: DuoPalette.foxOrange,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Lingkaran & Topik Minatmu",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
              ),
              const SizedBox(height: 4),
              const Text(
                "Pilih #Tag lingkaran agar Connected merekomendasikan teman ngobrol & kolaborasi yang sefrekuensi.",
                style: TextStyle(fontSize: 13, color: Color(0xFF666666)),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: circles.map((tag) {
                  final active = _selectedInterestTags.contains(tag);
                  return FilterChip(
                    label: Text(tag),
                    selected: active,
                    selectedColor: DuoPalette.foxOrange.withOpacity(0.2),
                    checkmarkColor: DuoPalette.foxOrangeShadow,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: active ? DuoPalette.foxOrangeShadow : DuoPalette.eelDark,
                    ),
                    onSelected: (v) {
                      setState(() {
                        v ? _selectedInterestTags.add(tag) : _selectedInterestTags.remove(tag);
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              _simpleField(_companyCtrl, "Komunitas / Perusahaan (Opsional)", "Contoh: CV Berkat Indah Karya"),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSlide4SafeContactSync() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      children: [
        DuoCard(
          borderColor: DuoPalette.beetlePurple,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Jaga Koneksi Tetap Hangat 🔒",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
              ),
              const SizedBox(height: 6),
              const Text(
                "Atas persetujuanmu, Connected membantu mengingatkan 1-3 teman lama di bukumu untuk disapa tiap hari. Nomor terenkripsi SHA-256 & aman sesuai UU PDP.",
                style: TextStyle(fontSize: 13, height: 1.4, color: Color(0xFF555555)),
              ),
              const SizedBox(height: 14),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: DuoPalette.featherGreen,
                value: _consentPrivacy,
                onChanged: (v) => setState(() => _consentPrivacy = v ?? false),
                title: const Text(
                  "Saya setuju pengingat sapa teman dengan enkripsi privasi (Opt-in).",
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: DuoPalette.featherGreen,
                value: _consentCommunity,
                onChanged: (v) => setState(() => _consentCommunity = v ?? false),
                title: const Text(
                  "Dapatkan +10 Kredit Pencarian & +50 XP perdana saat mulai.",
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _simpleField(TextEditingController ctrl, String label, String hint) {
    return TextField(
      controller: ctrl,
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
}
