import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/notification_service.dart';
import 'warmup_models.dart';

typedef ExternalUriLauncher = Future<bool> Function(Uri uri);

Future<bool> defaultExternalUriLauncher(Uri uri) async {
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Abstract service contract enabling clean API calls and widget test fakes.
abstract class WarmupApiService {
  Future<DailyQuestDashboard> fetchDailyQuest({int salesId = 1, String? tag});

  Future<SendPermissionResult> sendPermission({
    required int questId,
    required String templateId,
    required String message,
  });

  Future<LogCallResult> logCall({
    required int questId,
    required List<String> completedPhases,
    String? lifeBusinessUpdate,
  });

  Future<void> registerDeviceToken({
    required int salesId,
    required String fcmDeviceToken,
  });

  Future<SimulatedReplyResult> simulateIncomingPermissionReply({
    required int leadId,
    required String message,
  });
}

class DioWarmupApiService implements WarmupApiService {
  DioWarmupApiService({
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
  Future<DailyQuestDashboard> fetchDailyQuest({
    int salesId = 1,
    String? tag,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/warmup/daily-quest',
      queryParameters: {
        'sales_id': salesId,
        if (tag != null && tag.trim().isNotEmpty) 'tag': tag.trim(),
      },
    );
    return DailyQuestDashboard.fromJson(response.data!);
  }

  @override
  Future<SendPermissionResult> sendPermission({
    required int questId,
    required String templateId,
    required String message,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/warmup/send-permission',
      data: {
        'quest_id': questId,
        'template_id': templateId,
        'message': message,
      },
    );
    return SendPermissionResult.fromJson(response.data!);
  }

  @override
  Future<LogCallResult> logCall({
    required int questId,
    required List<String> completedPhases,
    String? lifeBusinessUpdate,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/warmup/log-call',
      data: {
        'quest_id': questId,
        'completed_phases': completedPhases,
        'life_business_update': lifeBusinessUpdate,
      },
    );
    return LogCallResult.fromJson(response.data!);
  }

  @override
  Future<void> registerDeviceToken({
    required int salesId,
    required String fcmDeviceToken,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/sales/$salesId/register-device',
      data: {'fcm_device_token': fcmDeviceToken},
    );
  }

  @override
  Future<SimulatedReplyResult> simulateIncomingPermissionReply({
    required int leadId,
    required String message,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/webhook/incoming-message',
      data: {
        'lead_id': leadId,
        'channel': 'whatsapp',
        'message': message,
      },
    );
    return SimulatedReplyResult.fromJson(response.data!);
  }
}

class WarmupQuestProvider extends ChangeNotifier {
  WarmupQuestProvider({
    WarmupApiService? apiService,
    ExternalUriLauncher? uriLauncher,
    NotificationService? notificationService,
    this.salesId = 1,
  })  : _apiService = apiService ?? DioWarmupApiService(),
        _uriLauncher = uriLauncher ?? defaultExternalUriLauncher,
        _notificationService = notificationService ?? NotificationService();

  final WarmupApiService _apiService;
  final ExternalUriLauncher _uriLauncher;
  final NotificationService _notificationService;
  final int salesId;

  DailyQuestDashboard? _dashboard;
  bool _isLoading = false;
  String? _errorMessage;
  final Set<int> _busyQuestIds = <int>{};
  int? _highlightedQuestId;
  int? _pendingModalQuestId;
  bool _notificationsInitialized = false;

  DailyQuestDashboard? get dashboard => _dashboard;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  int? get highlightedQuestId => _highlightedQuestId;
  int? get pendingModalQuestId => _pendingModalQuestId;
  String? get registeredDeviceToken => _notificationService.registeredToken;

  bool isQuestBusy(int questId) => _busyQuestIds.contains(questId);

  Future<void> initNotifications({
    void Function(PermissionReplyNotification payload)? onNavigateToQuest,
  }) async {
    if (_notificationsInitialized) return;
    _notificationsInitialized = true;

    await _notificationService.initialize(
      salesId: salesId,
      registerDeviceToken: (token) => _apiService.registerDeviceToken(
        salesId: salesId,
        fcmDeviceToken: token,
      ),
      onDeepLink: (payload) {
        onNavigateToQuest?.call(payload);
        handlePermissionReplyDeepLink(payload);
      },
    );
  }

  Future<void> loadDailyQuest({String? tag}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _dashboard = await _apiService.fetchDailyQuest(
        salesId: salesId,
        tag: tag,
      );
    } catch (e) {
      _errorMessage = 'Gagal memuat Sapa Hari Ini: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearPendingModal() {
    if (_pendingModalQuestId != null) {
      _pendingModalQuestId = null;
      notifyListeners();
    }
  }

  Future<void> handlePermissionReplyDeepLink(
    PermissionReplyNotification payload,
  ) async {
    _highlightedQuestId = payload.questId;
    _pendingModalQuestId = payload.questId;

    if (_dashboard != null) {
      final idx =
          _dashboard!.quests.indexWhere((q) => q.questId == payload.questId);
      if (idx != -1) {
        final existing = _dashboard!.quests[idx];
        final updated = existing.copyWith(
          status: WarmupQuestStatus.readyToCall,
          suggestedCallTime:
              payload.suggestedCallTime ?? existing.suggestedCallTime,
        );
        _replaceCard(
          updated,
          newTotalXp: _dashboard!.totalXp,
          newBadge: _dashboard!.badge,
        );
      }
    }
    notifyListeners();
  }

  /// Step 1: Launch WhatsApp with pre-filled permission text and mark PERMISSION_SENT (+10 XP).
  Future<SendPermissionResult?> sendWaPermission({
    required DailyQuestCardData card,
    required String templateId,
    required String message,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return null;

    _busyQuestIds.add(card.questId);
    notifyListeners();

    try {
      final result = await _apiService.sendPermission(
        questId: card.questId,
        templateId: templateId,
        message: trimmed,
      );

      final uri = result.whatsappUrl != null
          ? Uri.parse(result.whatsappUrl!)
          : card.buildWhatsAppPermissionUri(trimmed);
      await _uriLauncher(uri);

      _replaceCard(
        result.quest,
        newTotalXp: result.newTotalXp,
        newBadge: result.newBadge,
      );
      return result;
    } catch (e) {
      _errorMessage = 'Gagal mengirim WA Permisi: $e';
      notifyListeners();
      return null;
    } finally {
      _busyQuestIds.remove(card.questId);
      notifyListeners();
    }
  }

  /// Simulates prospect replying to WA permission message and triggers push + deep link.
  Future<SimulatedReplyResult?> simulateProspectPermissionReply({
    required DailyQuestCardData card,
    String replyMessage = 'Boleh, siap telpon aja jam 2 ya',
  }) async {
    _busyQuestIds.add(card.questId);
    notifyListeners();

    try {
      final result = await _apiService.simulateIncomingPermissionReply(
        leadId: card.leadId,
        message: replyMessage,
      );

      final updated = card.copyWith(
        status: result.warmupStatus,
        suggestedCallTime: result.suggestedCallTime,
        lastPermissionReply: replyMessage,
      );
      if (_dashboard != null) {
        _replaceCard(
          updated,
          newTotalXp: _dashboard!.totalXp,
          newBadge: _dashboard!.badge,
        );
      }

      if (result.warmupStatus == WarmupQuestStatus.readyToCall) {
        final notifPayload = PermissionReplyNotification(
          questId: card.questId,
          leadId: card.leadId,
          picName: card.picName,
          suggestedCallTime: result.suggestedCallTime,
        );
        final timeInfo = result.suggestedCallTime != null
            ? ' (Saran jam: ${result.suggestedCallTime})'
            : '';
        await _notificationService.showLocalPermissionNotification(
          title: 'IZIN TELEPON DITERIMA',
          body: '${card.picName} membalas WA permisi$timeInfo.',
          payload: notifPayload,
        );
        await handlePermissionReplyDeepLink(notifPayload);
      }

      return result;
    } catch (e) {
      _errorMessage = 'Gagal mensimulasikan balasan prospek: $e';
      notifyListeners();
      return null;
    } finally {
      _busyQuestIds.remove(card.questId);
      notifyListeners();
    }
  }

  Future<bool> launchPhoneDialer(DailyQuestCardData card) async {
    final telUri = card.buildTelUri();
    if (telUri == null) return false;
    return _uriLauncher(telUri);
  }

  Future<bool> launchWaCall(DailyQuestCardData card) async {
    final waUri = card.buildWaCallUri();
    if (waUri == null) return false;
    return _uriLauncher(waUri);
  }

  /// Step 2: Log completed call (+30 XP) + life/business update (+20 XP).
  Future<LogCallResult?> completeCallQuest({
    required DailyQuestCardData card,
    required List<String> completedPhases,
    String? lifeBusinessUpdate,
  }) async {
    _busyQuestIds.add(card.questId);
    notifyListeners();

    try {
      final result = await _apiService.logCall(
        questId: card.questId,
        completedPhases: completedPhases,
        lifeBusinessUpdate: lifeBusinessUpdate,
      );
      if (_highlightedQuestId == card.questId) {
        _highlightedQuestId = null;
      }
      _replaceCard(
        result.quest,
        newTotalXp: result.newTotalXp,
        newBadge: result.newBadge,
      );
      return result;
    } catch (e) {
      _errorMessage = 'Gagal mencatat hasil telepon: $e';
      notifyListeners();
      return null;
    } finally {
      _busyQuestIds.remove(card.questId);
      notifyListeners();
    }
  }

  void _replaceCard(
    DailyQuestCardData updatedCard, {
    required int newTotalXp,
    required String newBadge,
  }) {
    final current = _dashboard;
    if (current == null) return;
    final updatedList = current.quests
        .map((q) => q.questId == updatedCard.questId ? updatedCard : q)
        .toList();
    _dashboard = current.copyWith(
      totalXp: newTotalXp,
      badge: newBadge,
      quests: updatedList,
    );
  }
}
