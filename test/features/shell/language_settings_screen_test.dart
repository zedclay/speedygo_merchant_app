import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speedygo_merchant_app/core/storage/session_store.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/shell/language_settings_screen.dart';

void main() {
  testWidgets('language settings shows FR/AR options and apply', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          launchStoreProvider.overrideWithValue(
            MemoryLaunchStore(languageSeen: true, locale: 'fr', onboardingSeen: true),
          ),
          sessionStoreProvider.overrideWithValue(MemorySessionStore()),
        ],
        child: const MaterialApp(home: LanguageSettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('language-settings-screen')), findsOneWidget);
    expect(find.byKey(const Key('language-option-fr')), findsOneWidget);
    expect(find.byKey(const Key('language-option-ar')), findsOneWidget);
    expect(find.byKey(const Key('language-settings-apply')), findsOneWidget);
    await tester.tap(find.byKey(const Key('language-option-ar')));
    await tester.pump();
  });
}
