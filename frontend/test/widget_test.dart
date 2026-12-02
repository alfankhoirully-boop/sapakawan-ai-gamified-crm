import 'package:ai_sales_crm_frontend/core/notification_service.dart';
import 'package:ai_sales_crm_frontend/features/warmup/daily_call_quest_screen.dart';
import 'package:ai_sales_crm_frontend/features/warmup/warmup_models.dart';
import 'package:ai_sales_crm_frontend/features/warmup/warmup_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class FakeWarmupApiService implements WarmupApiService {
  int _totalXp = 620;
  String? registeredToken;
  final List<DailyQuestCardData> _cards = List.generate(5, (i) {
    final idx = i + 1;
    return DailyQuestCardData(
      questId: idx,
      leadId: idx,
      salesId: 1,
      status: WarmupQuestStatus.readyToAsk,
      picName: 'Pak Budi $idx',
      picRole: 'Purchasing',
      companyName: 'PT Maju $idx',
      whatsapp: '08123456789$idx',
      whatsappInternational: '628123456789$idx',
      sapaan: 'Pak',
      namaPicShort: 'Budi $idx',
      konteks: 'PT Maju $idx',
      renderedTemplates: {
        'kontak_lama': 'Permisi Pak Budi $idx, bukan mau jualan...',
        'kenalan_event': 'Halo Pak Budi $idx, kenalan di event...',
        'kontak_sibuk': 'Mohon maaf mengganggu Pak Budi $idx...',
        'business_owner': 'Selamat siang Pak Budi $idx, sesama owner...',
      },
    );
  });

  @override
  Future<DailyQuestDashboard> fetchDailyQuest({int salesId = 1}) async {
    return DailyQuestDashboard(
      salesId: 1,
      salesName: 'Alfan',
      totalXp: _totalXp,
      badge: 'Pipeline Builder',
      streakDays: 7,
      templates: const [
        PermissionTemplate(
          id: 'kontak_lama',
          label: 'Kontak Lama',
          description: 'Kenalan lama',
          template: '',
        ),
        PermissionTemplate(
          id: 'kenalan_event',
          label: 'Kenalan Event',
          description: 'Kenalan event',
          template: '',
        ),
        PermissionTemplate(
          id: 'kontak_sibuk',
          label: 'Kontak Sibuk',
          description: 'Kontak sibuk',
          template: '',
        ),
        PermissionTemplate(
          id: 'business_owner',
          label: 'Sesama Business Owner',
          description: 'Business owner',
          template: '',
        ),
      ],
      fourPhaseGuide: const [
        CallPhaseGuide(
          id: 'phase_1',
          title: '1. Pembukaan & Apresiasi Waktu',
          prompt: 'Apresiasi waktu',
        ),
        CallPhaseGuide(
          id: 'phase_2',
          title: '2. Kabar Pribadi & Kesehatan',
          prompt: 'Tanya kabar',
        ),
        CallPhaseGuide(
          id: 'phase_3',
          title: '3. Kabar Usaha & Dinamika Industri',
          prompt: 'Dengarkan cerita usaha',
        ),
        CallPhaseGuide(
          id: 'phase_4',
          title: '4. Dukungan Ringan & Penutup Hangat',
          prompt: 'Tutup hangat',
        ),
      ],
      quests: List<DailyQuestCardData>.from(_cards),
    );
  }

  @override
  Future<SendPermissionResult> sendPermission({
    required int questId,
    required String templateId,
    required String message,
  }) async {
    _totalXp += 10;
    final idx = _cards.indexWhere((c) => c.questId == questId);
    final updated = _cards[idx].copyWith(
      status: WarmupQuestStatus.permissionSent,
      permissionTemplateId: templateId,
      permissionMessageSent: message,
      xpEarned: _cards[idx].xpEarned + 10,
    );
    _cards[idx] = updated;
    return SendPermissionResult(
      quest: updated,
      xpEarned: 10,
      newTotalXp: _totalXp,
      newBadge: 'Pipeline Builder',
      whatsappUrl: updated.buildWhatsAppPermissionUri(message).toString(),
    );
  }

  @override
  Future<LogCallResult> logCall({
    required int questId,
    required List<String> completedPhases,
    String? lifeBusinessUpdate,
  }) async {
    final bonus = (lifeBusinessUpdate ?? '').trim().isNotEmpty ? 20 : 0;
    final earned = 30 + bonus;
    _totalXp += earned;
    final idx = _cards.indexWhere((c) => c.questId == questId);
    final updated = _cards[idx].copyWith(
      status: WarmupQuestStatus.callCompleted,
      completedPhases: completedPhases,
      lifeBusinessUpdate: lifeBusinessUpdate,
      xpEarned: _cards[idx].xpEarned + earned,
    );
    _cards[idx] = updated;
    return LogCallResult(
      quest: updated,
      xpEarned: earned,
      xpBreakdown: {
        'call_completed': 30,
        if (bonus > 0) 'life_business_update': 20,
      },
      newTotalXp: _totalXp,
      newBadge: 'Pipeline Builder',
    );
  }

  @override
  Future<void> registerDeviceToken({
    required int salesId,
    required String fcmDeviceToken,
  }) async {
    registeredToken = fcmDeviceToken;
  }

  @override
  Future<SimulatedReplyResult> simulateIncomingPermissionReply({
    required int leadId,
    required String message,
  }) async {
    final idx = _cards.indexWhere((c) => c.leadId == leadId);
    if (idx != -1) {
      _cards[idx] = _cards[idx].copyWith(
        status: WarmupQuestStatus.readyToCall,
        suggestedCallTime: '14:00',
        lastPermissionReply: message,
      );
    }
    return const SimulatedReplyResult(
      warmupIntent: 'PERMISSION_GRANTED',
      warmupStatus: WarmupQuestStatus.readyToCall,
      suggestedCallTime: '14:00',
      pushNotification: {
        'sent': true,
        'mode': 'mock',
        'priority': 'high',
      },
    );
  }
}

void main() {
  testWidgets(
      'DailyCallQuestScreen registers FCM token, handles simulated reply notification, blinking badge, and 4-phase modal',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final launchedUris = <Uri>[];
    final fakeApi = FakeWarmupApiService();
    final notificationService =
        NotificationService(enablePlatformPlugins: false);

    await tester.pumpWidget(
      ChangeNotifierProvider<WarmupQuestProvider>(
        create: (_) => WarmupQuestProvider(
          apiService: fakeApi,
          notificationService: notificationService,
          uriLauncher: (uri) async {
            launchedUris.add(uri);
            return true;
          },
        ),
        child: const MaterialApp(home: DailyCallQuestScreen()),
      ),
    );

    await tester.pumpAndSettle();

    // Device token registered automatically on startup
    expect(fakeApi.registeredToken, 'mock-fcm-device-sales-1');

    // Step 2 is initially locked
    expect(find.text('Daily Humanized Call Quest'), findsOneWidget);
    expect(find.text('Pak Budi 1'), findsOneWidget);
    expect(find.textContaining('Terkunci: Selesaikan Langkah 1'), findsWidgets);

    // Step 1: Send WA Permisi (+10 XP)
    await tester.tap(find.text('Kirim WA Permisi Telepon (+10 XP)').first);
    await tester.pumpAndSettle();

    expect(launchedUris.length, 1);
    expect(launchedUris.first.host, 'wa.me');

    // Simulation button appears once PERMISSION_SENT
    final simulateBtn = find.text('Simulasikan Prospek Balas WA Permisi');
    expect(simulateBtn, findsOneWidget);
    await tester.ensureVisible(simulateBtn);
    await tester.tap(simulateBtn);

    // Pump frames without pumpAndSettle because _BlinkingPermissionBadge repeats continuously
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    // Blinking badge & deep-link modal opened automatically
    expect(find.textContaining('IZIN TELEPON DITERIMA'), findsWidgets);
    expect(find.text('Panduan 4 Fase Pertanyaan Telepon'), findsOneWidget);

    // Tap tel: button inside modal
    final callNowBtn = find.text('Panggil Sekarang (081234567891)');
    expect(callNowBtn, findsOneWidget);
    await tester.tap(callNowBtn);
    await tester.pump(const Duration(milliseconds: 100));

    expect(launchedUris.last.scheme, 'tel');
    expect(launchedUris.last.path, '081234567891');

    // Fill life/business update in modal & save (+50 XP)
    final modalNoteField = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(modalNoteField, 'Siap ekspansi cabang baru');

    final modalSaveBtn = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('Simpan Hasil Telepon (+30 XP + 20 XP Catatan)'),
    );
    await tester.ensureVisible(modalSaveBtn);
    await tester.tap(modalSaveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Telepon Selesai (+60 XP)'), findsOneWidget);
    expect(find.textContaining('680 XP'), findsOneWidget);
  });
}
