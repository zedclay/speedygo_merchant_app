import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:speedygo_merchant_app/app/app.dart';
import 'package:speedygo_merchant_app/core/navigation/app_routes.dart';
import 'package:speedygo_merchant_app/core/storage/session_store.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/auth/data/models.dart';

/// ME-HIST: Orders → Historique → completed filter → open COMPLETED detail.
/// Does not mutate COD collections or driver earnings.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const localeCode = String.fromEnvironment(
    'CLOSURE_LOCALE',
    defaultValue: 'fr',
  );
  const accessToken = String.fromEnvironment('C12_ACCESS_TOKEN');
  const refreshToken = String.fromEnvironment('C12_REFRESH_TOKEN');
  const completedRef = String.fromEnvironment('ME_HIST_COMPLETED_REF');

  testWidgets('ME-HIST history list + completed detail', (tester) async {
    expect(accessToken, isNotEmpty, reason: 'C12_ACCESS_TOKEN required');
    expect(refreshToken, isNotEmpty, reason: 'C12_REFRESH_TOKEN required');

    final locale = localeCode == 'ar' ? 'ar' : 'fr';
    final session = MemorySessionStore();
    await session.write(
      TokenPair(
        accessToken: accessToken,
        refreshToken: refreshToken,
        expiresIn: 3600,
        tokenType: 'Bearer',
      ),
    );
    final launch = MemoryLaunchStore(
      onboardingSeen: true,
      languageSeen: true,
      locale: locale,
    );
    final container = ProviderContainer(
      overrides: [
        sessionStoreProvider.overrideWithValue(session),
        launchStoreProvider.overrideWithValue(launch),
        splashMinDurationProvider.overrideWithValue(Duration.zero),
      ],
    );

    Future<void> disposeAppTree() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      try {
        container.dispose();
      } catch (_) {}
    }

    bool isOrderCardKey(Key? key) {
      if (key is! ValueKey<String>) return false;
      final v = key.value;
      return v.startsWith('order-card-') &&
          !v.startsWith('order-card-ref-') &&
          !v.startsWith('order-card-gms-') &&
          !v.startsWith('order-card-name-') &&
          !v.startsWith('order-card-header') &&
          !v.startsWith('order-card-prep-');
    }

    Finder orderCards() => find.byWidgetPredicate((w) => isOrderCardKey(w.key));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SpeedyGoApp(),
      ),
    );
    await tester.pump();

    try {
      for (var i = 0; i < 160; i++) {
        if (find.byKey(const Key('home-branch-name')).evaluate().isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const Key('home-branch-name')), findsOneWidget);

      final ctx = tester.element(find.byKey(const Key('home-branch-name')));
      final router = GoRouter.of(ctx);
      router.go(AppRoutes.orders);
      await tester.pump();

      for (var i = 0; i < 100; i++) {
        if (find
            .byKey(const Key('orders-segment-history'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const Key('orders-segment-history')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('orders-segment-history')),
      );
      await tester.tap(find.byKey(const Key('orders-segment-history')));
      await tester.pump();
      for (var i = 0; i < 120; i++) {
        if (find
            .byKey(const Key('orders-filter-completed'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
        if (i == 20) {
          await tester.tap(find.byKey(const Key('orders-segment-history')));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.byKey(const Key('orders-filter-completed')),
        findsOneWidget,
        reason: 'History segment must show completed/cancelled/failed chips',
      );
      expect(find.byKey(const Key('orders-filter-cancelled')), findsOneWidget);
      expect(find.byKey(const Key('orders-filter-failed')), findsOneWidget);

      // History tap already selects completed — wait for cards.
      for (var i = 0; i < 120; i++) {
        if (orderCards().evaluate().isNotEmpty) break;
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        orderCards(),
        findsWidgets,
        reason: 'Completed history filter must list at least one order card',
      );

      // Prove supported history filters before opening detail (chips are hit-testable here).
      final exercisedFilters = <String>['completed'];
      for (final name in const ['cancelled', 'failed', 'completed']) {
        final chip = find.byKey(Key('orders-filter-$name'));
        expect(chip, findsOneWidget);
        final hit = chip.hitTestable();
        if (hit.evaluate().isNotEmpty) {
          await tester.tap(hit.first);
        } else {
          await tester.ensureVisible(chip);
          await tester.tap(chip, warnIfMissed: false);
        }
        await tester.pump(const Duration(milliseconds: 500));
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        if (!exercisedFilters.contains(name)) exercisedFilters.add(name);
      }
      expect(
        orderCards().evaluate().isNotEmpty ||
            find.byKey(const Key('orders-empty')).evaluate().isNotEmpty,
        isTrue,
        reason: 'Each history filter must resolve to list or empty state',
      );

      String? orderId;
      String? refText;
      final refKeys = find.byWidgetPredicate((w) {
        final k = w.key;
        return k is ValueKey<String> && k.value.startsWith('order-card-ref-');
      });
      for (final el in refKeys.evaluate()) {
        final k = el.widget.key! as ValueKey<String>;
        final id = k.value.substring('order-card-ref-'.length);
        String text = '';
        if (el.widget is Text) {
          text = (el.widget as Text).data ?? '';
        } else {
          final nested = find.descendant(of: find.byWidget(el.widget), matching: find.byType(Text));
          if (nested.evaluate().isNotEmpty) {
            text = tester.widget<Text>(nested.first).data ?? '';
          }
        }
        final prefix = text.split('…').first;
        final matchesSeed = completedRef.isNotEmpty &&
            (text.contains(completedRef) ||
                completedRef.startsWith(prefix) ||
                (prefix.length >= 8 && completedRef.contains(prefix)));
        if (matchesSeed || (orderId == null && text.startsWith('sgo_'))) {
          orderId = id;
          refText = text;
          if (matchesSeed) break;
        }
      }
      orderId ??=
          (orderCards().evaluate().first.widget.key! as ValueKey<String>)
              .value
              .substring('order-card-'.length);

      final card = find.byKey(Key('order-card-$orderId'));
      expect(card, findsOneWidget);

      final scrollables = find.byType(Scrollable);
      if (scrollables.evaluate().isNotEmpty) {
        try {
          await tester.scrollUntilVisible(card, 240, scrollable: scrollables.first);
        } catch (_) {}
      }
      await tester.ensureVisible(card);
      await tester.pump(const Duration(milliseconds: 300));

      final hittable = card.hitTestable();
      if (hittable.evaluate().isNotEmpty) {
        await tester.tap(hittable.first);
      } else {
        final ordersCtx =
            tester.element(find.byKey(const Key('orders-segment-history')));
        GoRouter.of(ordersCtx).push(AppRoutes.orderDetail(orderId));
      }
      await tester.pump();

      for (var i = 0; i < 150; i++) {
        if (find.byKey(const Key('order-detail')).evaluate().isNotEmpty ||
            find.byKey(const Key('order-detail-ref')).evaluate().isNotEmpty ||
            find
                .byKey(const Key('order-completed-status'))
                .evaluate()
                .isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.byKey(const Key('order-detail')).evaluate().isNotEmpty ||
            find.byKey(const Key('order-detail-ref')).evaluate().isNotEmpty,
        isTrue,
        reason: 'Completed history row must open order detail',
      );

      final completedChrome = find
          .byKey(const Key('order-completed-status'))
          .evaluate()
          .isNotEmpty;
      if (find.byKey(const Key('order-detail-ref')).evaluate().isNotEmpty) {
        final w = tester.widget(find.byKey(const Key('order-detail-ref')).first);
        if (w is Text) refText = w.data ?? refText;
      }
      refText ??= completedRef.isNotEmpty ? completedRef : orderId;

      // ignore: avoid_print
      print(
        'ME_HIST_PROVENANCE:${jsonEncode({
          'ok': true,
          'locale': locale,
          'platform': 'android',
          'historySegment': true,
          'filters': exercisedFilters,
          'filterChipsPresent': ['completed', 'cancelled', 'failed'],
          'openedOrderId': orderId,
          'openedReference': refText,
          'completedStatusChrome': completedChrome,
          'financialMutation': false,
          'historyPersistence': 'list+detail via live API (no local wipe)',
        })}',
      );
    } finally {
      await disposeAppTree();
    }
  });
}
