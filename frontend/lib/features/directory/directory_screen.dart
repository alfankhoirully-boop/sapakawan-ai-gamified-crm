import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/crm_app_provider.dart';

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key});

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final crm = context.read<CrmAppProvider>();
      if (crm.directoryResult == null) {
        crm.loadAll();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openEnrichModal(BuildContext context) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final professionCtrl = TextEditingController();
    final companyCtrl = TextEditingController();
    final cityCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Lengkapi Info Kontakmu (+15 XP & +1 Kredit)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Bantu komunitas mengenali profesi teman/relasimu secara aman (nomor disamarkan untuk user Free).',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Kontak',
                  hintText: 'Contoh: Pak Dani',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Nomor WhatsApp (08... / +628...)',
                  hintText: '081388990011',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: professionCtrl,
                decoration: const InputDecoration(
                  labelText: 'Profesi / Jabatan',
                  hintText: 'Arsitek / Purchasing / Founder',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: companyCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Perusahaan / Studio',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: cityCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Kota',
                        hintText: 'Bandung',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F3D3E),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: () async {
                    final provider = context.read<CrmAppProvider>();
                    final messenger = ScaffoldMessenger.of(context);
                    final nav = Navigator.of(ctx);
                    final res = await provider.mineAndEnrichContact(
                      rawName: nameCtrl.text,
                      phone: phoneCtrl.text,
                      profession: professionCtrl.text,
                      companyName: companyCtrl.text,
                      city: cityCtrl.text,
                    );
                    if (!mounted || res == null) return;
                    nav.pop();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          'Berhasil disimpan ke direktori! +${res['total_xp_earned']} XP & +${res['total_credits_earned']} Kredit Lookup',
                        ),
                        backgroundColor: const Color(0xFF157F5C),
                      ),
                    );
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Simpan & Klaim +15 XP + 1 Kredit'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F3D3E),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Jelajah Jejaring',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              'Crowdsourced Professional Directory (Ala Getcontact)',
              style: TextStyle(fontSize: 12, color: Color(0xFFCDE7E5)),
            ),
          ],
        ),
      ),
      body: Consumer<CrmAppProvider>(
        builder: (context, crm, _) {
          final dir = crm.directoryResult;
          final isPro = (dir?.subscriptionTier ?? crm.profile?.subscriptionTier) == 'PRO';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Lookup credit & enrich banner
              Card(
                color: const Color(0xFF0F3D3E),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.manage_search, color: Colors.amber),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isPro
                                  ? 'PRO Unlimited Lookup • Nomor Terbuka Penuh'
                                  : 'FREE Tier • ${dir?.dailyLookupUsed ?? 0}/${dir?.dailyLookupLimit ?? 3} Pencarian Hari Ini • ${dir?.lookupCredits ?? crm.profile?.lookupCredits ?? 5} Kredit',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFFB703),
                            foregroundColor: Colors.black87,
                          ),
                          onPressed: () => _openEnrichModal(context),
                          icon: const Icon(Icons.person_add_alt_1),
                          label: const Text(
                            'Lengkapi Info Kontakmu (+15 XP & +1 Kredit)',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Cari "Purchasing", "Arsitek", atau nomor HP...',
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onSubmitted: crm.searchDirectory,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0F3D3E),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                    ),
                    onPressed: crm.isLoading
                        ? null
                        : () => crm.searchDirectory(_searchController.text),
                    child: const Text('Cari'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final quick in ['Purchasing', 'Arsitek', 'Founder', 'Bandung'])
                    ActionChip(
                      label: Text(quick),
                      onPressed: () {
                        _searchController.text = quick;
                        crm.searchDirectory(quick);
                      },
                    ),
                ],
              ),
              if (crm.statusMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: crm.paywallTriggered
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: crm.paywallTriggered
                          ? const Color(0xFFFCA5A5)
                          : const Color(0xFFFDE68A),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        crm.paywallTriggered ? Icons.lock : Icons.info_outline,
                        color: crm.paywallTriggered
                            ? const Color(0xFFDC2626)
                            : const Color(0xFFB45309),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(crm.statusMessage!)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (crm.isLoading && dir == null)
                const Center(child: CircularProgressIndicator())
              else if (dir == null || dir.results.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Belum ada hasil direktori untuk kata kunci ini.'),
                  ),
                )
              else
                for (final entry in dir.results)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: const Color(0xFFE0F2FE),
                                foregroundColor: const Color(0xFF0369A1),
                                child: Text(
                                  entry.normalizedName.isNotEmpty
                                      ? entry.normalizedName[0].toUpperCase()
                                      : '?',
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.normalizedName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      '${entry.inferredIndustry ?? 'Profesional'} • ${entry.city ?? 'Indonesia'}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: Color(0xFF475569),
                                      ),
                                    ),
                                    Text(
                                      entry.isMasked
                                          ? 'Telp: ${entry.phoneDisplay} (Tersamarkan - Free)'
                                          : 'Telp: ${entry.phoneDisplay}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: entry.isMasked
                                            ? const Color(0xFFB45309)
                                            : const Color(0xFF15803D),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Chip(
                                label: Text('${entry.contributorCount} tagger'),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final tag in entry.aggregatedTags)
                                Chip(
                                  label: Text(
                                    '#$tag',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  backgroundColor: const Color(0xFFF1F5F9),
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: entry.canAddToOutreach
                                ? FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF0F3D3E),
                                    ),
                                    onPressed: () async {
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      final ok = await crm
                                          .addDirectoryToOutreach(entry.id);
                                      if (!mounted) return;
                                      if (ok) {
                                        messenger.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              '${entry.normalizedName} ditambahkan ke Pro Outreach!',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                    icon: const Icon(Icons.send),
                                    label: const Text('Masukkan ke Outreach (PRO)'),
                                  )
                                : OutlinedButton.icon(
                                    onPressed: () => crm.switchTier(tier: 'PRO'),
                                    icon: const Icon(Icons.lock_outline),
                                    label: const Text(
                                      'Upgrade Pro untuk Buka Nomor & Outreach',
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}
