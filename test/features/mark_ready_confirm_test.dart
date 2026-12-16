import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speedygo_merchant_app/core/constants/app_strings.dart';
import 'package:speedygo_merchant_app/core/storage/session_store.dart';
import 'package:speedygo_merchant_app/features/access/application/access_controller.dart';
import 'package:speedygo_merchant_app/features/access/data/models.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/auth/data/models.dart';
import 'package:speedygo_merchant_app/features/orders/data/order_models.dart';
import 'package:speedygo_merchant_app/features/orders/presentation/order_detail_screen.dart';

import 'phase1_flow_test.dart';

MerchantOrderDetail _preparing() {
  final readyAt = DateTime.now().toUtc().add(const Duration(minutes: 20));
  return MerchantOrderDetail(
    id: 'o-1',
    publicReference: 'sgo_01a0e8dc8a8f',
    status: 'ACTIVE',
    fulfillmentStatus: 'PREPARING',
    merchantBranchId: 'b1',
    createdAt: '2026-01-01T10:00:00Z',
    confirmedAt: '2026-01-01T10:01:00Z',
    customerFullName: 'Client Test',
    payment: const MerchantOrderPayment(method: 'COD', status: 'PENDING'),
    financial: const MerchantOrderFinancial(
      currency: 'DZD',
      grossMerchandiseSubtotalMinor: '330000',
      merchantDiscountMinor: '0',
      merchantCommissionRateBps: 700,
      merchantCommissionAmountMinor: '23100',
      merchantNetAmountMinor: '306900',
      deliveryFeeMinor: '50000',
    ),
    preparationMinutes: 20,
    originalPreparationMinutes: 20,
    estimatedReadyAt: readyAt.toIso8601String(),
    originalEstimatedReadyAt: readyAt.toIso8601String(),
    preparationEstimateVersion: 1,
    items: const [
      MerchantOrderItem(
        id: 'i-1',
        productId: 'p-1',
        productNameSnapshot: 'Couscous royal',
        quantity: 1,
        unitPriceMinor: '180000',
        lineTotalMinor: '200000',
        options: [
          MerchantOrderItemOption(
            optionNameSnapshot: 'Grande',
            additionalPriceMinor: '20000',
          ),
        ],
      ),
      MerchantOrderItem(
        id: 'i-2',
        productId: 'p-2',
        productNameSnapshot: 'Pain maison',
        quantity: 2,
        unitPriceMinor: '65000',
        lineTotalMinor: '130000',
        options: [],
      ),
    ],
    deliveryAddress: const MerchantOrderAddress(
      addressText: 'Hydra, Alger',
      latitude: 36.75,
      longitude: 3.05,
    ),
    statusHistory: const [],
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<FakeMerchantApi> _pump(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final merchant = FakeMerchantApi(
    meHandler: () async => MerchantMe(
      merchantMembershipExists: true,
      memberships: [
        membership(branches: [branch('b1')]),
      ],
    ),
  )..mutableDetail = _preparing();

  final store = MemorySessionStore()
    ..value = const TokenPair(
      accessToken: 'a',
      refreshToken: 'r',
      expiresIn: 900,
      tokenType: 'Bearer',
    );
  final container = testContainer(
    auth: FakeAuthApi(),
    merchant: merchant,
    store: store,
  );
  container.read(tokenCacheProvider).current = store.value;
  await restoreAndResolve(container);
  await container
      .read(accessControllerProvider.notifier)
      .selectBranch(branch('b1'));
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: const MaterialApp(
          home: OrderDetailScreen(orderId: 'o-1'),
        ),
      ),
    ),
  );
  await _settle(tester);
  return merchant;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('detail shows items and Commande prête without confirm screen', (
    tester,
  ) async {
    final api = await _pump(tester);

    expect(find.byKey(const Key('order-mark-ready')), findsOneWidget);
    expect(find.text(AppStrings.orderMarkReady), findsOneWidget);
    expect(find.text('Couscous royal'), findsOneWidget);
    expect(find.text('Pain maison'), findsOneWidget);
    expect(
      find.byKey(const Key('order-mark-ready-confirm-screen')),
      findsNothing,
    );
    expect(api.mutationCalls, isEmpty);
  });

  testWidgets('Commande prête marks ready once without extra dialog', (
    tester,
  ) async {
    final api = await _pump(tester);
    await tester.tap(find.byKey(const Key('order-mark-ready')));
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);

    expect(api.mutationCalls, ['ready:o-1']);
    expect(find.byKey(const Key('order-mark-ready')), findsNothing);
  });

  testWidgets('375 pt at text 1.35: primary ready action stays reachable', (
    tester,
  ) async {
    await _pump(tester, size: const Size(375, 667), textScale: 1.35);

    expect(tester.takeException(), isNull);
    final rect = tester.getRect(find.byKey(const Key('order-mark-ready')));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(375));
    expect(rect.bottom, lessThanOrEqualTo(667));
    expect(find.text(AppStrings.orderMarkReady), findsOneWidget);
  });
}
