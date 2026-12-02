import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class UserProfileData {
  const UserProfileData({
    required this.id,
    required this.name,
    required this.email,
    required this.isOnline,
    required this.totalXp,
    required this.streakDays,
    required this.badge,
    required this.socialBadges,
    required this.subscriptionTier,
    required this.lookupCredits,
    required this.dailyLookupUsed,
    this.dailyLookupLimit,
    required this.proTrialUsed,
    this.proTrialLimit,
    this.proTrialRemaining,
  });

  final int id;
  final String name;
  final String email;
  final bool isOnline;
  final int totalXp;
  final int streakDays;
  final String badge;
  final List<String> socialBadges;
  final String subscriptionTier;
  final int lookupCredits;
  final int dailyLookupUsed;
  final int? dailyLookupLimit;
  final int proTrialUsed;
  final int? proTrialLimit;
  final int? proTrialRemaining;

  bool get isPro => subscriptionTier.toUpperCase() == 'PRO';

  factory UserProfileData.fromJson(Map<String, dynamic> json) {
    return UserProfileData(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? 'User',
      email: json['email'] as String? ?? '',
      isOnline: json['is_online'] as bool? ?? true,
      totalXp: (json['total_xp'] as num?)?.toInt() ?? 0,
      streakDays: (json['streak_days'] as num?)?.toInt() ?? 1,
      badge: json['badge'] as String? ?? 'Rookie Hunter',
      socialBadges: ((json['social_badges'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      subscriptionTier: json['subscription_tier'] as String? ?? 'FREE',
      lookupCredits: (json['lookup_credits'] as num?)?.toInt() ?? 5,
      dailyLookupUsed: (json['daily_lookup_used'] as num?)?.toInt() ?? 0,
      dailyLookupLimit: (json['daily_lookup_limit'] as num?)?.toInt(),
      proTrialUsed: (json['pro_trial_used'] as num?)?.toInt() ?? 0,
      proTrialLimit: (json['pro_trial_limit'] as num?)?.toInt(),
      proTrialRemaining: (json['pro_trial_remaining'] as num?)?.toInt(),
    );
  }
}

class DirectoryEntryData {
  const DirectoryEntryData({
    required this.id,
    required this.phoneHash,
    required this.phoneDisplay,
    required this.isMasked,
    required this.normalizedName,
    required this.aggregatedTags,
    this.inferredIndustry,
    this.city,
    required this.contributorCount,
    required this.canAddToOutreach,
  });

  final int id;
  final String phoneHash;
  final String phoneDisplay;
  final bool isMasked;
  final String normalizedName;
  final List<String> aggregatedTags;
  final String? inferredIndustry;
  final String? city;
  final int contributorCount;
  final bool canAddToOutreach;

  factory DirectoryEntryData.fromJson(Map<String, dynamic> json) {
    return DirectoryEntryData(
      id: (json['id'] as num).toInt(),
      phoneHash: json['phone_hash'] as String? ?? '',
      phoneDisplay: json['phone_display'] as String? ?? '',
      isMasked: json['is_masked'] as bool? ?? true,
      normalizedName: json['normalized_name'] as String? ?? '',
      aggregatedTags:
          ((json['aggregated_tags'] as List<dynamic>?) ?? const [])
              .map((e) => e.toString())
              .toList(),
      inferredIndustry: json['inferred_industry'] as String?,
      city: json['city'] as String?,
      contributorCount: (json['contributor_count'] as num?)?.toInt() ?? 1,
      canAddToOutreach: json['can_add_to_outreach'] as bool? ?? false,
    );
  }
}

class DirectorySearchResultData {
  const DirectorySearchResultData({
    required this.query,
    required this.subscriptionTier,
    required this.lookupCredits,
    required this.dailyLookupUsed,
    this.dailyLookupLimit,
    required this.results,
  });

  final String query;
  final String subscriptionTier;
  final int lookupCredits;
  final int dailyLookupUsed;
  final int? dailyLookupLimit;
  final List<DirectoryEntryData> results;

  factory DirectorySearchResultData.fromJson(Map<String, dynamic> json) {
    return DirectorySearchResultData(
      query: json['query'] as String? ?? '',
      subscriptionTier: json['subscription_tier'] as String? ?? 'FREE',
      lookupCredits: (json['lookup_credits'] as num?)?.toInt() ?? 0,
      dailyLookupUsed: (json['daily_lookup_used'] as num?)?.toInt() ?? 0,
      dailyLookupLimit: (json['daily_lookup_limit'] as num?)?.toInt(),
      results: ((json['results'] as List<dynamic>?) ?? const [])
          .map((e) => DirectoryEntryData.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class LeadSummaryData {
  const LeadSummaryData({
    required this.id,
    required this.picName,
    this.picRole,
    this.companyName,
    this.whatsapp,
    required this.preferredChannel,
    required this.stage,
  });

  final int id;
  final String picName;
  final String? picRole;
  final String? companyName;
  final String? whatsapp;
  final String preferredChannel;
  final String stage;

  factory LeadSummaryData.fromJson(Map<String, dynamic> json) {
    return LeadSummaryData(
      id: (json['id'] as num).toInt(),
      picName: json['pic_name'] as String? ?? 'Kontak',
      picRole: json['pic_role'] as String?,
      companyName: json['company_name'] as String?,
      whatsapp: json['whatsapp'] as String?,
      preferredChannel: json['preferred_channel'] as String? ?? 'whatsapp',
      stage: json['stage'] as String? ?? 'NEW',
    );
  }
}

class OutreachDraftItem {
  const OutreachDraftItem({
    required this.angle,
    this.subject,
    required this.message,
  });

  final String angle;
  final String? subject;
  final String message;

  factory OutreachDraftItem.fromJson(Map<String, dynamic> json) {
    return OutreachDraftItem(
      angle: json['angle'] as String? ?? '',
      subject: json['subject'] as String?,
      message: json['message'] as String? ?? '',
    );
  }
}

class AppointmentItem {
  const AppointmentItem({
    required this.id,
    required this.leadId,
    required this.meetingType,
    required this.scheduledTime,
    required this.meetingLinkOrLocation,
    required this.status,
  });

  final int id;
  final int leadId;
  final String meetingType;
  final String scheduledTime;
  final String meetingLinkOrLocation;
  final String status;

  factory AppointmentItem.fromJson(Map<String, dynamic> json) {
    return AppointmentItem(
      id: (json['id'] as num).toInt(),
      leadId: (json['lead_id'] as num).toInt(),
      meetingType: json['meeting_type'] as String? ?? 'ONLINE_MEET',
      scheduledTime: json['scheduled_time'] as String? ?? '',
      meetingLinkOrLocation: json['meeting_link_or_location'] as String? ?? '',
      status: json['status'] as String? ?? 'CONFIRMED',
    );
  }
}

class InboxMessageItem {
  const InboxMessageItem({
    required this.direction,
    required this.channel,
    required this.content,
    required this.isAiGenerated,
  });

  final String direction;
  final String channel;
  final String content;
  final bool isAiGenerated;
}

abstract class CrmApiService {
  Future<UserProfileData> fetchProfile(int salesId);

  Future<UserProfileData> switchSubscription(int salesId, {String? tier});

  Future<UserProfileData> toggleOnline(int salesId);

  Future<DirectorySearchResultData> searchDirectory({
    required String query,
    required int salesId,
    bool consumeCredit = true,
  });

  Future<Map<String, dynamic>> mineAndSyncContact({
    required int salesId,
    required String rawName,
    required String phone,
    String? profession,
    String? companyName,
    String? industry,
    String? city,
  });

  Future<void> addDirectoryProfileToOutreach({
    required int profileId,
    required int salesId,
  });

  Future<List<LeadSummaryData>> fetchLeads(int salesId);

  Future<List<OutreachDraftItem>> generateOutreach({
    required int leadId,
    required String channel,
  });

  Future<Map<String, dynamic>> sendIncomingWebhookMessage({
    required int leadId,
    required String channel,
    required String message,
  });

  Future<List<AppointmentItem>> fetchAppointments(int salesId);
}

class DioCrmApiService implements CrmApiService {
  DioCrmApiService({
    Dio? dio,
    String baseUrl = 'http://localhost:8000',
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl,
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 8),
              ),
            );

  final Dio _dio;

  @override
  Future<UserProfileData> fetchProfile(int salesId) async {
    final res = await _dio.get<Map<String, dynamic>>('/sales/$salesId');
    return UserProfileData.fromJson(res.data!);
  }

  @override
  Future<UserProfileData> switchSubscription(
    int salesId, {
    String? tier,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/sales/$salesId/subscription',
      data: tier != null ? {'subscription_tier': tier} : null,
    );
    return UserProfileData.fromJson(res.data!);
  }

  @override
  Future<UserProfileData> toggleOnline(int salesId) async {
    await _dio.post<Map<String, dynamic>>('/sales/$salesId/toggle-online');
    return fetchProfile(salesId);
  }

  @override
  Future<DirectorySearchResultData> searchDirectory({
    required String query,
    required int salesId,
    bool consumeCredit = true,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/directory/search',
      queryParameters: {
        'query': query,
        'sales_id': salesId,
        'consume_credit': consumeCredit,
      },
    );
    return DirectorySearchResultData.fromJson(res.data!);
  }

  @override
  Future<Map<String, dynamic>> mineAndSyncContact({
    required int salesId,
    required String rawName,
    required String phone,
    String? profession,
    String? companyName,
    String? industry,
    String? city,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/contacts/mine-and-sync',
      data: {
        'sales_id': salesId,
        'contacts': [
          {
            'raw_name': rawName,
            'phone': phone,
            'profession': profession,
            'company_name': companyName,
            'industry': industry,
            'city': city,
          },
        ],
      },
    );
    return res.data!;
  }

  @override
  Future<void> addDirectoryProfileToOutreach({
    required int profileId,
    required int salesId,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/directory/$profileId/add-to-outreach',
      data: {'sales_id': salesId},
    );
  }

  @override
  Future<List<LeadSummaryData>> fetchLeads(int salesId) async {
    final res = await _dio.get<List<dynamic>>(
      '/leads',
      queryParameters: {'sales_id': salesId},
    );
    return (res.data ?? const [])
        .map((e) => LeadSummaryData.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<OutreachDraftItem>> generateOutreach({
    required int leadId,
    required String channel,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/leads/$leadId/generate-outreach',
      data: {'channel': channel},
    );
    final variations = (res.data?['variations'] as List<dynamic>?) ?? const [];
    return variations
        .map((e) => OutreachDraftItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Map<String, dynamic>> sendIncomingWebhookMessage({
    required int leadId,
    required String channel,
    required String message,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/webhook/incoming-message',
      data: {
        'lead_id': leadId,
        'channel': channel,
        'message': message,
      },
    );
    return res.data!;
  }

  @override
  Future<List<AppointmentItem>> fetchAppointments(int salesId) async {
    final res = await _dio.get<List<dynamic>>(
      '/appointments',
      queryParameters: {'sales_id': salesId},
    );
    return (res.data ?? const [])
        .map((e) => AppointmentItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

class CrmAppProvider extends ChangeNotifier {
  CrmAppProvider({
    CrmApiService? apiService,
    this.salesId = 1,
  }) : _apiService = apiService ?? DioCrmApiService();

  final CrmApiService _apiService;
  final int salesId;

  UserProfileData? _profile;
  DirectorySearchResultData? _directoryResult;
  List<LeadSummaryData> _leads = [];
  List<OutreachDraftItem> _outreachDrafts = [];
  List<AppointmentItem> _appointments = [];
  final List<InboxMessageItem> _inboxMessages = [];
  bool _isLoading = false;
  String? _statusMessage;
  bool _paywallTriggered = false;

  UserProfileData? get profile => _profile;
  DirectorySearchResultData? get directoryResult => _directoryResult;
  List<LeadSummaryData> get leads => _leads;
  List<OutreachDraftItem> get outreachDrafts => _outreachDrafts;
  List<AppointmentItem> get appointments => _appointments;
  List<InboxMessageItem> get inboxMessages => List.unmodifiable(_inboxMessages);
  bool get isLoading => _isLoading;
  String? get statusMessage => _statusMessage;
  bool get paywallTriggered => _paywallTriggered;

  String _extractErrorMessage(Object error) {
    if (error is DioException) {
      final statusCode = error.response?.statusCode;
      final detail = error.response?.data is Map<String, dynamic>
          ? (error.response!.data as Map<String, dynamic>)['detail']?.toString()
          : null;
      if (statusCode == 402) {
        _paywallTriggered = true;
        return detail ?? 'Upgrade ke Pro Tier untuk melanjutkan fitur ini.';
      }
      return detail ?? error.message ?? error.toString();
    }
    return error.toString();
  }

  Future<void> loadAll() async {
    _isLoading = true;
    _paywallTriggered = false;
    _statusMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _apiService.fetchProfile(salesId),
        _apiService.searchDirectory(
          query: '',
          salesId: salesId,
          consumeCredit: false,
        ),
        _apiService.fetchLeads(salesId),
        _apiService.fetchAppointments(salesId),
      ]);
      _profile = results[0] as UserProfileData;
      _directoryResult = results[1] as DirectorySearchResultData;
      _leads = results[2] as List<LeadSummaryData>;
      _appointments = results[3] as List<AppointmentItem>;
    } catch (e) {
      _statusMessage = _extractErrorMessage(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> switchTier({String? tier}) async {
    _isLoading = true;
    _paywallTriggered = false;
    _statusMessage = null;
    notifyListeners();
    try {
      _profile = await _apiService.switchSubscription(salesId, tier: tier);
      _directoryResult = await _apiService.searchDirectory(
        query: _directoryResult?.query ?? '',
        salesId: salesId,
        consumeCredit: false,
      );
    } catch (e) {
      _statusMessage = _extractErrorMessage(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchDirectory(String query) async {
    _isLoading = true;
    _paywallTriggered = false;
    _statusMessage = null;
    notifyListeners();
    try {
      _directoryResult = await _apiService.searchDirectory(
        query: query,
        salesId: salesId,
        consumeCredit: query.trim().isNotEmpty,
      );
      _profile = await _apiService.fetchProfile(salesId);
    } catch (e) {
      _statusMessage = _extractErrorMessage(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> mineAndEnrichContact({
    required String rawName,
    required String phone,
    String? profession,
    String? companyName,
    String? industry,
    String? city,
  }) async {
    _isLoading = true;
    _statusMessage = null;
    notifyListeners();
    try {
      final res = await _apiService.mineAndSyncContact(
        salesId: salesId,
        rawName: rawName,
        phone: phone,
        profession: profession,
        companyName: companyName,
        industry: industry,
        city: city,
      );
      _profile = await _apiService.fetchProfile(salesId);
      _directoryResult = await _apiService.searchDirectory(
        query: _directoryResult?.query ?? '',
        salesId: salesId,
        consumeCredit: false,
      );
      _leads = await _apiService.fetchLeads(salesId);
      return res;
    } catch (e) {
      _statusMessage = _extractErrorMessage(e);
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addDirectoryToOutreach(int profileId) async {
    _paywallTriggered = false;
    _statusMessage = null;
    try {
      await _apiService.addDirectoryProfileToOutreach(
        profileId: profileId,
        salesId: salesId,
      );
      _leads = await _apiService.fetchLeads(salesId);
      notifyListeners();
      return true;
    } catch (e) {
      _statusMessage = _extractErrorMessage(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> generateOutreachDrafts({
    required int leadId,
    required String channel,
  }) async {
    _isLoading = true;
    _paywallTriggered = false;
    _statusMessage = null;
    notifyListeners();
    try {
      _outreachDrafts = await _apiService.generateOutreach(
        leadId: leadId,
        channel: channel,
      );
      _profile = await _apiService.fetchProfile(salesId);
      return true;
    } catch (e) {
      _statusMessage = _extractErrorMessage(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleOfflineAutoReply() async {
    _isLoading = true;
    _statusMessage = null;
    notifyListeners();
    try {
      _profile = await _apiService.toggleOnline(salesId);
    } catch (e) {
      _statusMessage = _extractErrorMessage(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> simulateProInboxMessage({
    required int leadId,
    required String channel,
    required String message,
  }) async {
    _isLoading = true;
    _paywallTriggered = false;
    _statusMessage = null;
    notifyListeners();
    try {
      final res = await _apiService.sendIncomingWebhookMessage(
        leadId: leadId,
        channel: channel,
        message: message,
      );
      _inboxMessages.insert(
        0,
        InboxMessageItem(
          direction: 'INBOUND',
          channel: channel,
          content: message,
          isAiGenerated: false,
        ),
      );
      final outbound = res['outbound_message'] as Map<String, dynamic>?;
      if (outbound != null) {
        _inboxMessages.insert(
          0,
          InboxMessageItem(
            direction: 'OUTBOUND',
            channel: channel,
            content: outbound['content'] as String? ?? '',
            isAiGenerated: outbound['is_ai_generated'] as bool? ?? true,
          ),
        );
      }
      _appointments = await _apiService.fetchAppointments(salesId);
      _profile = await _apiService.fetchProfile(salesId);
      return true;
    } catch (e) {
      _statusMessage = _extractErrorMessage(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
