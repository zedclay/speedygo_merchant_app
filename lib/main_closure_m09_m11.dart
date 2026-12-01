import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speedygo_merchant_app/app/app.dart';
import 'package:speedygo_merchant_app/app/router/app_router.dart';
import 'package:speedygo_merchant_app/core/navigation/app_routes.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_controller.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_state.dart';

/// Lean M09/M11 native entry — avoids integration_test rebuild peak.
///
/// ```
/// flutter run -d <UDID> -t lib/main_closure_m09_m11.dart \
///   --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1 \
///   --dart-define=SPEEDYGO_DEV_OTP_FILE=$HOME/.speedygo/dev/otp-last
/// ```
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: _ClosureM09M11App()));
}

class _ClosureM09M11App extends ConsumerStatefulWidget {
  const _ClosureM09M11App();

  @override
  ConsumerState<_ClosureM09M11App> createState() => _ClosureM09M11AppState();
}

class _ClosureM09M11AppState extends ConsumerState<_ClosureM09M11App> {
  static const _phoneLocal = String.fromEnvironment(
    'CLOSURE_MERCHANT_PHONE',
    defaultValue: '550000071',
  );
  static const _otpFile = String.fromEnvironment(
    'SPEEDYGO_DEV_OTP_FILE',
    defaultValue: '/Users/mac/.speedygo/dev/otp-last',
  );
  static const _phaseFile = String.fromEnvironment(
    'CLOSURE_PHASE_FILE',
    defaultValue: '/tmp/closure_m09_m11_phase.txt',
  );
  static const _productId = String.fromEnvironment(
    'CLOSURE_PRODUCT_ID',
    defaultValue: '',
  );

  var _started = false;

  @override
  Widget build(BuildContext context) {
    ref.listen<SessionState>(sessionControllerProvider, (prev, next) {
      if (_started) return;
      if (next.phase == SessionPhase.ready) {
        _started = true;
        unawaited(_runFlow());
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_started) return;
      final phase = ref.read(sessionControllerProvider).phase;
      if (phase == SessionPhase.ready) {
        _started = true;
        unawaited(_runFlow());
      } else if (phase == SessionPhase.signedOut ||
          phase == SessionPhase.awaitingOtp) {
        _started = true;
        unawaited(_loginThenRun());
      }
    });
    return const SpeedyGoApp();
  }

  Future<void> _loginThenRun() async {
    _writePhase('login');
    await Future<void>.delayed(const Duration(seconds: 3));
    final session = ref.read(sessionControllerProvider.notifier);
    try {
      await session.setLocale('fr');
    } catch (_) {}
    try {
      await session.completeOnboarding();
    } catch (_) {}
    await Future<void>.delayed(const Duration(seconds: 2));
    final before = DateTime.now().subtract(const Duration(seconds: 1));
    try {
      await session.requestOtp(_phoneLocal);
    } catch (_) {
      _writePhase('login-otp-request-failed');
    }
    final otp = await _waitOtp(before);
    if (otp != null) {
      try {
        await session.verifyOtp(otp);
      } catch (_) {
        _writePhase('login-otp-verify-failed');
      }
    }
    for (var i = 0; i < 90; i++) {
      final phase = ref.read(sessionControllerProvider).phase;
      if (phase == SessionPhase.ready) {
        await _runFlow();
        return;
      }
      if (phase == SessionPhase.resolvingAccess) {
        try {
          await session.markAccessReady();
        } catch (_) {}
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    _writePhase('login-timeout');
  }

  Future<String?> _waitOtp(DateTime after) async {
    final file = File(_otpFile);
    for (var i = 0; i < 60; i++) {
      if (file.existsSync() && !file.lastModifiedSync().isBefore(after)) {
        final otp = file.readAsStringSync().trim();
        if (RegExp(r'^\d{4,8}$').hasMatch(otp)) return otp;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return null;
  }

  Future<void> _runFlow() async {
    await Future<void>.delayed(const Duration(seconds: 4));
    final router = ref.read(appRouterProvider);

    _writePhase('home');
    router.go(AppRoutes.home);
    await Future<void>.delayed(const Duration(seconds: 4));

    // M11 path A — store availability
    _writePhase('store-availability');
    router.go(AppRoutes.storeAvailability);
    await Future<void>.delayed(const Duration(seconds: 8));

    // M11 path B — bulk catalog availability
    _writePhase('bulk-availability');
    router.go(AppRoutes.catalogBulkAvailability);
    await Future<void>.delayed(const Duration(seconds: 8));

    // M09 — product editor (selling-unit is a pushed Material route from editor)
    if (_productId.isNotEmpty) {
      _writePhase('product-editor');
      router.go(AppRoutes.catalogProductEdit(_productId));
      await Future<void>.delayed(const Duration(seconds: 10));
    } else {
      _writePhase('catalog');
      router.go(AppRoutes.catalog);
      await Future<void>.delayed(const Duration(seconds: 8));
    }

    _writePhase('done');
  }

  void _writePhase(String phase) {
    try {
      File(_phaseFile).writeAsStringSync(
        '$phase\n${DateTime.now().toUtc().toIso8601String()}\n',
      );
      final audit = File(
        '/Users/mac/Downloads/speedygo_project/docs/audits/2026-11-23/CUSTOMER_MERCHANT_UI_CLOSURE/logs/m09_m11_phase.txt',
      );
      audit.parent.createSync(recursive: true);
      audit.writeAsStringSync(
        '$phase\n${DateTime.now().toUtc().toIso8601String()}\n',
      );
    } catch (_) {}
  }
}
