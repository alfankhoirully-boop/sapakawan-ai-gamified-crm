import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'warmup_models.dart';
import 'warmup_service.dart';

class DailyConnectScreen extends StatefulWidget {
  const DailyConnectScreen({super.key});

  @override
  State<DailyConnectScreen> createState() => _DailyConnectScreenState();
}

class _DailyConnectScreenState extends State<DailyConnectScreen> {
  int? _openedModalQuestId;
  final TextEditingController _tagFilterController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<WarmupQuestProvider>();
      await provider.initNotifications();
      await provider.loadDailyQuest();
    });
  }

  @override
  void dispose() {
    _tagFilterController.dispose();
    super.dispose();
  }

  void _maybeOpenModalFromDeepLink(
    BuildContext context,
    WarmupQuestProvider provider,
  ) {
    final targetQuestId = provider.pendingModalQuestId;
    final dashboard = provider.dashboard;
    if (targetQuestId == null ||
        dashboard == null ||
        _openedModalQuestId == targetQuestId) {
      return;
    }

    final match = dashboard.quests.where((q) => q.questId == targetQuestId);
    if (match.isEmpty) return;

    final card = match.first;
    _openedModalQuestId = targetQuestId;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      provider.clearPendingModal();
      await _showFourPhaseCallGuideModal(
        context: this.context,
        card: card,
        fourPhaseGuide: dashboard.fourPhaseGuide,
      );
      if (mounted) {
        _openedModalQuestId = null;
      }
    });
  }

  Future<void> _showFourPhaseCallGuideModal({
    required BuildContext context,
    required DailyQuestCardData card,
    required List<CallPhaseGuide> fourPhaseGuide,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _FourPhaseCallModalContent(
        card: card,
        fourPhaseGuide: fourPhaseGuide,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBF8F4),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F3D3E),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sapa Hari Ini',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              'Anti-Doomscroll • Silaturahmi Hangat Tanpa Jualan',
              style: TextStyle(fontSize: 12, color: Color(0xFFCDE7E5)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang',
            onPressed: () =>
                context.read<WarmupQuestProvider>().loadDailyQuest(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Consumer<WarmupQuestProvider>(
        builder: (context, provider, _) {
          _maybeOpenModalFromDeepLink(context, provider);

          if (provider.isLoading && provider.dashboard == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final dashboard = provider.dashboard;
          if (dashboard == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
                    const SizedBox(height: 12),
                    Text(
                      provider.errorMessage ??
                          'Data Sapa Hari Ini belum tersedia.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: provider.loadDailyQuest,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          final isPro = dashboard.subscriptionTier == 'PRO';

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: _AntiDoomscrollHeader(dashboard: dashboard),
              ),
              if (isPro)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _tagFilterController,
                          decoration: InputDecoration(
                            hintText:
                                'Filter Pro by Profesi / Tag (mis. Purchasing, Arsitek)',
                            isDense: true,
                            filled: true,
                            fillColor: Colors.white,
                            prefixIcon: const Icon(Icons.filter_alt_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onSubmitted: (val) =>
                              provider.loadDailyQuest(tag: val),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => provider.loadDailyQuest(
                          tag: _tagFilterController.text,
                        ),
                        child: const Text('Filter'),
                      ),
                    ],
                  ),
                ),
              if (provider.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MaterialBanner(
                    backgroundColor: const Color(0xFFFFF3CD),
                    content: Text(provider.errorMessage!),
                    actions: [
                      TextButton(
                        onPressed: provider.loadDailyQuest,
                        child: const Text('Muat Ulang'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => provider.loadDailyQuest(
                    tag: _tagFilterController.text.isEmpty
                        ? null
                        : _tagFilterController.text,
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                    itemCount: dashboard.quests.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 16),
                    itemBuilder: (context, i) {
                      final card = dashboard.quests[i];
                      return _DailyConnectContactCard(
                        key: ValueKey('quest_card_${card.questId}'),
                        index: i + 1,
                        card: card,
                        templates: dashboard.templates,
                        fourPhaseGuide: dashboard.fourPhaseGuide,
                        isBusy: provider.isQuestBusy(card.questId),
                        isHighlighted:
                            provider.highlightedQuestId == card.questId ||
                                card.status == WarmupQuestStatus.readyToCall,
                        onOpenCallModal: () => _showFourPhaseCallGuideModal(
                          context: context,
                          card: card,
                          fourPhaseGuide: dashboard.fourPhaseGuide,
                        ),
                      );
                    },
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

class _AntiDoomscrollHeader extends StatelessWidget {
  const _AntiDoomscrollHeader({required this.dashboard});

  final DailyQuestDashboard dashboard;

  @override
  Widget build(BuildContext context) {
    final isPro = dashboard.subscriptionTier == 'PRO';
    final targetCount =
        dashboard.quests.isEmpty ? (isPro ? 5 : 3) : dashboard.quests.length;
    final progress = (dashboard.completedCount / targetCount).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F3D3E), Color(0xFF1F7A6E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F3D3E).withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.favorite_rounded, color: Color(0xFFFFB703)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isPro
                      ? 'Berhenti Doomscrolling, Sapa $targetCount Koneksi Hari Ini'
                      : 'Berhenti Doomscrolling, Sapa 3 Teman Hari Ini',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isPro ? Colors.amber.shade500 : Colors.white24,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  dashboard.subscriptionTier,
                  style: TextStyle(
                    color: isPro ? Colors.black87 : Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${dashboard.salesName} • ${dashboard.totalXp} XP • Streak ${dashboard.streakDays} hari • ${dashboard.completedCount}/$targetCount Tersapa',
            style: const TextStyle(
              color: Color(0xFFD8F3EF),
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFFFFD166)),
            ),
          ),
        ],
      ),
    );
  }
}

class _BlinkingPermissionBadge extends StatefulWidget {
  const _BlinkingPermissionBadge({this.suggestedCallTime});

  final String? suggestedCallTime;

  @override
  State<_BlinkingPermissionBadge> createState() =>
      _BlinkingPermissionBadgeState();
}

class _BlinkingPermissionBadgeState extends State<_BlinkingPermissionBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1.0).animate(_controller),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFDC2626),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.notifications_active,
                size: 14, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              widget.suggestedCallTime != null
                  ? 'IZIN TELEPON DITERIMA • ${widget.suggestedCallTime}'
                  : 'IZIN TELEPON DITERIMA',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyConnectContactCard extends StatefulWidget {
  const _DailyConnectContactCard({
    super.key,
    required this.index,
    required this.card,
    required this.templates,
    required this.fourPhaseGuide,
    required this.isBusy,
    required this.isHighlighted,
    required this.onOpenCallModal,
  });

  final int index;
  final DailyQuestCardData card;
  final List<PermissionTemplate> templates;
  final List<CallPhaseGuide> fourPhaseGuide;
  final bool isBusy;
  final bool isHighlighted;
  final VoidCallback onOpenCallModal;

  @override
  State<_DailyConnectContactCard> createState() =>
      _DailyConnectContactCardState();
}

class _DailyConnectContactCardState extends State<_DailyConnectContactCard> {
  late String _selectedTemplateId;
  late TextEditingController _permissionController;
  late TextEditingController _notesController;
  late Set<String> _checkedPhases;
  bool _isStep2Expanded = false;

  @override
  void initState() {
    super.initState();
    _selectedTemplateId = widget.card.permissionTemplateId ??
        (widget.templates.isNotEmpty
            ? widget.templates.first.id
            : 'kontak_lama');

    final initialPermissionText = widget.card.permissionMessageSent ??
        widget.card.renderedTemplates[_selectedTemplateId] ??
        '';
    _permissionController = TextEditingController(text: initialPermissionText);
    _notesController = TextEditingController(
      text: widget.card.lifeBusinessUpdate ?? '',
    );
    _checkedPhases = Set<String>.from(widget.card.completedPhases);
    _isStep2Expanded =
        widget.card.status == WarmupQuestStatus.permissionSent ||
            widget.card.status == WarmupQuestStatus.readyToCall;
  }

  @override
  void didUpdateWidget(covariant _DailyConnectContactCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card.status != widget.card.status) {
      if (widget.card.status == WarmupQuestStatus.permissionSent ||
          widget.card.status == WarmupQuestStatus.readyToCall) {
        _isStep2Expanded = true;
      }
      if (widget.card.permissionMessageSent != null) {
        _permissionController.text = widget.card.permissionMessageSent!;
      }
      if (widget.card.lifeBusinessUpdate != null) {
        _notesController.text = widget.card.lifeBusinessUpdate!;
      }
    }
  }

  @override
  void dispose() {
    _permissionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onTemplateChanged(String? templateId) {
    if (templateId == null) return;
    setState(() {
      _selectedTemplateId = templateId;
      _permissionController.text =
          widget.card.renderedTemplates[templateId] ??
              _permissionController.text;
    });
  }

  Future<void> _handleSendPermission() async {
    final provider = context.read<WarmupQuestProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await provider.sendWaPermission(
      card: widget.card,
      templateId: _selectedTemplateId,
      message: _permissionController.text,
    );

    if (!mounted || result == null) return;
    setState(() => _isStep2Expanded = true);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.xpEarned > 0
              ? 'WA Permisi nyapa terkirim! +${result.xpEarned} XP'
              : 'WA Permisi dibuka kembali.',
        ),
        backgroundColor: const Color(0xFF157F5C),
      ),
    );
  }

  Future<void> _handleSimulateProspectReply() async {
    final provider = context.read<WarmupQuestProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await provider.simulateProspectPermissionReply(
      card: widget.card,
      replyMessage: 'Boleh banget, yuk telpon santai jam 2 ya!',
    );
    if (!mounted || result == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.suggestedCallTime != null
              ? 'Balasan diterima! Saran jam ngobrol: ${result.suggestedCallTime}'
              : 'Balasan izin telepon diterima!',
        ),
        backgroundColor: const Color(0xFFDC2626),
      ),
    );
  }

  Future<void> _handleOpenDialerAndGuide({required bool useWaCall}) async {
    setState(() => _isStep2Expanded = true);
    final provider = context.read<WarmupQuestProvider>();
    if (useWaCall) {
      await provider.launchWaCall(widget.card);
    } else {
      await provider.launchPhoneDialer(widget.card);
    }
    if (!mounted) return;
    widget.onOpenCallModal();
  }

  Future<void> _handleCompleteCall() async {
    final provider = context.read<WarmupQuestProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await provider.completeCallQuest(
      card: widget.card,
      completedPhases: _checkedPhases.toList(),
      lifeBusinessUpdate: _notesController.text,
    );
    if (!mounted || result == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Obrolan hangat selesai! +${result.xpEarned} XP (Total: ${result.newTotalXp} XP)',
        ),
        backgroundColor: const Color(0xFF0F3D3E),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final isReady = card.status == WarmupQuestStatus.readyToAsk;
    final isPermissionSent = card.status == WarmupQuestStatus.permissionSent;
    final isReadyToCall = card.status == WarmupQuestStatus.readyToCall;
    final isDeferred = card.status == WarmupQuestStatus.permissionDeferred;
    final isCompleted = card.status == WarmupQuestStatus.callCompleted;

    return Card(
      elevation: widget.isHighlighted ? 4 : 1.5,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isReadyToCall || widget.isHighlighted
              ? const Color(0xFFDC2626)
              : isCompleted
                  ? const Color(0xFF2E9E6B)
                  : isPermissionSent
                      ? const Color(0xFF0284C7)
                      : const Color(0xFFE2E8F0),
          width: isReadyToCall || widget.isHighlighted ? 2 : 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isReadyToCall || widget.isHighlighted) ...[
              _BlinkingPermissionBadge(
                suggestedCallTime: card.suggestedCallTime,
              ),
              const SizedBox(height: 10),
            ],
            _buildContactHeader(card),
            if (card.communityTags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in card.communityTags.take(4))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFC7D2FE)),
                      ),
                      child: Text(
                        '#$tag',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF3730A3),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (card.lastPermissionReply != null &&
                card.lastPermissionReply!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(
                  'Balasan Teman: "${card.lastPermissionReply}"'
                  '${card.suggestedCallTime != null ? ' • Jam Luang: ${card.suggestedCallTime}' : ''}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF991B1B),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            _buildStepOneSection(card, isReady),
            if (isPermissionSent || isDeferred) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFB91C1C),
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    backgroundColor: const Color(0xFFFFFBFB),
                  ),
                  onPressed:
                      widget.isBusy ? null : _handleSimulateProspectReply,
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text(
                    'Simulasikan Prospek Balas WA Permisi',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _buildStepTwoSection(
              card,
              isReady: isReady,
              isDeferred: isDeferred,
              isUnlocked: isPermissionSent || isReadyToCall || isCompleted,
              isCompleted: isCompleted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactHeader(DailyQuestCardData card) {
    final statusBadge = switch (card.status) {
      WarmupQuestStatus.readyToAsk => (
          label: 'Siap Disapa',
          bg: const Color(0xFFFFF7ED),
          fg: const Color(0xFFC2410C),
        ),
      WarmupQuestStatus.permissionSent => (
          label: 'Permisi Terkirim',
          bg: const Color(0xFFE0F2FE),
          fg: const Color(0xFF0369A1),
        ),
      WarmupQuestStatus.readyToCall => (
          label: 'Siap Ditelepon',
          bg: const Color(0xFFFEE2E2),
          fg: const Color(0xFFB91C1C),
        ),
      WarmupQuestStatus.permissionDeferred => (
          label: 'Dijadwalkan Ulang',
          bg: const Color(0xFFFEF9C3),
          fg: const Color(0xFF854D0E),
        ),
      WarmupQuestStatus.callCompleted => (
          label: 'Tersapa (+${card.xpEarned} XP)',
          bg: const Color(0xFFDCFCE7),
          fg: const Color(0xFF15803D),
        ),
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: const Color(0xFF0F3D3E),
          foregroundColor: Colors.white,
          child: Text(
            '${widget.index}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                card.picName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                [
                  if (card.picRole != null && card.picRole!.isNotEmpty)
                    card.picRole!,
                  if (card.companyName != null && card.companyName!.isNotEmpty)
                    card.companyName!,
                  if (card.city != null && card.city!.isNotEmpty) card.city!,
                ].join(' • '),
                style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
              ),
              if (card.whatsapp != null && card.whatsapp!.isNotEmpty)
                Text(
                  'WA: ${card.whatsapp}',
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: statusBadge.bg,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            statusBadge.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: statusBadge.fg,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStepOneSection(DailyQuestCardData card, bool isReady) {
    final stepDone = !isReady;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: stepDone ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBF5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: stepDone ? const Color(0xFF86EFAC) : const Color(0xFFFED7AA),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                stepDone ? Icons.check_circle : Icons.looks_one,
                color: stepDone
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFEA580C),
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '1. Kirim WA Permisi Nyapa (+10 XP)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (widget.templates.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: _selectedTemplateId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Pilih Gaya Bahasa (Santai / Akrab / Sopan)',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: widget.templates
                  .map(
                    (tpl) => DropdownMenuItem<String>(
                      value: tpl.id,
                      child: Text(
                        '${tpl.label} — ${tpl.description}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: stepDone ? null : _onTemplateChanged,
            ),
          const SizedBox(height: 10),
          TextField(
            controller: _permissionController,
            readOnly: stepDone,
            maxLines: 4,
            minLines: 3,
            decoration: InputDecoration(
              labelText: 'Pesan Permisi Hangat (No-Pitch, dapat diedit)',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor:
                    stepDone ? const Color(0xFF16A34A) : const Color(0xFF128C7E),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: widget.isBusy ? null : _handleSendPermission,
              icon: Icon(stepDone ? Icons.open_in_new : Icons.chat),
              label: Text(
                stepDone
                    ? 'WA Permisi Terkirim (Buka Ulang WA)'
                    : '1. Kirim WA Permisi Nyapa (+10 XP)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepTwoSection(
    DailyQuestCardData card, {
    required bool isReady,
    required bool isDeferred,
    required bool isUnlocked,
    required bool isCompleted,
  }) {
    return Opacity(
      opacity: isUnlocked ? 1.0 : 0.65,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isCompleted
              ? const Color(0xFFF0FDF4)
              : isUnlocked
                  ? const Color(0xFFF0F9FF)
                  : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isCompleted
                ? const Color(0xFF86EFAC)
                : isUnlocked
                    ? const Color(0xFF7DD3FC)
                    : const Color(0xFFCBD5E1),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isCompleted
                      ? Icons.check_circle
                      : isUnlocked
                          ? Icons.looks_two
                          : Icons.lock_outline,
                  color: isCompleted
                      ? const Color(0xFF16A34A)
                      : isUnlocked
                          ? const Color(0xFF0369A1)
                          : const Color(0xFF64748B),
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '2. Telepon & Buka Obrolan Hangat (+50 XP)',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (isReady)
              const Text(
                'Terkunci: Kirim WA Permisi Nyapa terlebih dahulu sebelum menelepon agar obrolan terasa nyaman.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              )
            else if (isDeferred)
              const Text(
                'Teman sedang sibuk/rapat. Tunggu kabar berikutnya atau simulasikan balasan izin di atas.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF854D0E)),
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0369A1),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () =>
                        _handleOpenDialerAndGuide(useWaCall: false),
                    icon: const Icon(Icons.phone_forwarded, size: 18),
                    label: const Text(
                      '2. Telepon & Buka Obrolan Hangat (+50 XP)',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _handleOpenDialerAndGuide(useWaCall: true),
                    icon: const Icon(Icons.call, size: 18),
                    label: const Text('Buka WA Call'),
                  ),
                ],
              ),
              if (_isStep2Expanded || isCompleted) ...[
                const SizedBox(height: 12),
                const Text(
                  'Panduan 4 Fase Obrolan Hangat:',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      for (final phase in widget.fourPhaseGuide)
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _checkedPhases.contains(phase.id),
                          onChanged: isCompleted
                              ? null
                              : (checked) {
                                  setState(() {
                                    if (checked == true) {
                                      _checkedPhases.add(phase.id);
                                    } else {
                                      _checkedPhases.remove(phase.id);
                                    }
                                  });
                                },
                          title: Text(
                            phase.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            phase.prompt,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _notesController,
                  readOnly: isCompleted,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText:
                        'Catatan Kabar / Life & Business Update (+20 XP bonus)',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (!isCompleted)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F3D3E),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: widget.isBusy ? null : _handleCompleteCall,
                      icon: const Icon(Icons.task_alt),
                      label: const Text(
                        'Simpan Hasil Obrolan (+30 XP + 20 XP Catatan)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _FourPhaseCallModalContent extends StatefulWidget {
  const _FourPhaseCallModalContent({
    required this.card,
    required this.fourPhaseGuide,
  });

  final DailyQuestCardData card;
  final List<CallPhaseGuide> fourPhaseGuide;

  @override
  State<_FourPhaseCallModalContent> createState() =>
      _FourPhaseCallModalContentState();
}

class _FourPhaseCallModalContentState
    extends State<_FourPhaseCallModalContent> {
  late final Set<String> _checkedPhases;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _checkedPhases = Set<String>.from(widget.card.completedPhases);
    _notesController =
        TextEditingController(text: widget.card.lifeBusinessUpdate ?? '');
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WarmupQuestProvider>();
    final card = widget.card;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.phone_in_talk, color: Color(0xFF0F3D3E)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Panduan 4 Fase Pertanyaan Telepon',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${card.picName}${card.companyName != null ? ' • ${card.companyName}' : ''}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0369A1),
              ),
            ),
            if (card.suggestedCallTime != null) ...[
              const SizedBox(height: 4),
              Text(
                'Saran jam telepon: ${card.suggestedCallTime}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB91C1C),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => provider.launchPhoneDialer(card),
                    icon: const Icon(Icons.call),
                    label: Text(
                      'Panggil Sekarang (${card.whatsapp ?? 'tel:'})',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => provider.launchWaCall(card),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('WA Call'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (final phase in widget.fourPhaseGuide)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _checkedPhases.contains(phase.id),
                onChanged: (checked) {
                  setState(() {
                    if (checked == true) {
                      _checkedPhases.add(phase.id);
                    } else {
                      _checkedPhases.remove(phase.id);
                    }
                  });
                },
                title: Text(
                  phase.title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  phase.prompt,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText:
                    'Catatan Kabar / Life & Business Update (+20 XP bonus)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F3D3E),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: provider.isQuestBusy(card.questId)
                    ? null
                    : () async {
                        final nav = Navigator.of(context);
                        final messenger = ScaffoldMessenger.of(context);
                        final res = await provider.completeCallQuest(
                          card: card,
                          completedPhases: _checkedPhases.toList(),
                          lifeBusinessUpdate: _notesController.text,
                        );
                        if (!mounted || res == null) return;
                        nav.pop();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Obrolan hangat selesai! +${res.xpEarned} XP',
                            ),
                            backgroundColor: const Color(0xFF0F3D3E),
                          ),
                        );
                      },
                icon: const Icon(Icons.task_alt),
                label: const Text(
                  'Simpan Hasil Obrolan (+30 XP + 20 XP Catatan)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
