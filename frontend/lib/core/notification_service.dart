import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class PermissionReplyNotification {
  const PermissionReplyNotification({
    required this.questId,
    required this.leadId,
    this.picName,
    this.suggestedCallTime,
    this.badge = 'IZIN TELEPON DITERIMA',
  });

  final int questId;
  final int leadId;
  final String? picName;
  final String? suggestedCallTime;
  final String badge;

  factory PermissionReplyNotification.fromData(Map<String, dynamic> data) {
    final questId = int.tryParse(data['quest_id']?.toString() ?? '') ?? 0;
    final leadId = int.tryParse(data['lead_id']?.toString() ?? '') ?? 0;
    final suggested = data['suggested_call_time']?.toString();
    return PermissionReplyNotification(
      questId: questId,
      leadId: leadId,
      picName: data['pic_name']?.toString(),
      suggestedCallTime:
          (suggested != null && suggested.isNotEmpty) ? suggested : null,
      badge: data['badge']?.toString() ?? 'IZIN TELEPON DITERIMA',
    );
  }

  Map<String, dynamic> toPayloadMap() => {
        'screen': 'daily_call_quest',
        'quest_id': questId,
        'lead_id': leadId,
        'pic_name': picName ?? '',
        'suggested_call_time': suggestedCallTime ?? '',
        'badge': badge,
      };
}

typedef DeviceTokenRegistrar = Future<void> Function(String token);
typedef DeepLinkCallback = void Function(PermissionReplyNotification payload);

/// Coordinates Firebase Cloud Messaging, Local Notifications, and deep linking.
class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? localNotifications,
    this._enablePlatformPlugins = true,
  }) : _localNotifications =
            localNotifications ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _localNotifications;
  final bool _enablePlatformPlugins;

  String? _registeredToken;
  DeepLinkCallback? _onDeepLink;
  bool _initialized = false;

  String? get registeredToken => _registeredToken;

  Future<void> initialize({
    required int salesId,
    required DeviceTokenRegistrar registerDeviceToken,
    required DeepLinkCallback onDeepLink,
  }) async {
    _onDeepLink = onDeepLink;
    if (_initialized) return;
    _initialized = true;

    if (!_enablePlatformPlugins) {
      final fallbackToken = 'mock-fcm-device-sales-$salesId';
      _registeredToken = fallbackToken;
      await registerDeviceToken(fallbackToken);
      return;
    }

    await _initLocalNotifications();

    String? fcmToken;
    try {
      await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      messaging.onRegistered.listen((newToken) async {
        _registeredToken = newToken;
        try {
          await registerDeviceToken(newToken);
        } catch (e) {
          debugPrint('Gagal memperbarui token perangkat: $e');
        }
      });

      final tokenFuture = messaging.onRegistered.first.timeout(
        const Duration(seconds: 3),
        onTimeout: () => '',
      );
      await messaging.register();
      final candidateToken = await tokenFuture;
      if (candidateToken.isNotEmpty) {
        fcmToken = candidateToken;
      }

      FirebaseMessaging.onMessage.listen(_handleForegroundFcmMessage);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteMessageTap);

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        _handleRemoteMessageTap(initialMessage);
      }
    } catch (e) {
      // Fallback when Firebase config (google-services.json / FirebaseOptions) is absent locally.
      debugPrint('Firebase Messaging mode simulasi lokal aktif: $e');
    }

    final tokenToRegister =
        (fcmToken != null && fcmToken.isNotEmpty)
            ? fcmToken
            : 'mock-fcm-device-sales-$salesId';
    _registeredToken = tokenToRegister;

    try {
      await registerDeviceToken(tokenToRegister);
    } catch (e) {
      debugPrint('Registrasi token FCM ke backend gagal: $e');
    }
  }

  Future<void> _initLocalNotifications() async {
    try {
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings();
      const webSettings = WebInitializationSettings();
      const linuxSettings = LinuxInitializationSettings(
        defaultActionName: 'Buka Panduan Telepon',
      );
      const windowsSettings = WindowsInitializationSettings(
        appName: 'AI Gamified Sales CRM',
        appUserModelId: 'com.omnipulse.salescrm',
        guid: '8f1b2427-8b8a-4e28-9f1b-6d323e4f9a10',
      );

      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
        linux: linuxSettings,
        windows: windowsSettings,
        web: webSettings,
      );

      await _localNotifications.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          final payloadStr = response.payload;
          if (payloadStr == null || payloadStr.isEmpty) return;
          try {
            final decoded = jsonDecode(payloadStr) as Map<String, dynamic>;
            final parsed = PermissionReplyNotification.fromData(decoded);
            if (parsed.questId > 0) {
              _onDeepLink?.call(parsed);
            }
          } catch (_) {}
        },
      );

      final launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload;
      if ((launchDetails?.didNotificationLaunchApp ?? false) &&
          launchPayload != null &&
          launchPayload.isNotEmpty) {
        try {
          final decoded = jsonDecode(launchPayload) as Map<String, dynamic>;
          final parsed = PermissionReplyNotification.fromData(decoded);
          if (parsed.questId > 0) {
            _onDeepLink?.call(parsed);
          }
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('Inisialisasi local notification dilewati: $e');
    }
  }

  Future<void> _handleForegroundFcmMessage(RemoteMessage message) async {
    final data = message.data;
    final parsed = PermissionReplyNotification.fromData(data);
    final title =
        message.notification?.title ?? 'IZIN TELEPON DITERIMA';
    final body = message.notification?.body ??
        '${parsed.picName ?? 'Prospek'} mengizinkan telepon!';
    await showLocalPermissionNotification(
      title: title,
      body: body,
      payload: parsed,
    );
  }

  void _handleRemoteMessageTap(RemoteMessage message) {
    final parsed = PermissionReplyNotification.fromData(message.data);
    if (parsed.questId > 0) {
      _onDeepLink?.call(parsed);
    }
  }

  Future<void> showLocalPermissionNotification({
    required String title,
    required String body,
    required PermissionReplyNotification payload,
  }) async {
    if (!_enablePlatformPlugins) return;
    try {
      const androidDetails = AndroidNotificationDetails(
        'warmup_permission_alerts',
        'Izin Telepon Warm-Up',
        channelDescription:
            'Notifikasi prioritas tinggi saat prospek menyetujui izin telepon.',
        importance: Importance.max,
        priority: Priority.high,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
      );

      await _localNotifications.show(
        id: payload.questId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: jsonEncode(payload.toPayloadMap()),
      );
    } catch (e) {
      debugPrint('Local notification show skipped: $e');
    }
  }

  /// Helper used both on notification tap and on in-app simulation tests.
  void dispatchDeepLink(PermissionReplyNotification payload) {
    _onDeepLink?.call(payload);
  }
}
