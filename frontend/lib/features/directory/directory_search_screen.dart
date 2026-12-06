import '../../core/widgets/outreach_and_call_modals.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../core/theme/duo_theme.dart';

class DirectorySearchScreen extends StatefulWidget {
  final String apiBaseUrl;
  final String userId;

  const DirectorySearchScreen({
    super.key,
    this.apiBaseUrl = 'http://localhost:8000',
    this.userId = 'sales_alfan',
  });

  @override
  State<DirectorySearchScreen> createState() => _DirectorySearchScreenState();
}

class _DirectorySearchScreenState extends State<DirectorySearchScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _lookupCredits = 10;
  String _selectedHashtag = "";
  bool _isLoading = false;

  final List _trendingHashtags = [
    "#PurchasingManager",
    "#OwnerBisnis",
    "#Procurement",
    "#ITManager",
    "#PackagingBandung",
    "#FounderFnB",
    "#KarawangIndustri",
  ];

  // Fallback lokal agar tetap bisa dicoba meskipun backend offline
  List _contacts = [
    {
      "id": "cnt_01",
      "full_name": "Budi Santoso",
      "job_title": "Purchasing Manager",
      "company": "PT Sinar Kemasan Nusantara",
      "city": "Bandung Barat",
      "industry": "Manufaktur & Packaging",
      "phone": "0812-****-7890",
      "raw_phone": "081221457890",
      "email": "b***@sinarkemasan.co.id",
      "raw_email": "budi.purchasing@sinarkemasan.co.id",
      "is_unlocked": false,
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
      "phone": "0813-****-2233",
      "raw_phone": "081398112233",
      "email": "r***@agropangan.id",
      "raw_email": "ratna.proc@agropangan.id",
      "is_unlocked": false,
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
      "phone": "0811-****-9988",
      "raw_phone": "081122009988",
      "email": "h***@mitralogistik.co.id",
      "raw_email": "hendra@mitralogistik.co.id",
      "is_unlocked": false,
      "trust_score": 96,
      "contributor_count": 31,
      "hashtags": ["#OwnerBisnis", "#LogistikBandung", "#GudangWMS", "#Networking"]
    },
  ];

  @override
  void initState() {
    super.initState();
    _performSearch();
  }

  Future<void> _performSearch() async {
    setState(() => _isLoading = true);
    try {
      final uri = Uri.parse('${widget.apiBaseUrl}/directory/search').replace(queryParameters: {
        'q': _searchCtrl.text.trim(),
        'hashtag': _selectedHashtag,
        'user_id': widget.userId,
      });
      final resp = await http.get(uri);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        setState(() {
          _lookupCredits = data['remaining_credits'] ?? _lookupCredits;
          _contacts = data['results'] ?? [];
        });
      }
    } catch (_) {
      // Gunakan filter lokal jika backend belum dijalankan
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _unlockContact(int index) async {
    final item = _contacts[index];
    if (item['is_unlocked'] == true) return;

    if (_lookupCredits <= 0) {
      _showTopupCreditSheet();
      return;
    }

    try {
      final resp = await http.post(
        Uri.parse('${widget.apiBaseUrl}/directory/unlock'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "user_id": widget.userId,
          "contact_id": item['id'],
        }),
      );
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        setState(() {
          _lookupCredits = data['remaining_credits'];
          item['is_unlocked'] = true;
          item['phone'] = data['phone'];
          item['email'] = data['email'];
        });
        _notifySnack("Kontak ${item['full_name']} terbuka! (-1 Kredit Apollo)", DuoPalette.featherGreen);
        return;
      }
    } catch (_) {}

    // Fallback lokal
    setState(() {
      _lookupCredits -= 1;
      item['is_unlocked'] = true;
      item['phone'] = item['raw_phone'] ?? "081221457890";
      item['email'] = item['raw_email'] ?? "pic@perusahaan.co.id";
    });
    _notifySnack("Kontak ${item['full_name']} terbuka! (-1 Kredit Apollo)", DuoPalette.featherGreen);
  }

  void _openAddHashtagDialog(int index) {
    final item = _contacts[index];
    final tagCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text("Tambah #Hashtag untuk ${item['full_name']}", style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Bantu komunitas mengenali profesi & reputasi kontak ini (+1 Kredit Gratis & +15 XP).",
              style: TextStyle(fontSize: 12.5, color: Color(0xFF666666)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: tagCtrl,
              decoration: InputDecoration(
                prefixText: "#",
                hintText: "Contoh: PurchasingBandung",
                filled: true,
                fillColor: DuoPalette.polarBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Batal")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: DuoPalette.featherGreen, foregroundColor: Colors.white),
            onPressed: () async {
              final raw = tagCtrl.text.trim().replaceAll('#', '');
              if (raw.isEmpty) return;
              Navigator.pop(ctx);

              final formatted = "#$raw";
              setState(() {
                final tags = List.from(item['hashtags'] ?? []);
                if (!tags.contains(formatted)) tags.add(formatted);
                item['hashtags'] = tags;
                item['contributor_count'] = (item['contributor_count'] ?? 1) + 1;
                _lookupCredits += 1;
              });
              _notifySnack("Tag $formatted ditambahkan! +1 Kredit Pencarian & +15 XP", DuoPalette.macawBlue);

              try {
                await http.post(
                  Uri.parse('${widget.apiBaseUrl}/directory/add-hashtag'),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode({
                    "user_id": widget.userId,
                    "contact_id": item['id'],
                    "new_hashtag": raw,
                  }),
                );
              } catch (_) {}
            },
            child: const Text("Simpan Tag (+1 Kredit)", style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  void _showTopupCreditSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: DuoPalette.snowWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Dapatkan Kredit Pencarian (Apollo Credits)",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
            ),
            const SizedBox(height: 8),
            const Text(
              "Gunakan kredit untuk membuka nomor WhatsApp & Email Decision Maker terverifikasi.",
              style: TextStyle(fontSize: 13, color: Color(0xFF666666)),
            ),
            const SizedBox(height: 16),
            Duo3DButton(
              label: "Klaim +5 Kredit Bonus Harian (Gratis)",
              icon: Icons.card_giftcard_rounded,
              color: DuoPalette.featherGreen,
              shadowColor: DuoPalette.maskGreen,
              onPressed: () {
                Navigator.pop(ctx);
                setState(() => _lookupCredits += 5);
                _notifySnack("+5 Kredit Pencarian berhasil diklaim!", DuoPalette.featherGreen);
              },
            ),
            const SizedBox(height: 10),
            Duo3DButton(
              label: "Upgrade PRO (Unlimited Lookup & Auto-Reply)",
              icon: Icons.workspace_premium_rounded,
              color: DuoPalette.foxOrange,
              shadowColor: DuoPalette.foxOrangeShadow,
              onPressed: () {
                Navigator.pop(ctx);
                setState(() => _lookupCredits += 100);
                _notifySnack("Mode Demo PRO Aktif: +100 Kredit ditambahkan!", DuoPalette.foxOrange);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _notifySnack(String msg, Color bg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: bg,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Filter lokal tambahan jika backend offline
    final filteredList = _contacts.where((c) {
      final q = _searchCtrl.text.trim().toLowerCase();
      final matchQ = q.isEmpty ||
          c['full_name'].toString().toLowerCase().contains(q) ||
          c['job_title'].toString().toLowerCase().contains(q) ||
          c['company'].toString().toLowerCase().contains(q) ||
          c['phone'].toString().contains(q) ||
          (c['raw_phone'] ?? '').toString().contains(q) ||
          (c['hashtags'] as List).any((t) => t.toString().toLowerCase().contains(q));
      final matchTag = _selectedHashtag.isEmpty ||
          (c['hashtags'] as List).any((t) => t.toString().toLowerCase() == _selectedHashtag.toLowerCase());
      return matchQ && matchTag;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text("Direktori & #Tag"),
        actions: [
          GestureDetector(
            onTap: _showTopupCreditSheet,
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: DuoPalette.macawBlue.withOpacity(0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: DuoPalette.macawBlue, width: 1.5),
              ),
              child: Row(
                children: [
                  const Icon(Icons.toll_rounded, color: DuoPalette.macawBlue, size: 19),
                  const SizedBox(width: 5),
                  Text(
                    "$_lookupCredits Kredit",
                    style: const TextStyle(fontWeight: FontWeight.w900, color: DuoPalette.macawBlueShadow, fontSize: 13),
                  ),
                ],
              ),
            ),
          )
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          // Search Bar ala Getcontact + Apollo
          DuoCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            borderColor: DuoPalette.macawBlue,
            child: Row(
              children: [
                const Icon(Icons.search_rounded, color: DuoPalette.macawBlue, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _performSearch(),
                    decoration: const InputDecoration(
                      hintText: "Cari nomor HP, jabatan, perusahaan, atau #hashtag...",
                      hintStyle: TextStyle(fontSize: 13.5, color: DuoPalette.hareGray),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                if (_searchCtrl.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                      _performSearch();
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Trending Hashtags (Getcontact Style)
          const Text(
            "TRENDING #HASHTAG KOMUNITAS",
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: DuoPalette.hareGray, letterSpacing: 0.6),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text("Semua"),
                    selected: _selectedHashtag.isEmpty,
                    selectedColor: DuoPalette.featherGreen.withOpacity(0.2),
                    onSelected: (_) {
                      setState(() => _selectedHashtag = "");
                      _performSearch();
                    },
                  ),
                ),
                ..._trendingHashtags.map((tag) {
                  final active = _selectedHashtag == tag;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(tag.toString()),
                      selected: active,
                      selectedColor: DuoPalette.macawBlue.withOpacity(0.2),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: active ? DuoPalette.macawBlueShadow : DuoPalette.eelDark,
                      ),
                      onSelected: (_) {
                        setState(() => _selectedHashtag = active ? "" : tag.toString());
                        _performSearch();
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (_isLoading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (filteredList.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text("Tidak ada kontak yang cocok dengan pencarianmu.", style: TextStyle(color: DuoPalette.hareGray)),
              ),
            )
          else
            ...List.generate(filteredList.length, (i) {
              final item = filteredList[i];
              final unlocked = item['is_unlocked'] == true;
              final tags = List.from(item['hashtags'] ?? []);

              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: DuoCard(
                  borderColor: unlocked ? DuoPalette.featherGreen : DuoPalette.swanGray,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Profil & Trust Score
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: unlocked ? DuoPalette.featherGreen : DuoPalette.macawBlue,
                            child: Text(
                              item['full_name'].toString().substring(0, 1),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item['full_name'],
                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: DuoPalette.eelDark),
                                ),
                                Text(
                                  "${item['job_title']} • ${item['company']}",
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF555555)),
                                ),
                                Text(
                                  "📍 ${item['city']} • Disimpan oleh ${item['contributor_count']} orang",
                                  style: const TextStyle(fontSize: 11.5, color: DuoPalette.hareGray),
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
                              "${item['trust_score']}% Valid",
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: DuoPalette.maskGreen),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Getcontact-Style Hashtags
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ...tags.map(
                            (t) => GestureDetector(
                              onTap: () {
                                setState(() => _selectedHashtag = t.toString());
                                _performSearch();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: DuoPalette.polarBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: DuoPalette.swanGray, width: 1.5),
                                ),
                                child: Text(
                                  t.toString(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: DuoPalette.macawBlueShadow,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Tombol Tambah Tag (+1 Kredit)
                          GestureDetector(
                            onTap: () => _openAddHashtagDialog(_contacts.indexOf(item)),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: DuoPalette.beeYellow.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                "+ Tag (+1 Kredit)",
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: DuoPalette.foxOrangeShadow),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Kotak Info Kontak (Masked vs Unlocked ala Apollo)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: DuoPalette.polarBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.phone_android_rounded, size: 16, color: DuoPalette.featherGreen),
                                    const SizedBox(width: 6),
                                    Text(
                                      item['phone'],
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5,
                                        color: unlocked ? DuoPalette.maskGreen : DuoPalette.eelDark,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.email_outlined, size: 16, color: DuoPalette.macawBlue),
                                    const SizedBox(width: 6),
                                    Text(
                                      item['email'],
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (unlocked)
                              IconButton(
                                tooltip: "Salin Nomor",
                                icon: const Icon(Icons.copy_rounded, color: DuoPalette.featherGreen),
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: item['phone']));
                                  _notifySnack("Nomor ${item['phone']} disalin!", DuoPalette.featherGreen);
                                },
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Tombol Aksi: Unlock Kredit, Template Siap Copas & Tombol Telepon + Call Script
                      if (!unlocked) ...[
                        Duo3DButton(
                          label: "Unlock Kontak Penuh (-1 Kredit)",
                          icon: Icons.lock_open_rounded,
                          color: DuoPalette.macawBlue,
                          shadowColor: DuoPalette.macawBlueShadow,
                          onPressed: () => _unlockContact(_contacts.indexOf(item)),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 44),
                            side: const BorderSide(color: DuoPalette.beetlePurple, width: 2),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.auto_awesome_rounded, color: DuoPalette.beetlePurple),
                          label: const Text(
                            "Lihat Template Copas (WA / Email / LinkedIn)",
                            style: TextStyle(fontWeight: FontWeight.w800, color: DuoPalette.beetlePurple),
                          ),
                          onPressed: () {
                            OutreachAndCallModals.showCopyPasteTemplates(
                              context: context,
                              targetName: item['full_name'],
                              targetRole: item['job_title'],
                              targetCompany: item['company'],
                              targetIndustry: item['industry'] ?? "bisnis & operasional",
                              hashtagHint: tags.isNotEmpty ? tags.first.toString() : "#Networking",
                            );
                          },
                        ),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: Duo3DButton(
                                label: "Template Copas",
                                icon: Icons.copy_all_rounded,
                                color: DuoPalette.beetlePurple,
                                shadowColor: const Color(0xFFA55EEA),
                                onPressed: () {
                                  OutreachAndCallModals.showCopyPasteTemplates(
                                    context: context,
                                    targetName: item['full_name'],
                                    targetRole: item['job_title'],
                                    targetCompany: item['company'],
                                    targetIndustry: item['industry'] ?? "bisnis & operasional",
                                    hashtagHint: tags.isNotEmpty ? tags.first.toString() : "#Networking",
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Duo3DButton(
                                label: "Telepon",
                                icon: Icons.call_rounded,
                                color: DuoPalette.featherGreen,
                                shadowColor: DuoPalette.maskGreen,
                                onPressed: () {
                                  OutreachAndCallModals.showLiveCallScript(
                                    context: context,
                                    targetName: item['full_name'],
                                    targetRole: item['job_title'],
                                    targetCompany: item['company'],
                                    phoneNumber: item['phone'],
                                    fordHint: "kesibukan di ${item['city']}",
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

