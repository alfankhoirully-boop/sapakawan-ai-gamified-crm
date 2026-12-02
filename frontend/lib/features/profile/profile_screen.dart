import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/crm_app_provider.dart';
import '../warmup/warmup_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final crm = context.read<CrmAppProvider>();
      if (crm.profile == null) {
        crm.loadAll();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F3D3E),
        foregroundColor: Colors.white,
        title: const Text(
          'Profil, Streak & Paket',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: Consumer<CrmAppProvider>(
        builder: (context, crm, _) {
          final profile = crm.profile;
          if (profile == null && crm.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          final isPro = profile?.isPro ?? false;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: const Color(0xFF0F3D3E),
                            foregroundColor: Colors.white,
                            child: Text(
                              (profile?.name ?? 'A')[0].toUpperCase(),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile?.name ?? 'Alfan',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${profile?.badge ?? 'Pipeline Builder'} • Tier ${profile?.subscriptionTier ?? 'FREE'}',
                                  style: const TextStyle(
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _MetricPill(
                            label: 'Total XP',
                            value: '${profile?.totalXp ?? 0}',
                            icon: Icons.bolt,
                          ),
                          const SizedBox(width: 8),
                          _MetricPill(
                            label: 'Daily Streak',
                            value: '${profile?.streakDays ?? 1} hari',
                            icon: Icons.local_fire_department,
                          ),
                          const SizedBox(width: 8),
                          _MetricPill(
                            label: 'Lookup Kredit',
                            value: '${profile?.lookupCredits ?? 5}',
                            icon: Icons.search,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Badge Sosial:',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final badge in (profile?.socialBadges ??
                              const ['Anti-Doomscroller', 'Super Connector']))
                            Chip(
                              avatar: const Icon(
                                Icons.verified,
                                size: 16,
                                color: Color(0xFF0F3D3E),
                              ),
                              label: Text(badge),
                              backgroundColor: const Color(0xFFE6F4F1),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Bandingkan Paket Free vs Pro',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _PlanComparisonCard(
                      title: 'FREE TIER',
                      price: 'Rp 0 / selamanya',
                      isCurrent: !isPro,
                      features: const [
                        '3 Sapa Teman Acak / hari',
                        '3 Pencarian Direktori / hari (nomor tersamarkan)',
                        '+15 XP & +1 Kredit per info kontak',
                        '5x Trial Pro Sales Copilot',
                      ],
                      onSelect: isPro
                          ? () async {
                              final warmup = context.read<WarmupQuestProvider>();
                              await crm.switchTier(tier: 'FREE');
                              await warmup.loadDailyQuest();
                            }
                          : null,
                      buttonLabel: 'Aktifkan Free',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PlanComparisonCard(
                      title: 'PRO TIER',
                      price: 'Rp 149rb / bulan',
                      isCurrent: isPro,
                      isHighlighted: true,
                      features: const [
                        '20 Koneksi / hari + Filter Profesi & Tag',
                        'Direktori Unlimited & Nomor Penuh',
                        'Omnichannel Outreach Generator (6 Channel)',
                        'AI Offline Auto-Reply & Auto-Book Meet',
                      ],
                      onSelect: !isPro
                          ? () async {
                              final warmup = context.read<WarmupQuestProvider>();
                              await crm.switchTier(tier: 'PRO');
                              await warmup.loadDailyQuest();
                            }
                          : null,
                      buttonLabel: 'Upgrade ke Pro',
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFF0F3D3E), size: 20),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanComparisonCard extends StatelessWidget {
  const _PlanComparisonCard({
    required this.title,
    required this.price,
    required this.isCurrent,
    required this.features,
    required this.buttonLabel,
    this.isHighlighted = false,
    this.onSelect,
  });

  final String title;
  final String price;
  final bool isCurrent;
  final bool isHighlighted;
  final List<String> features;
  final String buttonLabel;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: isHighlighted ? const Color(0xFF0F3D3E) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isCurrent ? Colors.amber : const Color(0xFFE2E8F0),
          width: isCurrent ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isHighlighted ? Colors.amber : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              price,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: isHighlighted ? Colors.white : const Color(0xFF475569),
              ),
            ),
            const SizedBox(height: 10),
            for (final f in features) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.check_circle,
                    size: 14,
                    color: isHighlighted ? Colors.amber : const Color(0xFF16A34A),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      f,
                      style: TextStyle(
                        fontSize: 12,
                        color: isHighlighted
                            ? Colors.white.withValues(alpha: 0.92)
                            : const Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: isHighlighted
                      ? Colors.amber
                      : const Color(0xFF0F3D3E),
                  foregroundColor:
                      isHighlighted ? Colors.black87 : Colors.white,
                ),
                onPressed: onSelect,
                child: Text(isCurrent ? 'Paket Aktif' : buttonLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
