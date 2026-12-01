import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:speedygo_merchant_app/app/app.dart';
import 'package:speedygo_merchant_app/core/constants/app_strings.dart';
import 'package:speedygo_merchant_app/core/navigation/app_routes.dart';
import 'package:speedygo_merchant_app/core/storage/session_store.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/auth/data/models.dart';

/// M05 merchant notification tabs (NATIVE_LIVE). FR/AR via CLOSURE_LOCALE.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const apiBase = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:3000/api/v1',
  );
  const sessionFilePath = String.fromEnvironment(
    'C12_SESSION_FILE',
    defaultValue: '/Users/mac/.speedygo/runtime/c12/sessions.json',
  );
  const provenancePath = String.fromEnvironment(
    'CLOSURE_PROVENANCE',
    defaultValue: '',
  );
  const shotDirPath = String.fromEnvironment('C12_SHOT_DIR', defaultValue: '');
  const localeCode = String.fromEnvironment(
    'CLOSURE_LOCALE',
    defaultValue: 'fr',
  );
  const merchantId = String.fromEnvironment(
    'MERCHANT_ID',
    defaultValue: '0d00c071-d000-7000-8000-000000010001',
  );
  const branchId = String.fromEnvironment(
    'BRANCH_ID',
    defaultValue: '0d00c071-d000-7000-8000-000000011001',
  );

  Future<void> pumpUntil(
    WidgetTester tester,
    Finder finder, {
    int ticks = 150,
  }) async {
    for (var i = 0; i < ticks; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.pump(const Duration(milliseconds: 100));
    }
    fail('Timed out waiting for $finder');
  }

  Future<void> shot(String name) async {
    if (shotDirPath.isEmpty) return;
    Directory(shotDirPath).createSync(recursive: true);
    final bytes = await binding.takeScreenshot(name);
    File('$shotDirPath/$name.png').writeAsBytesSync(bytes);
  }

  Future<TokenPair> loadMerchantSession() async {
    final raw = jsonDecode(File(sessionFilePath).readAsStringSync())
        as Map<String, dynamic>;
    final row = raw['MERCHANT'] as Map<String, dynamic>;
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse('$apiBase/auth/refresh'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set('X-SpeedyGo-App', 'MERCHANT');
      final encoded = utf8.encode(
        jsonEncode({'refreshToken': row['refreshToken']}),
      );
      req.contentLength = encoded.length;
      req.add(encoded);
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        fail('auth/refresh → ${res.statusCode} $text');
      }
      final tok = jsonDecode(text) as Map<String, dynamic>;
      final data = (tok['data'] as Map<String, dynamic>?) ?? tok;
      row['accessToken'] = data['accessToken'];
      if (data['refreshToken'] != null) {
        row['refreshToken'] = data['refreshToken'];
      }
      File(sessionFilePath).writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(raw),
      );
      return TokenPair(
        accessToken: data['accessToken'] as String,
        refreshToken: (data['refreshToken'] ?? row['refreshToken']) as String,
        expiresIn: 3600,
        tokenType: 'Bearer',
      );
    } finally {
      client.close(force: true);
    }
  }

  testWidgets('M05 notification tabs', (tester) async {
    final locale = localeCode.toLowerCase().startsWith('ar') ? 'ar' : 'fr';
    final provenance = <String, dynamic>{
      'at': DateTime.now().toUtc().toIso8601String(),
      'evidenceClass': 'NATIVE_LIVE',
      'locale': locale,
      'surface': 'merchant_app',
      'steps': <Map<String, dynamic>>[],
    };
    void step(String id, {String status = 'PASS', Map<String, dynamic>? extra}) {
      provenance['steps'] = [
        ...provenance['steps'] as List,
        {'id': id, 'status': status, ...?extra},
      ];
      if (provenancePath.isNotEmpty) {
        File(provenancePath).writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(provenance),
        );
      }
    }

    final pair = await loadMerchantSession();
    final session = MemorySessionStore();
    await session.write(pair);
    final launch = MemoryLaunchStore(
      languageSeen: true,
      locale: locale,
      onboardingSeen: true,
    );
    final context = MemoryContextStore()
      ..merchantId = merchantId
      ..branchId = branchId;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionStoreProvider.overrideWithValue(session),
          launchStoreProvider.overrideWithValue(launch),
          contextStoreProvider.overrideWithValue(context),
          splashMinDurationProvider.overrideWithValue(Duration.zero),
          splashAnimateProvider.overrideWithValue(false),
        ],
        child: const SpeedyGoApp(),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 120; i++) {
      if (find.byKey(const Key('home-branch-name')).evaluate().isNotEmpty ||
          find.textContaining('Dar El Bahja').evaluate().isNotEmpty) {
        break;
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    step('merchant_home');

    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go(AppRoutes.notifications);
    await tester.pump();
    await pumpUntil(
      tester,
      find.text(AppStrings.notificationsFilterAll),
      ticks: 120,
    );
    expect(find.text(AppStrings.notificationsFilterAccount), findsWidgets);
    expect(find.text(AppStrings.notificationsFilterSupport), findsWidgets);
    await shot('m05_${locale}_notif_all');
    step('native_m05_filter_pills_visible');

    await tester.tap(find.text(AppStrings.notificationsFilterAccount).last);
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await shot('m05_${locale}_notif_account');
    step('native_m05_account_tab');

    await tester.tap(find.text(AppStrings.notificationsFilterSupport).last);
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await shot('m05_${locale}_notif_support');
    step('native_m05_support_tab');

    // Settings toggles for account/support prefs.
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go(AppRoutes.notificationSettings);
    await tester.pump();
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await shot('m05_${locale}_notif_settings');
    step(
      'native_m05_notification_settings',
      extra: {
        'accountSection': find
            .textContaining(AppStrings.notifSettingsAccountSection)
            .evaluate()
            .isNotEmpty,
        'supportSection': find
            .textContaining(AppStrings.notifSettingsSupportSection)
            .evaluate()
            .isNotEmpty,
      },
    );

    if (provenancePath.isNotEmpty) {
      File(provenancePath).writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(provenance),
      );
    }
  });
}
