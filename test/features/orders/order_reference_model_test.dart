import 'package:flutter_test/flutter_test.dart';
import 'package:speedygo_merchant_app/features/orders/data/order_models.dart';

void main() {
  Map<String, dynamic> json([Object? orderReference]) => {
    'id': '01a286c7-6248-7789-b8b9-0fcd2b1a7f38',
    'publicReference': 'sgo_01a286c762487789b8b90fcd2b1a7f38',
    if (orderReference != null) 'orderReference': orderReference,
    'status': 'CREATED',
    'fulfillmentStatus': 'PENDING_ACCEPTANCE',
    'merchantBranchId': '01a2717f-3d5a-7336-92f9-5b41d57f0b0c',
    'createdAt': '2026-12-18T01:00:00.000Z',
  };

  test('summary and detail display the short reference', () {
    expect(
      MerchantOrderSummary.fromJson(json('SG-000085')).displayReference,
      'SG-000085',
    );
    expect(
      MerchantOrderDetail.fromJson({...json('SG-000085'), 'items': []})
          .displayReference,
      'SG-000085',
    );
  });

  test('older backend without orderReference falls back to publicReference', () {
    final order = MerchantOrderSummary.fromJson(json());
    expect(order.orderReference, isNull);
    expect(order.displayReference, 'sgo_01a286c762487789b8b90fcd2b1a7f38');
  });
}
