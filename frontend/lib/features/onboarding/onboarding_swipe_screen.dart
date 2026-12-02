import 'dart:convert';
import 'package:flutter/foundation.dart';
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
    this.userId = 'sales_alfan',
  });

  @override
  State<OnboardingSwipeScreen> createState() => _OnboardingSwipeScreenState();
}

class _OnboardingSwipeScreenState extends State<OnboardingSwipeScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  final int _totalPages = 4;
  bool _isSubmitting = false;

  // Slide 1: Identitas & Domisili (Data Enrichment)
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _cityCtrl = TextEditingController(text: "Bandung");

  // Slide 2: Profesi & Tujuan Utama
  final TextEditingController _jobCtrl = TextEditingController();
  final TextEditingController _companyCtrl = TextEditingController();
  String _selectedIndustry = "Teknologi / IT";
  String _selectedGoal = "B2B_SALES";

  final List<String> _industries = [
    "Teknologi / IT",
    "Manufaktur & Pabrik",
    "F&B / Kuliner",
    "Konstruksi & Properti",
    "Logistik & Distribusi",
    "Retail & E-Commerce",
    "Jasa & Konsultan",
  ];

  // Slide 3: Penentuan ICP (Ideal Customer Profile / Target Koneksi)
  final Set<String> _selectedTargetRoles = {"Purchasing / Procurement", "Owner / CEO"};
  final Set<String> _selectedTargetIndustries = {"Manufaktur & Pabrik"};
  final Set<String> _selectedTargetCities = {"Bandung", "Jabodetabek"};

  final List<String> _roleOptions = [
    "Owner / CEO",
    "Purchasing / Procurement",
    "IT Manager / CTO",
    "HRD / People",
    "Marketing / Brand",
    "Operasional / Produksi",
    "Finance / Accounting",
  ];

  final List<String> _cityOptions = [
    "Bandung",
    "Jabodetabek",
    "Karawang & Cikarang",
    "Surabaya",
    "Semarang",
    "Seluruh Indonesia",
  ];

  // Slide 4: Consent Upload Kontak
  bool _consentPrivacy = false;
  bool _consentCommunity = false;

  final List _sampleContacts = [
    {"display_name": "Pak Budi Purchasing PT Maju Jaya", "phone_number": "081234567890"},
    {"display_name": "Rina Alumni ITB Arsitek", "phone_number": "081398765432"},
    {"display_name": "Ko Hendra Owner Pabrik Plastik", "phone_number": "081122334455"},
    {"display_name": "Mba Sari HRD Bandung", "phone_number": "085711223344"},
    {"display_name": "Mas Dimas IT Manager", "phone_number": "081987654321"},
  ];

  void _nextPage() {
    if (_currentPage < _totalPages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _prevPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  bool _canProceedCurrentSlide() {
    switch (_currentPage) {
      case 0:
        return _nameCtrl.text.trim().isNotEmpty &&
            _emailCtrl.text.contains('@') &&
            _cityCtrl.text.trim().isNotEmpty;
      case 1:
        return _jobCtrl.text.trim().isNotEmpty;
      case 2:
        return _selectedTargetRoles.isNotEmpty && _selectedTargetIndustries.isNotEmpty;
      case 3:
        return _consentPrivacy && _consentCommunity;
      default:
        return true;
    }
  }

  Future<void> _finishOnboarding({required bool uploadContacts}) async {
    setState(() => _isSubmitting = true);
    try {
      // 1. Simpan Profil & ICP User
      await http.post(
        Uri.parse('${widget.apiBaseUrl}/onboarding/save-profile-icp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "user_id": widget.userId,
          "full_name": _nameCtrl.text.trim(),
          "email": _emailCtrl.text.trim(),
          "city": _cityCtrl.text.trim(),
          "job_title": _jobCtrl.text.trim(),
          "company_name": _companyCtrl.text.trim(),
          "industry": _selectedIndustry,
          "user_goal": _selectedGoal,
          "target_icp_roles": _selectedTargetRoles.toList(),
          "target_icp_industries": _selectedTargetIndustries.toList(),
          "target_icp_cities": _selectedTargetCities.toList(),
        }),
      );

      // 2. Jika Slide 4 disetujui, kirim seluruh kontak HP
      if (uploadContacts) {
        await http.post(
          Uri.parse('${widget.apiBaseUrl}/contacts/bulk-upload-with-consent'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            "user_id": widget.userId,
            "consent_agreed": true,
            "consent_version": "PDP-ID-v1.0",
            "contacts": _sampleContacts,
          }),
        );
      }
    } catch (_) {
      // Tetap lanjut ke Hub utama meskipun backend offline saat preview UI
    } finally {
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
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_currentPage + 1) / _totalPages;

    return Scaffold(
      backgroundColor: DuoPalette.snowWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar: Tombol Back + Progress Bar Tebal khas Duolingo
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 20, 8),
              child: Row(
                children: [
                  if (_currentPage > 0)
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: DuoPalette.hareGray, size: 28),
                      onPressed: _prevPage,
                    )
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: TweenAnimationBuilder<double>(
                        duration: const Duration(milliseconds: 250),
                        tween: Tween<double>(begin: 0, end: progress),
                        builder: (context, value, _) => LinearProgressIndicator(
                          value: value,
                          minHeight: 16,
                          backgroundColor: DuoPalette.swanGray,
                          valueColor: const AlwaysStoppedAnimation<Color>(DuoPalette.featherGreen),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    "${_currentPage + 1}/$_totalPages",
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: DuoPalette.featherGreen,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),

            // Area Swipe Kiri / Kanan (PageView)
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (idx) => setState(() => _currentPage = idx),
                children: [
                  _buildSlide1Identity(),
                  _buildSlide2WorkAndGoal(),
                  _buildSlide3IcpSelector(),
                  _buildSlide4ConsentUpload(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SLIDE 1: DATA DIRI & DOMISILI (ENRICHMENT)
  // ===========================================================================
  Widget _buildSlide1Identity() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _mascotHeader(
            emoji: "👋",
            title: "Kenalan dulu yuk!",
            subtitle: "Biar AI bisa menyesuaikan sapaan hangat & merekomendasikan koneksi di sekitarmu.",
          ),
          const SizedBox(height: 24),
          _duoTextField(
            controller: _nameCtrl,
            label: "Nama Panggilan / Lengkap",
            hint: "Contoh: Alfan Khoirully",
            icon: Icons.person_rounded,
          ),
          const SizedBox(height: 16),
          _duoTextField(
            controller: _emailCtrl,
            label: "Email Aktif (Untuk Sinkronisasi Kalender)",
            hint: "nama@perusahaan.com",
            icon: Icons.email_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 16),
          _duoTextField(
            controller: _cityCtrl,
            label: "Kota Domisili / Area Kerja",
            hint: "Contoh: Bandung",
            icon: Icons.location_on_rounded,
          ),
          const SizedBox(height: 28),
          Duo3DButton(
            label: "Lanjut (Geser Kiri) →",
            onPressed: _canProceedCurrentSlide() ? _nextPage : null,
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SLIDE 2: PEKERJAAN, INDUSTRI & TUJUAN PENGGUNAAN
  // ===========================================================================
  Widget _buildSlide2WorkAndGoal() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _mascotHeader(
            emoji: "💼",
            title: "Apa kesibukanmu sekarang?",
            subtitle: "Info ini membantu profilmu terlihat kredibel saat menyapa kontak lama.",
          ),
          const SizedBox(height: 20),
          _duoTextField(
            controller: _jobCtrl,
            label: "Posisi / Profesi",
            hint: "Contoh: Account Manager / Business Owner",
            icon: Icons.work_rounded,
          ),
          const SizedBox(height: 14),
          _duoTextField(
            controller: _companyCtrl,
            label: "Nama Perusahaan / Usaha (Opsional)",
            hint: "Contoh: CV Berkat Indah Karya",
            icon: Icons.business_rounded,
          ),
          const SizedBox(height: 16),
          const Text(
            "Bidang Industri Kamu",
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: DuoPalette.eelDark),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _selectedIndustry,
            decoration: InputDecoration(
              filled: true,
              fillColor: DuoPalette.polarBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: DuoPalette.swanGray, width: 2),
              ),
            ),
            items: _industries.map((ind) => DropdownMenuItem(value: ind, child: Text(ind))).toList(),
            onChanged: (val) => setState(() => _selectedIndustry = val!),
          ),
          const SizedBox(height: 18),
          const Text(
            "Fokus Utamamu di Aplikasi Ini?",
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: DuoPalette.eelDark),
          ),
          const SizedBox(height: 10),
          _goalOptionTile("B2B_SALES", "Cari Klien B2B & Closing Deal", Icons.rocket_launch_rounded),
          const SizedBox(height: 8),
          _goalOptionTile("NETWORKING", "Sapa Teman Lama & Anti-Kesepian", Icons.favorite_rounded),
          const SizedBox(height: 8),
          _goalOptionTile("FOUNDER", "Bangun Jejaring Partner & Supplier", Icons.handshake_rounded),
          const SizedBox(height: 24),
          Duo3DButton(
            label: "Atur Target Koneksi (ICP) →",
            onPressed: _canProceedCurrentSlide() ? _nextPage : null,
          ),
        ],
      ),
    );
  }

  Widget _goalOptionTile(String code, String title, IconData icon) {
    final selected = _selectedGoal == code;
    return GestureDetector(
      onTap: () => setState(() => _selectedGoal = code),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? DuoPalette.featherGreen.withOpacity(0.12) : DuoPalette.snowWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? DuoPalette.featherGreen : DuoPalette.swanGray,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: selected ? DuoPalette.featherGreen : DuoPalette.hareGray),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected ? DuoPalette.maskGreen : DuoPalette.eelDark,
                ),
              ),
            ),
            if (selected) const Icon(Icons.check_circle_rounded, color: DuoPalette.featherGreen),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SLIDE 3: PENENTUAN ICP (IDEAL CUSTOMER PROFILE)
  // ===========================================================================
  Widget _buildSlide3IcpSelector() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _mascotHeader(
            emoji: "🎯",
            title: "Siapa Target Koneksi (ICP) Idealmu?",
            subtitle: "AI akan memprioritaskan kontak di HP & direktori komunitas yang cocok dengan kriteria ini.",
          ),
          const SizedBox(height: 20),
          const Text(
            "1. Jabatan / PIC yang Dicari (Pilih minimal 1)",
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: DuoPalette.eelDark),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _roleOptions.map((role) {
              final active = _selectedTargetRoles.contains(role);
              return FilterChip(
                label: Text(role),
                selected: active,
                selectedColor: DuoPalette.featherGreen.withOpacity(0.2),
                checkmarkColor: DuoPalette.maskGreen,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: active ? DuoPalette.maskGreen : DuoPalette.eelDark,
                ),
                onSelected: (val) {
                  setState(() {
                    val ? _selectedTargetRoles.add(role) : _selectedTargetRoles.remove(role);
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          const Text(
            "2. Industri Target",
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: DuoPalette.eelDark),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _industries.map((ind) {
              final active = _selectedTargetIndustries.contains(ind);
              return FilterChip(
                label: Text(ind),
                selected: active,
                selectedColor: DuoPalette.macawBlue.withOpacity(0.2),
                checkmarkColor: DuoPalette.macawBlueShadow,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: active ? DuoPalette.macawBlueShadow : DuoPalette.eelDark,
                ),
                onSelected: (val) {
                  setState(() {
                    val ? _selectedTargetIndustries.add(ind) : _selectedTargetIndustries.remove(ind);
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          const Text(
            "3. Wilayah Target",
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: DuoPalette.eelDark),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _cityOptions.map((city) {
              final active = _selectedTargetCities.contains(city);
              return FilterChip(
                label: Text(city),
                selected: active,
                selectedColor: DuoPalette.foxOrange.withOpacity(0.2),
                checkmarkColor: DuoPalette.foxOrangeShadow,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: active ? DuoPalette.foxOrangeShadow : DuoPalette.eelDark,
                ),
                onSelected: (val) {
                  setState(() {
                    val ? _selectedTargetCities.add(city) : _selectedTargetCities.remove(city);
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 26),
          Duo3DButton(
            label: "Langkah Terakhir: Sinkron Kontak →",
            onPressed: _canProceedCurrentSlide() ? _nextPage : null,
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SLIDE 4: UPLOAD ALL CONTACTS (WITH EXPLICIT CONSENT)
  // ===========================================================================
  Widget _buildSlide4ConsentUpload() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _mascotHeader(
            emoji: "🚀",
            title: "Temukan Harta Karun di Kontakmu!",
            subtitle: "Unggah kontak yang sudah ada di HP untuk menemukan prospek sesuai ICP-mu & mulai sapa teman lama.",
          ),
          const SizedBox(height: 18),
          DuoCard(
            borderColor: DuoPalette.macawBlue,
            backgroundColor: DuoPalette.macawBlue.withOpacity(0.06),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.verified_user_rounded, color: DuoPalette.macawBlue, size: 26),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "Jaminan Privasi & Keamanan (UU PDP)",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: DuoPalette.eelDark),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  "• Nomor telepon di-hash (SHA-256) sebelum masuk direktori komunitas.\n"
                  "• Kami tidak pernah mengirim spam otomatis tanpa izinmu.\n"
                  "• Kamu langsung dapat +15 XP & +1 Kredit Pencarian per kontak valid.",
                  style: TextStyle(fontSize: 13, height: 1.5, color: Color(0xFF555555)),
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  value: _consentPrivacy,
                  activeColor: DuoPalette.featherGreen,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    "Saya setuju mengunggah seluruh kontak HP saya untuk dicocokkan dengan target ICP & misi sapaan harian.",
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  onChanged: (v) => setState(() => _consentPrivacy = v ?? false),
                ),
                CheckboxListTile(
                  value: _consentCommunity,
                  activeColor: DuoPalette.featherGreen,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    "Saya setuju berbagi tag profesi anonim untuk membuka akses direktori komunitas.",
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  onChanged: (v) => setState(() => _consentCommunity = v ?? false),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Duo3DButton(
            label: kIsWeb ? "Upload Kontak & Mulai (+125 XP)" : "Upload Semua Kontak HP (+125 XP)",
            icon: Icons.cloud_upload_rounded,
            isLoading: _isSubmitting,
            onPressed: _canProceedCurrentSlide() ? () => _finishOnboarding(uploadContacts: true) : null,
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: _isSubmitting ? null : () => _finishOnboarding(uploadContacts: false),
              child: const Text(
                "Lewati upload kontak dulu, masuk ke beranda",
                style: TextStyle(color: DuoPalette.hareGray, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // HELPER WIDGETS
  // ===========================================================================
  Widget _mascotHeader({required String emoji, required String title, required String subtitle}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: DuoPalette.polarBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: DuoPalette.swanGray, width: 2),
          ),
          child: Text(emoji, style: const TextStyle(fontSize: 32)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 13, color: Color(0xFF666666), height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _duoTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: DuoPalette.eelDark),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: DuoPalette.macawBlue),
            filled: true,
            fillColor: DuoPalette.polarBg,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: DuoPalette.swanGray, width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: DuoPalette.macawBlue, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}



