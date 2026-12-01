import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speedygo_merchant_app/core/storage/session_store.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/auth/presentation/onboarding_screen.dart';

/// Debug/UAT-only entry: onboarding only (no auth/network).
/// flutter run -t lib/uat/onboarding_harness.dart -d emulator-5554 \
///   --dart-define=UAT_LOCALE=fr --dart-define=UAT_PAGE=0
void main() {
  const localeCode = String.fromEnvironment('UAT_LOCALE', defaultValue: 'fr');
  const pageRaw = int.fromEnvironment('UAT_PAGE', defaultValue: 0);
  final locale = Locale(localeCode == 'ar' ? 'ar' : 'fr');
  final page = pageRaw.clamp(0, 2);

  runApp(
    ProviderScope(
      overrides: [
        launchStoreProvider.overrideWithValue(
          MemoryLaunchStore(
            languageSeen: true,
            onboardingSeen: false,
            locale: locale.languageCode,
          ),
        ),
        sessionStoreProvider.overrideWithValue(MemorySessionStore()),
      ],
      child: MaterialApp(
        locale: locale,
        builder: (context, child) {
          return Directionality(
            textDirection: locale.languageCode == 'ar'
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: OnboardingScreen(initialPage: page),
      ),
    ),
  );
}
