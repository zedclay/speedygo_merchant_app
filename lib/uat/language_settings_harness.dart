import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speedygo_merchant_app/app/theme/app_theme.dart';
import 'package:speedygo_merchant_app/core/storage/session_store.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_controller.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/shell/language_settings_screen.dart';

/// UAT: post-auth language settings only.
/// `flutter run -t lib/uat/language_settings_harness.dart -d chrome --web-port 5181`
/// `flutter run -t lib/uat/language_settings_harness.dart -d DEVICE --dart-define=UAT_LOCALE=ar`
void main() {
  const localeCode = String.fromEnvironment('UAT_LOCALE', defaultValue: 'fr');
  const code = localeCode == 'ar' ? 'ar' : 'fr';

  runApp(
    ProviderScope(
      overrides: [
        launchStoreProvider.overrideWithValue(
          MemoryLaunchStore(
            languageSeen: true,
            onboardingSeen: true,
            locale: code,
          ),
        ),
        sessionStoreProvider.overrideWithValue(MemorySessionStore()),
      ],
      child: _HarnessApp(localeCode: code),
    ),
  );
}

class _HarnessApp extends ConsumerStatefulWidget {
  const _HarnessApp({required this.localeCode});

  final String localeCode;

  @override
  ConsumerState<_HarnessApp> createState() => _HarnessAppState();
}

class _HarnessAppState extends ConsumerState<_HarnessApp> {
  var _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(sessionControllerProvider.notifier).restore();
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.localeCode;
    return MaterialApp(
      locale: Locale(code),
      theme: AppTheme.light(locale: Locale(code)),
      builder: (context, child) => Directionality(
        textDirection: code == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        child: child ?? const SizedBox.shrink(),
      ),
      home: _ready
          ? LanguageSettingsScreen(initialLocale: code)
          : const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
    );
  }
}
