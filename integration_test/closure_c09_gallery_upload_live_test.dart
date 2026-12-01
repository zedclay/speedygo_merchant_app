import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:speedygo_merchant_app/core/media/merchant_image_picker.dart';
import 'package:speedygo_merchant_app/core/storage/session_store.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/auth/data/models.dart';
import 'package:speedygo_merchant_app/features/catalog/presentation/product_gallery_section.dart';

/// C09 Merchant native gallery upload: injected picker → crop → pending upload → POST images.
///
/// Does **not** drive the OS photo library (labeled separately from system-picker proof).
/// Uses a disposable product created by the host script / dart-defines.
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
  const merchantId = String.fromEnvironment(
    'C09_MERCHANT_ID',
    defaultValue: '0d00c071-d000-7000-8000-000000010001',
  );
  const branchId = String.fromEnvironment(
    'C09_BRANCH_ID',
    defaultValue: '0d00c071-d000-7000-8000-000000011001',
  );
  const productId = String.fromEnvironment('C09_PRODUCT_ID');
  const provenancePath = String.fromEnvironment(
    'CLOSURE_PROVENANCE',
    defaultValue: '',
  );
  const shotDirPath = String.fromEnvironment('C12_SHOT_DIR', defaultValue: '');

  final steps = <Map<String, dynamic>>[];

  void step(String id, {String status = 'PASS', Object? detail}) {
    steps.add({
      'id': id,
      'status': status,
      'detail': detail,
      'at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> shot(String name) async {
    if (shotDirPath.isEmpty) return;
    Directory(shotDirPath).createSync(recursive: true);
    final bytes = await binding.takeScreenshot(name);
    File('$shotDirPath/$name.png').writeAsBytesSync(bytes);
  }

  Future<void> pumpFrames(WidgetTester tester, Duration total) async {
    final end = DateTime.now().add(total);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<TokenPair> refreshMerchant() async {
    final raw =
        jsonDecode(File(sessionFilePath).readAsStringSync())
            as Map<String, dynamic>;
    final row = raw['MERCHANT'] as Map<String, dynamic>;
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse('$apiBase/auth/refresh'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set('X-App', 'MERCHANT');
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
      row['accessToken'] = tok['accessToken'];
      if (tok['refreshToken'] != null) {
        row['refreshToken'] = tok['refreshToken'];
      }
      File(sessionFilePath).writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(raw),
      );
      return TokenPair(
        accessToken: tok['accessToken'] as String,
        refreshToken: (tok['refreshToken'] ?? row['refreshToken']) as String,
        expiresIn: (tok['expiresIn'] as int?) ?? 3600,
        tokenType: 'Bearer',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<int> galleryCount(String accessToken) async {
    final client = HttpClient();
    try {
      final path =
          '/merchant/$merchantId/branches/$branchId/products/$productId/images';
      final req = await client.getUrl(Uri.parse('$apiBase$path'));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $accessToken');
      req.headers.set('X-App', 'MERCHANT');
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        fail('list gallery → ${res.statusCode} $text');
      }
      final body = jsonDecode(text) as Map<String, dynamic>;
      final images = body['images'] as List<dynamic>? ?? const [];
      return images.length;
    } finally {
      client.close(force: true);
    }
  }

  MerchantPickedImage syntheticPick() {
    final frame = img.Image(width: 640, height: 640);
    img.fill(frame, color: img.ColorRgb8(30, 140, 220));
    return encodeMerchantFrame(frame);
  }

  testWidgets('C09 gallery add via injected picker → crop → upload', (
    tester,
  ) async {
    expect(productId.isNotEmpty, isTrue, reason: 'C09_PRODUCT_ID required');
    final tokens = await refreshMerchant();
    step('merchant_refresh');
    final before = await galleryCount(tokens.accessToken);
    step('gallery_before', detail: before);

    final memory = MemorySessionStore()..value = tokens;
    final cache = TokenCache()..current = tokens;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionStoreProvider.overrideWithValue(memory),
          tokenCacheProvider.overrideWithValue(cache),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProductGallerySection(
                merchantId: merchantId,
                branchId: branchId,
                productId: productId,
                canManage: true,
                productName: 'PC gallery',
                picker: (_) async => syntheticPick(),
              ),
            ),
          ),
        ),
      ),
    );
    await pumpFrames(tester, const Duration(seconds: 6));
    expect(find.byKey(const Key('product-gallery')), findsOneWidget);
    expect(find.byKey(const Key('product-gallery-add')), findsOneWidget);
    step('gallery_section_ready');
    await shot('c09_gallery_before_add');

    await tester.ensureVisible(find.byKey(const Key('product-gallery-add')));
    await tester.tap(find.byKey(const Key('product-gallery-add')));
    await pumpFrames(tester, const Duration(seconds: 3));
    expect(find.byKey(const Key('crop-use')), findsOneWidget);
    step('crop_screen');
    await shot('c09_gallery_crop');

    await tester.tap(find.byKey(const Key('crop-use')));
    await pumpFrames(tester, const Duration(seconds: 12));
    step('crop_confirm_upload');

    final after = await galleryCount(tokens.accessToken);
    expect(after, greaterThan(before));
    step('gallery_after', detail: {'before': before, 'after': after});
    await shot('c09_gallery_after_add');

    if (provenancePath.isNotEmpty) {
      File(provenancePath).writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'id': 'ME-MEDIA-NATIVE-GALLERY',
          'mode': 'injected_picker_not_os_library',
          'merchantId': merchantId,
          'branchId': branchId,
          'productId': productId,
          'beforeCount': before,
          'afterCount': after,
          'steps': steps,
          'ok': after > before,
        }),
      );
    }
  });
}
