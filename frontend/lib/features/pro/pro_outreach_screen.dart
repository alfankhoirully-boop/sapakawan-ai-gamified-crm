import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/crm_app_provider.dart';
import '../warmup/warmup_service.dart';

class ProOutreachScreen extends StatefulWidget {
  const ProOutreachScreen({super.key});

  @override
  State<ProOutreachScreen> createState() => _ProOutreachScreenState();
}

class _ProOutreachScreenState extends State<ProOutreachScreen> {
  String _selectedChannel = 'whatsapp';
  int? _selectedLeadId;
  final TextEditingController _inboxMsgCtrl = TextEditingController(
    text: 'Halo, boleh jadwalin Google Meet besok jam 10:00?',
  );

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
  void dispose() {
    _inboxMsgCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSwitchTier(BuildContext context) async {
    final crm = context.read<CrmAppProvider>();
    final warmup = context.read<WarmupQuestProvider>();
    await crm.switchTier();
    await warmup.loadDailyQuest();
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
              'Pro Sales & AI Copilot',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              'Omnichannel Outreach • AI Offline Reply • Auto-Meet',
              style: TextStyle(fontSize: 12, color: Color(0xFFCDE7E5)),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                backgroundColor: Colors.amber.shade500,
                foregroundColor: Colors.black87,
              ),
              onPressed: () => _handleSwitchTier(context),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: const Text(
                'Switch Free / Pro Tier',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
      body: Consumer<CrmAppProvider>(
        builder: (context, crm, _) {
          final profile = crm.profile;
          final isPro = profile?.isPro ?? false;
          final leads = crm.leads;
          final activeLeadId = _selectedLeadId ??
              (leads.isNotEmpty ? leads.first.id : null);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Tier & Quota status banner
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isPro
                      ? const Color(0xFF0F3D3E)
                      : const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      isPro ? Icons.workspace_premium : Icons.hourglass_bottom,
                      color: Colors.amber,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isPro
                            ? 'PRO TIER AKTIF — Akses Penuh Tanpa Batas'
                            : 'FREE TIER — Sisa Trial Pro: ${profile?.proTrialRemaining ?? 5}/${profile?.proTrialLimit ?? 5}x',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (crm.statusMessage != null) ...[
                const SizedBox(height: 10),
                MaterialBanner(
                  backgroundColor: crm.paywallTriggered
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFFFFF3CD),
                  content: Text(crm.statusMessage!),
                  actions: [
                    if (crm.paywallTriggered)
                      TextButton(
                        onPressed: () => _handleSwitchTier(context),
                        child: const Text('Upgrade ke PRO'),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              // 1. Omnichannel Cold Outreach Generator
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Omnichannel Cold Outreach Generator',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (leads.isNotEmpty)
                        DropdownButtonFormField<int>(
                          initialValue: activeLeadId,
                          decoration: const InputDecoration(
                            labelText: 'Pilih Prospek / Kontak',
                            border: OutlineInputBorder(),
                          ),
                          items: leads
                              .map(
                                (l) => DropdownMenuItem<int>(
                                  value: l.id,
                                  child: Text(
                                    '${l.picName} (${l.companyName ?? '-'})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) =>
                              setState(() => _selectedLeadId = val),
                        ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final ch in const [
                            'whatsapp',
                            'email',
                            'linkedin',
                            'instagram',
                            'tiktok',
                            'marketplace',
                          ])
                            ChoiceChip(
                              label: Text(ch.toUpperCase()),
                              selected: _selectedChannel == ch,
                              onSelected: (_) =>
                                  setState(() => _selectedChannel = ch),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: activeLeadId == null || crm.isLoading
                              ? null
                              : () => crm.generateOutreachDrafts(
                                    leadId: activeLeadId,
                                    channel: _selectedChannel,
                                  ),
                          icon: const Icon(Icons.auto_fix_high),
                          label: const Text('Generate Cold Outreach Draft'),
                        ),
                      ),
                      for (final draft in crm.outreachDrafts) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                draft.angle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: Color(0xFF0F3D3E),
                                ),
                              ),
                              if (draft.subject != null)
                                Text(
                                  'Subject: ${draft.subject}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              const SizedBox(height: 4),
                              Text(draft.message, style: const TextStyle(fontSize: 12.5)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // 2. AI Offline Auto-Reply Switch & Unified Inbox
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'AI Offline Auto-Reply & Auto-Booking',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          (profile?.isOnline ?? true)
                              ? 'Status: ONLINE (AI diam, Anda balas manual)'
                              : 'Status: OFFLINE (AI aktif membalas & booking Meet)',
                        ),
                        value: !(profile?.isOnline ?? true),
                        onChanged: (_) => crm.toggleOfflineAutoReply(),
                      ),
                      const Divider(),
                      const Text(
                        'Unified Inbox Simulator',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _inboxMsgCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Simulasi Pesan Masuk Prospek',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: activeLeadId == null || crm.isLoading
                              ? null
                              : () => crm.simulateProInboxMessage(
                                    leadId: activeLeadId,
                                    channel: _selectedChannel,
                                    message: _inboxMsgCtrl.text,
                                  ),
                          icon: const Icon(Icons.mark_chat_read),
                          label: const Text('Kirim ke Unified Inbox / Webhook'),
                        ),
                      ),
                      for (final msg in crm.inboxMessages.take(4)) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: msg.isAiGenerated
                                ? const Color(0xFFF0FDF4)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${msg.isAiGenerated ? '[AI Reply]' : '[Inbound ${msg.channel}]'} ${msg.content}',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // 3. Scheduled Online / Offline Meetings
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Jadwal Online / Offline Meeting',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (crm.appointments.isEmpty)
                        const Text(
                          'Belum ada jadwal meeting terkonfirmasi.',
                          style: TextStyle(color: Color(0xFF64748B)),
                        )
                      else
                        for (final appt in crm.appointments)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              appt.meetingType == 'ONLINE_MEET'
                                  ? Icons.videocam
                                  : Icons.location_on,
                              color: const Color(0xFF0F3D3E),
                            ),
                            title: Text(
                              '${appt.meetingType} • ${appt.status}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${appt.scheduledTime}\n${appt.meetingLinkOrLocation}',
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
