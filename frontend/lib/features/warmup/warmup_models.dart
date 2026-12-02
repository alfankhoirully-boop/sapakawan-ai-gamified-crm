/// Data models for the Daily Humanized Call Quest feature.
library;

enum WarmupQuestStatus {
  readyToAsk('READY_TO_ASK'),
  permissionSent('PERMISSION_SENT'),
  readyToCall('READY_TO_CALL'),
  permissionDeferred('PERMISSION_DEFERRED'),
  callCompleted('CALL_COMPLETED');

  const WarmupQuestStatus(this.apiValue);
  final String apiValue;

  static WarmupQuestStatus fromApi(String? value) {
    switch ((value ?? '').toUpperCase()) {
      case 'PERMISSION_SENT':
        return WarmupQuestStatus.permissionSent;
      case 'READY_TO_CALL':
        return WarmupQuestStatus.readyToCall;
      case 'PERMISSION_DEFERRED':
        return WarmupQuestStatus.permissionDeferred;
      case 'CALL_COMPLETED':
        return WarmupQuestStatus.callCompleted;
      case 'READY_TO_ASK':
      default:
        return WarmupQuestStatus.readyToAsk;
    }
  }
}

class PermissionTemplate {
  const PermissionTemplate({
    required this.id,
    required this.label,
    required this.description,
    required this.template,
  });

  final String id;
  final String label;
  final String description;
  final String template;

  factory PermissionTemplate.fromJson(Map<String, dynamic> json) {
    return PermissionTemplate(
      id: json['id'] as String? ?? 'kontak_lama',
      label: json['label'] as String? ?? 'Kontak Lama',
      description: json['description'] as String? ?? '',
      template: json['template'] as String? ?? '',
    );
  }
}

class CallPhaseGuide {
  const CallPhaseGuide({
    required this.id,
    required this.title,
    required this.prompt,
  });

  final String id;
  final String title;
  final String prompt;

  factory CallPhaseGuide.fromJson(Map<String, dynamic> json) {
    return CallPhaseGuide(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      prompt: json['prompt'] as String? ?? '',
    );
  }
}

class DailyQuestCardData {
  const DailyQuestCardData({
    required this.questId,
    required this.leadId,
    required this.salesId,
    required this.status,
    required this.picName,
    this.picRole,
    this.companyName,
    this.whatsapp,
    this.whatsappInternational,
    required this.sapaan,
    required this.namaPicShort,
    required this.konteks,
    this.communityTags = const [],
    this.inferredIndustry,
    this.city,
    required this.renderedTemplates,
    this.permissionTemplateId,
    this.permissionMessageSent,
    this.suggestedCallTime,
    this.lastPermissionReply,
    this.completedPhases = const [],
    this.lifeBusinessUpdate,
    this.xpEarned = 0,
  });

  final int questId;
  final int leadId;
  final int salesId;
  final WarmupQuestStatus status;
  final String picName;
  final String? picRole;
  final String? companyName;
  final String? whatsapp;
  final String? whatsappInternational;
  final String sapaan;
  final String namaPicShort;
  final String konteks;
  final List<String> communityTags;
  final String? inferredIndustry;
  final String? city;
  final Map<String, String> renderedTemplates;
  final String? permissionTemplateId;
  final String? permissionMessageSent;
  final String? suggestedCallTime;
  final String? lastPermissionReply;
  final List<String> completedPhases;
  final String? lifeBusinessUpdate;
  final int xpEarned;

  DailyQuestCardData copyWith({
    WarmupQuestStatus? status,
    String? permissionTemplateId,
    String? permissionMessageSent,
    String? suggestedCallTime,
    String? lastPermissionReply,
    List<String>? completedPhases,
    String? lifeBusinessUpdate,
    int? xpEarned,
  }) {
    return DailyQuestCardData(
      questId: questId,
      leadId: leadId,
      salesId: salesId,
      status: status ?? this.status,
      picName: picName,
      picRole: picRole,
      companyName: companyName,
      whatsapp: whatsapp,
      whatsappInternational: whatsappInternational,
      sapaan: sapaan,
      namaPicShort: namaPicShort,
      konteks: konteks,
      communityTags: communityTags,
      inferredIndustry: inferredIndustry,
      city: city,
      renderedTemplates: renderedTemplates,
      permissionTemplateId: permissionTemplateId ?? this.permissionTemplateId,
      permissionMessageSent: permissionMessageSent ?? this.permissionMessageSent,
      suggestedCallTime: suggestedCallTime ?? this.suggestedCallTime,
      lastPermissionReply: lastPermissionReply ?? this.lastPermissionReply,
      completedPhases: completedPhases ?? this.completedPhases,
      lifeBusinessUpdate: lifeBusinessUpdate ?? this.lifeBusinessUpdate,
      xpEarned: xpEarned ?? this.xpEarned,
    );
  }

  /// Normalizes local Indonesian numbers (08...) into wa.me digits (628...).
  String get normalizedWaDigits {
    final intl = whatsappInternational;
    if (intl != null && intl.isNotEmpty) return intl;
    final raw = (whatsapp ?? '').replaceAll(RegExp(r'\D'), '');
    if (raw.isEmpty) return '';
    if (raw.startsWith('0')) return '62${raw.substring(1)}';
    if (!raw.startsWith('62')) return '62$raw';
    return raw;
  }

  Uri buildWhatsAppPermissionUri(String message) {
    final digits = normalizedWaDigits;
    final encoded = Uri.encodeComponent(message);
    return Uri.parse('https://wa.me/$digits?text=$encoded');
  }

  Uri? buildTelUri() {
    final raw = (whatsapp ?? '').replaceAll(RegExp(r'[^\d+]'), '');
    if (raw.isEmpty) return null;
    return Uri.parse('tel:$raw');
  }

  Uri? buildWaCallUri() {
    final digits = normalizedWaDigits;
    if (digits.isEmpty) return null;
    return Uri.parse('https://wa.me/$digits');
  }

  factory DailyQuestCardData.fromJson(Map<String, dynamic> json) {
    final rawTemplates =
        (json['rendered_templates'] as Map<String, dynamic>?) ?? {};
    final templatesMap = rawTemplates.map(
      (key, value) => MapEntry(key, value?.toString() ?? ''),
    );
    final rawPhases = (json['completed_phases'] as List<dynamic>?) ?? const [];
    final rawCommunityTags =
        (json['community_tags'] as List<dynamic>?) ?? const [];

    return DailyQuestCardData(
      questId: (json['quest_id'] as num).toInt(),
      leadId: (json['lead_id'] as num).toInt(),
      salesId: (json['sales_id'] as num).toInt(),
      status: WarmupQuestStatus.fromApi(json['status'] as String?),
      picName: json['pic_name'] as String? ?? 'Rekan Bisnis',
      picRole: json['pic_role'] as String?,
      companyName: json['company_name'] as String?,
      whatsapp: json['whatsapp'] as String?,
      whatsappInternational: json['whatsapp_international'] as String?,
      sapaan: json['sapaan'] as String? ?? 'Pak/Bu',
      namaPicShort: json['nama_pic_short'] as String? ?? 'Rekan',
      konteks: json['konteks'] as String? ?? 'jaringan bisnis',
      communityTags: rawCommunityTags.map((e) => e.toString()).toList(),
      inferredIndustry: json['inferred_industry'] as String?,
      city: json['city'] as String?,
      renderedTemplates: templatesMap,
      permissionTemplateId: json['permission_template_id'] as String?,
      permissionMessageSent: json['permission_message_sent'] as String?,
      suggestedCallTime: json['suggested_call_time'] as String?,
      lastPermissionReply: json['last_permission_reply'] as String?,
      completedPhases: rawPhases.map((e) => e.toString()).toList(),
      lifeBusinessUpdate: json['life_business_update'] as String?,
      xpEarned: (json['xp_earned'] as num?)?.toInt() ?? 0,
    );
  }
}

class DailyQuestDashboard {
  const DailyQuestDashboard({
    required this.salesId,
    required this.salesName,
    this.subscriptionTier = 'FREE',
    this.dailyLimit = 3,
    required this.totalXp,
    required this.badge,
    required this.streakDays,
    this.activeTagFilter,
    required this.templates,
    required this.fourPhaseGuide,
    required this.quests,
  });

  final int salesId;
  final String salesName;
  final String subscriptionTier;
  final int dailyLimit;
  final int totalXp;
  final String badge;
  final int streakDays;
  final String? activeTagFilter;
  final List<PermissionTemplate> templates;
  final List<CallPhaseGuide> fourPhaseGuide;
  final List<DailyQuestCardData> quests;

  int get completedCount =>
      quests.where((q) => q.status == WarmupQuestStatus.callCompleted).length;

  int get permissionSentCount => quests
      .where(
        (q) =>
            q.status == WarmupQuestStatus.permissionSent ||
            q.status == WarmupQuestStatus.readyToCall ||
            q.status == WarmupQuestStatus.callCompleted,
      )
      .length;

  DailyQuestDashboard copyWith({
    int? totalXp,
    String? badge,
    String? subscriptionTier,
    int? dailyLimit,
    List<DailyQuestCardData>? quests,
  }) {
    return DailyQuestDashboard(
      salesId: salesId,
      salesName: salesName,
      subscriptionTier: subscriptionTier ?? this.subscriptionTier,
      dailyLimit: dailyLimit ?? this.dailyLimit,
      totalXp: totalXp ?? this.totalXp,
      badge: badge ?? this.badge,
      streakDays: streakDays,
      activeTagFilter: activeTagFilter,
      templates: templates,
      fourPhaseGuide: fourPhaseGuide,
      quests: quests ?? this.quests,
    );
  }

  factory DailyQuestDashboard.fromJson(Map<String, dynamic> json) {
    final templatesList = ((json['templates'] as List<dynamic>?) ?? const [])
        .map((e) => PermissionTemplate.fromJson(e as Map<String, dynamic>))
        .toList();
    final guideList = ((json['four_phase_guide'] as List<dynamic>?) ?? const [])
        .map((e) => CallPhaseGuide.fromJson(e as Map<String, dynamic>))
        .toList();
    final questList = ((json['quests'] as List<dynamic>?) ?? const [])
        .map((e) => DailyQuestCardData.fromJson(e as Map<String, dynamic>))
        .toList();

    return DailyQuestDashboard(
      salesId: (json['sales_id'] as num).toInt(),
      salesName: json['sales_name'] as String? ?? 'Sales',
      subscriptionTier: json['subscription_tier'] as String? ?? 'FREE',
      dailyLimit: (json['daily_limit'] as num?)?.toInt() ?? 3,
      totalXp: (json['total_xp'] as num?)?.toInt() ?? 0,
      badge: json['badge'] as String? ?? 'Rookie Hunter',
      streakDays: (json['streak_days'] as num?)?.toInt() ?? 1,
      activeTagFilter: json['active_tag_filter'] as String?,
      templates: templatesList,
      fourPhaseGuide: guideList,
      quests: questList,
    );
  }
}

class SendPermissionResult {
  const SendPermissionResult({
    required this.quest,
    required this.xpEarned,
    required this.newTotalXp,
    required this.newBadge,
    this.whatsappUrl,
  });

  final DailyQuestCardData quest;
  final int xpEarned;
  final int newTotalXp;
  final String newBadge;
  final String? whatsappUrl;

  factory SendPermissionResult.fromJson(Map<String, dynamic> json) {
    return SendPermissionResult(
      quest: DailyQuestCardData.fromJson(
        json['quest'] as Map<String, dynamic>,
      ),
      xpEarned: (json['xp_earned'] as num?)?.toInt() ?? 0,
      newTotalXp: (json['new_total_xp'] as num?)?.toInt() ?? 0,
      newBadge: json['new_badge'] as String? ?? 'Rookie Hunter',
      whatsappUrl: json['whatsapp_url'] as String?,
    );
  }
}

class LogCallResult {
  const LogCallResult({
    required this.quest,
    required this.xpEarned,
    required this.xpBreakdown,
    required this.newTotalXp,
    required this.newBadge,
  });

  final DailyQuestCardData quest;
  final int xpEarned;
  final Map<String, int> xpBreakdown;
  final int newTotalXp;
  final String newBadge;

  factory LogCallResult.fromJson(Map<String, dynamic> json) {
    final rawBreakdown =
        (json['xp_breakdown'] as Map<String, dynamic>?) ?? const {};
    return LogCallResult(
      quest: DailyQuestCardData.fromJson(
        json['quest'] as Map<String, dynamic>,
      ),
      xpEarned: (json['xp_earned'] as num?)?.toInt() ?? 0,
      xpBreakdown: rawBreakdown.map(
        (k, v) => MapEntry(k, (v as num).toInt()),
      ),
      newTotalXp: (json['new_total_xp'] as num?)?.toInt() ?? 0,
      newBadge: json['new_badge'] as String? ?? 'Rookie Hunter',
    );
  }
}

class SimulatedReplyResult {
  const SimulatedReplyResult({
    required this.warmupIntent,
    required this.warmupStatus,
    this.suggestedCallTime,
    this.pushNotification,
  });

  final String? warmupIntent;
  final WarmupQuestStatus warmupStatus;
  final String? suggestedCallTime;
  final Map<String, dynamic>? pushNotification;

  factory SimulatedReplyResult.fromJson(Map<String, dynamic> json) {
    return SimulatedReplyResult(
      warmupIntent: json['warmup_intent'] as String?,
      warmupStatus: WarmupQuestStatus.fromApi(json['warmup_status'] as String?),
      suggestedCallTime: json['suggested_call_time'] as String?,
      pushNotification: json['push_notification'] as Map<String, dynamic>?,
    );
  }
}
