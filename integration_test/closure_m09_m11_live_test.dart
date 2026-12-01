import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:speedygo_merchant_app/app/app.dart';
import 'package:speedygo_merchant_app/core/constants/app_strings.dart';
import 'package:speedygo_merchant_app/core/navigation/app_routes.dart';

/// M09/M11 NATIVE_LIVE against :3000 — Dar El Bahja (+213550000071).
/// Store availability save/restore + catalog bulk availability reachability +
/// product editor / selling-unit entry.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const phoneLocal = String.fromEnvironment(
    'CLOSURE_MERCHANT_PHONE',
    defaultValue: '550000071',
  );
  const otpFilePath = String.fromEnvironment(
    'SPEEDYGO_DEV_OTP_FILE',
    defaultValue: '/Users/mac/.speedygo/dev/otp-last',
  );

  Future<void> pumpFrames(WidgetTester tester, Duration total) async {
    final end = DateTime.now().add(total);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<String> waitForFreshOtp(DateTime after) async {
    final file = File(otpFilePath);
    for (var i = 0; i < 80; i++) {
      if (file.existsSync() && !file.lastModifiedSync().isBefore(after)) {
        final otp = file.readAsStringSync().trim();
        if (RegExp(r'^\d{4,8}$').hasMatch(otp)) return otp;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    throw StateError('OTP not found in $otpFilePath');
  }

  Future<void> reachHome(WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: SpeedyGoApp()));
    await pumpFrames(tester, const Duration(seconds: 8));
    if (find.byKey(const Key('merchant-language')).evaluate().isNotEmpty) {
      await tester.tap(find.text('Français'));
      await pumpFrames(tester, const Duration(seconds: 2));
    }
    if (find.text(AppStrings.onboardingSkip).evaluate().isNotEmpty) {
      await tester.tap(find.text(AppStrings.onboardingSkip));
      await pumpFrames(tester, const Duration(seconds: 2));
    }
    if (find.text(AppStrings.onboardingStart).evaluate().isNotEmpty) {
      await tester.tap(find.text(AppStrings.onboardingStart));
      await pumpFrames(tester, const Duration(seconds: 2));
    }
    if (find.byKey(const Key('home-branch-name')).evaluate().isEmpty) {
      expect(find.byKey(const Key('merchant-phone-continue')), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, phoneLocal);
      await tester.pump(const Duration(milliseconds: 400));
      final otpBefore = DateTime.now().subtract(const Duration(seconds: 1));
      await tester.tap(find.byKey(const Key('merchant-phone-continue')));
      await pumpFrames(tester, const Duration(seconds: 3));
      final otp = await waitForFreshOtp(otpBefore);
      await tester.enterText(find.byType(TextField).first, otp);
      await tester.pump(const Duration(milliseconds: 400));
      final verify = find.textContaining('Vérifier');
      if (verify.evaluate().isNotEmpty) {
        await tester.tap(verify.first);
      } else {
        await tester.tap(find.byType(FilledButton).first);
      }
      await pumpFrames(tester, const Duration(seconds: 8));
    }
    expect(find.byKey(const Key('home-branch-name')), findsOneWidget);
  }

  testWidgets('M11 store availability force-closed then follow schedule', (
    tester,
  ) async {
    await reachHome(tester);

    // Prefer direct route — profile list layout can vary by verification banner.
    final ctx = tester.element(find.byType(MaterialApp).first);
    GoRouter.of(ctx).go(AppRoutes.storeAvailability);
    await pumpFrames(tester, const Duration(seconds: 4));
    expect(find.byKey(const Key('store-availability-screen')), findsOneWidget);

    await tester.tap(find.byKey(const Key('availability-seg-closed')));
    await pumpFrames(tester, const Duration(seconds: 1));
    await tester.ensureVisible(find.byKey(const Key('availability-save')));
    await tester.tap(find.byKey(const Key('availability-save')));
    await pumpFrames(tester, const Duration(seconds: 5));

    // Re-open follow schedule
    GoRouter.of(ctx).go(AppRoutes.storeAvailability);
    await pumpFrames(tester, const Duration(seconds: 3));
    await tester.tap(find.byKey(const Key('availability-seg-follow')));
    await pumpFrames(tester, const Duration(seconds: 1));
    await tester.ensureVisible(find.byKey(const Key('availability-save')));
    await tester.tap(find.byKey(const Key('availability-save')));
    await pumpFrames(tester, const Duration(seconds: 5));
    if (find.text(AppStrings.availabilityConfirmReopen).evaluate().isNotEmpty) {
      await tester.tap(find.text(AppStrings.availabilityConfirmReopen));
      await pumpFrames(tester, const Duration(seconds: 4));
    }
  });

  testWidgets('M11 bulk availability route + M09 selling units entry', (
    tester,
  ) async {
    await reachHome(tester);
    final ctx = tester.element(find.byType(MaterialApp).first);

    GoRouter.of(ctx).go(AppRoutes.catalogBulkAvailability);
    await pumpFrames(tester, const Duration(seconds: 4));
    final bulkOk =
        find.byKey(const Key('bulk-apply')).evaluate().isNotEmpty ||
        find.byKey(const Key('bulk-status')).evaluate().isNotEmpty ||
        find.byKey(const Key('bulk-close')).evaluate().isNotEmpty;
    expect(bulkOk, isTrue);

    // Catalog → open first product editor if list present
    GoRouter.of(ctx).go(AppRoutes.catalog);
    await pumpFrames(tester, const Duration(seconds: 4));
    final productTile = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> &&
          (w.key as ValueKey<String>).value.startsWith('catalog-product-') &&
          !(w.key as ValueKey<String>).value.contains('available') &&
          !(w.key as ValueKey<String>).value.contains('menu'),
    );
    if (productTile.evaluate().isNotEmpty) {
      await tester.ensureVisible(productTile.first);
      await tester.tap(productTile.first);
      await pumpFrames(tester, const Duration(seconds: 3));
    }
    if (find.byKey(const Key('product-editor-screen')).evaluate().isNotEmpty) {
      final unitsEntry = find.text(AppStrings.sellingUnitTitle);
      if (unitsEntry.evaluate().isNotEmpty) {
        await tester.ensureVisible(unitsEntry);
        await tester.tap(unitsEntry);
        await pumpFrames(tester, const Duration(seconds: 3));
        expect(find.byKey(const Key('selling-unit-screen')), findsOneWidget);
      }
    }
  });
}
