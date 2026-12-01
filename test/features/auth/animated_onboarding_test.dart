import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:speedygo_merchant_app/core/storage/session_store.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/auth/presentation/onboarding_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('merchant onboarding shows Lottie and skip completes once',
      (tester) async {
    final launch = MemoryLaunchStore(onboardingSeen: false, languageSeen: true);
    final container = ProviderContainer(
      overrides: [launchStoreProvider.overrideWithValue(launch)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('merchant-onboarding')), findsOneWidget);
    expect(find.byType(Lottie), findsWidgets);

    await tester.tap(find.byKey(const Key('merchant-onboarding-skip')));
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(launch.onboardingSeen, isTrue);
  });
}
