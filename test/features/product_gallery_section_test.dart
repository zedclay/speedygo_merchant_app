import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speedygo_merchant_app/features/access/data/merchant_api.dart';
import 'package:speedygo_merchant_app/features/auth/application/auth_infrastructure.dart';
import 'package:speedygo_merchant_app/features/catalog/presentation/product_gallery_section.dart';

/// In-memory C09 gallery that mimics the backend ordering rules.
class _GalleryApi implements MerchantClient {
  _GalleryApi(List<String> ids) : order = [...ids];

  List<String> order;
  final calls = <String>[];

  ProductGallery get _view => ProductGallery(
    images: [
      for (var i = 0; i < order.length; i++)
        ProductGalleryImage(id: order[i], sortOrder: i, isCover: i == 0),
    ],
  );

  @override
  Future<ProductGallery> listProductGallery({
    required String merchantId,
    required String branchId,
    required String productId,
  }) async => _view;

  @override
  Future<Uint8List?> fetchProductGalleryImageBytes({
    required String merchantId,
    required String branchId,
    required String productId,
    required String imageId,
  }) async => null;

  @override
  Future<ProductGallery> reorderProductGallery({
    required String merchantId,
    required String branchId,
    required String productId,
    required List<String> imageIds,
  }) async {
    calls.add('order:${imageIds.join(',')}');
    order = [...imageIds];
    return _view;
  }

  @override
  Future<ProductGallery> setProductGalleryCover({
    required String merchantId,
    required String branchId,
    required String productId,
    required String imageId,
  }) async {
    calls.add('cover:$imageId');
    order = [imageId, ...order.where((i) => i != imageId)];
    return _view;
  }

  @override
  Future<ProductGallery> deleteProductGalleryImage({
    required String merchantId,
    required String branchId,
    required String productId,
    required String imageId,
  }) async {
    calls.add('delete:$imageId');
    order = order.where((i) => i != imageId).toList();
    return _view;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpGallery(
  WidgetTester tester,
  _GalleryApi api, {
  bool canManage = true,
  List<ProductGallery>? changes,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [merchantApiProvider.overrideWithValue(api)],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProductGallerySection(
              merchantId: 'm',
              branchId: 'b',
              productId: 'p',
              canManage: canManage,
              onChanged: changes?.add,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists gallery with cover badge on first image', (tester) async {
    final api = _GalleryApi(['a', 'b', 'c']);
    await _pumpGallery(tester, api);
    expect(find.text('3 / 8 photos'), findsOneWidget);
    expect(find.byKey(const Key('product-gallery-cover-badge-a')), findsOne);
    expect(find.byKey(const Key('product-gallery-cover-badge-b')), findsNothing);
    expect(find.byKey(const Key('product-gallery-add')), findsOneWidget);
  });

  testWidgets('reorder, cover and delete hit the C09 routes', (tester) async {
    final api = _GalleryApi(['a', 'b', 'c']);
    final changes = <ProductGallery>[];
    await _pumpGallery(tester, api, changes: changes);

    await tester.tap(find.byKey(const Key('product-gallery-later-a')));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'order:b,a,c');
    expect(find.byKey(const Key('product-gallery-cover-badge-b')), findsOne);

    await tester.tap(find.byKey(const Key('product-gallery-cover-c')));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'cover:c');
    expect(api.order, ['c', 'b', 'a']);

    await tester.tap(find.byKey(const Key('product-gallery-delete-c')));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'delete:c');
    expect(api.order, ['b', 'a']);
    expect(find.byKey(const Key('product-gallery-cover-badge-b')), findsOne);
    expect(changes, hasLength(3));
  });

  testWidgets('staff (read-only) sees no write controls', (tester) async {
    final api = _GalleryApi(['a', 'b']);
    await _pumpGallery(tester, api, canManage: false);
    expect(find.byKey(const Key('product-gallery-add')), findsNothing);
    expect(find.byKey(const Key('product-gallery-delete-a')), findsNothing);
    expect(find.byKey(const Key('product-gallery-tile-a')), findsOneWidget);
  });
}
