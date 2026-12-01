import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:speedygo_merchant_app/core/constants/app_strings.dart';
import 'package:speedygo_merchant_app/core/media/merchant_image_picker.dart';
import 'package:speedygo_merchant_app/core/storage/session_store.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/auth/data/models.dart';
import 'package:speedygo_merchant_app/features/catalog/presentation/product_gallery_section.dart';

/// C09 / ME-CATALOG / BE-MEDIA: **real** OS gallery picker (no inject).
///
/// Host must seed AVD Photos and drive the system picker via uiautomator while
/// this test awaits [ImagePicker.pickImage].
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const apiBase = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000/api/v1',
  );
  const accessTokenDef = String.fromEnvironment('C12_ACCESS_TOKEN');
  const refreshTokenDef = String.fromEnvironment('C12_REFRESH_TOKEN');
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
  const pickerWaitSec = int.fromEnvironment(
    'OS_PICKER_WAIT_SEC',
    defaultValue: 55,
  );

  final steps = <Map<String, dynamic>>[];

  void step(String id, {String status = 'PASS', Object? detail}) {
    steps.add({
      'id': id,
      'status': status,
      'detail': detail,
      'at': DateTime.now().toUtc().toIso8601String(),
    });
    // ignore: avoid_print
    print('OS_PICKER_STEP:$id status=$status detail=$detail');
  }

  Future<void> pumpFrames(WidgetTester tester, Duration total) async {
    final end = DateTime.now().add(total);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<TokenPair> refreshMerchant() async {
    expect(refreshTokenDef, isNotEmpty, reason: 'C12_REFRESH_TOKEN required');
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse('$apiBase/auth/refresh'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set('X-App', 'MERCHANT');
      req.headers.set('X-SpeedyGo-App', 'MERCHANT');
      final encoded = utf8.encode(
        jsonEncode({'refreshToken': refreshTokenDef}),
      );
      req.contentLength = encoded.length;
      req.add(encoded);
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        // Fall back to dart-define access if refresh rejected mid-run.
        if (accessTokenDef.isNotEmpty) {
          return TokenPair(
            accessToken: accessTokenDef,
            refreshToken: refreshTokenDef,
            expiresIn: 3600,
            tokenType: 'Bearer',
          );
        }
        fail('auth/refresh → ${res.statusCode} $text');
      }
      final tok = jsonDecode(text) as Map<String, dynamic>;
      return TokenPair(
        accessToken: tok['accessToken'] as String,
        refreshToken: (tok['refreshToken'] ?? refreshTokenDef) as String,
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

  testWidgets('C09 OS gallery picker → crop → upload', (tester) async {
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
                productName: 'OS picker live',
                // Explicit production path — not an injected JPEG.
                picker: pickMerchantImage,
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

    // Signal host that the Flutter sheet is about to open the OS picker.
    final readyMarker = File('/tmp/sg_os_picker_ready.flag');
    try {
      readyMarker.writeAsStringSync('waiting_sheet');
    } catch (_) {
      // Host may not share /tmp into the device FS; host polls uiautomator anyway.
    }

    await tester.ensureVisible(find.byKey(const Key('product-gallery-add')));
    await tester.tap(find.byKey(const Key('product-gallery-add')));
    await pumpFrames(tester, const Duration(seconds: 2));
    expect(find.text(AppStrings.catalogImageFromGallery), findsOneWidget);
    step('source_sheet');

    await tester.tap(find.text(AppStrings.catalogImageFromGallery));
    step('gallery_source_tapped');
    try {
      readyMarker.writeAsStringSync('os_picker_open');
    } catch (_) {}

    // Host uiautomator selects a seeded library photo while pickImage awaits.
    final crop = find.byKey(const Key('crop-use'));
    final deadline = DateTime.now().add(Duration(seconds: pickerWaitSec));
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (crop.evaluate().isNotEmpty) break;
    }
    expect(
      crop,
      findsOneWidget,
      reason:
          'OS picker did not return an image within ${pickerWaitSec}s — host must select seeded Photos',
    );
    step('crop_screen');

    await tester.tap(crop);
    await pumpFrames(tester, const Duration(seconds: 14));
    step('crop_confirm_upload');

    final after = await galleryCount(tokens.accessToken);
    expect(after, greaterThan(before));
    step('gallery_after', detail: {'before': before, 'after': after});

    final provenance = {
      'id': 'ME-MEDIA-OS-LIBRARY',
      'mode': 'os_photo_picker_not_inject',
      'merchantId': merchantId,
      'branchId': branchId,
      'productId': productId,
      'beforeCount': before,
      'afterCount': after,
      'steps': steps,
      'ok': after > before,
      'at': DateTime.now().toUtc().toIso8601String(),
    };
    // ignore: avoid_print
    print('OS_PICKER_PROVENANCE:${jsonEncode(provenance)}');
    if (provenancePath.isNotEmpty) {
      try {
        File(provenancePath).writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(provenance),
        );
      } catch (e) {
        step('provenance_write', status: 'WARN', detail: '$e');
      }
    }
  });
}
