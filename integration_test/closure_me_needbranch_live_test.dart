import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:speedygo_merchant_app/core/config/merchant_launch_area_config.dart';
import 'package:speedygo_merchant_app/core/constants/app_strings.dart';
import 'package:speedygo_merchant_app/core/storage/session_store.dart';
import 'package:speedygo_merchant_app/features/access/presentation/access_screens.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/auth/data/models.dart';

/// ME-NEEDBRANCH native: suggest wilaya 22; refuse submit without commune+pin.
///
/// Pumps [NeedBranchScreen] directly (access redirect would skip it when the
/// merchant already has branches). Does **not** POST a branch.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const localeCode = String.fromEnvironment(
    'CLOSURE_LOCALE',
    defaultValue: 'fr',
  );
  const accessToken = String.fromEnvironment('C12_ACCESS_TOKEN');
  const refreshToken = String.fromEnvironment('C12_REFRESH_TOKEN');
  const provenancePath = String.fromEnvironment(
    'CLOSURE_PROVENANCE',
    defaultValue: '',
  );

  Future<void> pumpUntil(
    WidgetTester tester,
    Finder finder, {
    int ticks = 200,
  }) async {
    for (var i = 0; i < ticks; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.pump(const Duration(milliseconds: 100));
    }
    fail('Timed out waiting for $finder');
  }

  testWidgets('ME-NEEDBRANCH wilaya suggest + commune/pin gates', (
    tester,
  ) async {
    expect(accessToken, isNotEmpty);
    expect(refreshToken, isNotEmpty);
    final locale = localeCode == 'ar' ? 'ar' : 'fr';
    final provenance = <String, dynamic>{
      'at': DateTime.now().toUtc().toIso8601String(),
      'suite': 'ME-NEEDBRANCH',
      'evidenceClass': 'NATIVE_LIVE',
      'locale': locale,
      'platform': 'android',
      'suggestedWilayaCode': MerchantLaunchAreaConfig.suggestedWilayaCode,
      'mode': 'direct_NeedBranchScreen_gates',
      'steps': <Map<String, dynamic>>[],
      'ok': false,
    };
    void step(String id, {Object? detail}) {
      provenance['steps'] = [
        ...(provenance['steps'] as List),
        {'id': id, 'status': 'PASS', if (detail != null) 'detail': detail},
      ];
      // ignore: avoid_print
      print('ME_NEEDBRANCH_PROVENANCE:${jsonEncode(provenance)}');
    }

    final session = MemorySessionStore();
    await session.write(
      TokenPair(
        accessToken: accessToken,
        refreshToken: refreshToken,
        expiresIn: 3600,
        tokenType: 'Bearer',
      ),
    );
    final cache = TokenCache()
      ..current = TokenPair(
        accessToken: accessToken,
        refreshToken: refreshToken,
        expiresIn: 3600,
        tokenType: 'Bearer',
      );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionStoreProvider.overrideWithValue(session),
          tokenCacheProvider.overrideWithValue(cache),
        ],
        child: MaterialApp(
          locale: Locale(locale),
          home: const NeedBranchScreen(),
        ),
      ),
    );
    await tester.pump();
    await pumpUntil(tester, find.byKey(const Key('need-branch-wilaya')));
    step('need_branch_screen');

    final expected = MerchantLaunchAreaConfig.suggestedWilayaCode;
    var wilayaLabel = '';
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      final texts = find
          .descendant(
            of: find.byKey(const Key('need-branch-wilaya')),
            matching: find.byType(Text),
          )
          .evaluate()
          .map((e) => (e.widget as Text).data ?? '')
          .where((t) => t.isNotEmpty)
          .toList();
      wilayaLabel = texts.join(' | ');
      if (wilayaLabel.contains(expected)) break;
    }
    expect(
      wilayaLabel.contains(expected),
      isTrue,
      reason: 'Expected suggested wilaya $expected in "$wilayaLabel"',
    );
    step('wilaya_suggested', detail: wilayaLabel);

    Future<void> scrollTo(Key key) async {
      final finder = find.byKey(key);
      for (var i = 0; i < 12 && finder.evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -180));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(finder, findsOneWidget, reason: 'missing $key after scroll');
      await tester.ensureVisible(finder);
      await tester.pump(const Duration(milliseconds: 200));
    }

    await scrollTo(const Key('branch-create-submit'));
    await tester.tap(find.byKey(const Key('branch-create-submit')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(AppStrings.regLocationRequired), findsWidgets);
    step('refuse_without_commune_or_pin');

    await scrollTo(const Key('need-branch-commune'));
    await tester.tap(find.byKey(const Key('need-branch-commune')));
    await tester.pump(const Duration(milliseconds: 800));
    Finder option = find.byType(ListTile);
    for (var i = 0; i < 50 && option.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(option, findsWidgets, reason: 'commune picker empty');
    await tester.tap(option.first);
    await tester.pump(const Duration(milliseconds: 700));
    step('commune_picked');

    await scrollTo(const Key('branch-create-submit'));
    await tester.tap(find.byKey(const Key('branch-create-submit')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(AppStrings.regLocationRequired), findsWidgets);
    step('refuse_without_pin');

    await scrollTo(const Key('need-branch-confirm-pin'));
    await tester.tap(find.byKey(const Key('need-branch-confirm-pin')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(AppStrings.regLocationConfirmed), findsOneWidget);
    step('pin_confirmed');

    provenance['ok'] = true;
    // ignore: avoid_print
    print('ME_NEEDBRANCH_PROVENANCE:${jsonEncode(provenance)}');
    if (provenancePath.isNotEmpty) {
      try {
        File(provenancePath).writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(provenance),
        );
      } catch (e) {
        step('provenance_write_warn', detail: '$e');
      }
    }
  });
}
