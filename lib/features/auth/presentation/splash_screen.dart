import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speedygo_merchant_app/app/theme/app_theme.dart';
import 'package:speedygo_merchant_app/core/constants/app_strings.dart';
import 'package:speedygo_merchant_app/core/constants/merchant_assets.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_controller.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_providers.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_state.dart';
import 'package:speedygo_merchant_app/features/auth/presentation/splash_backdrop.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  var _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      _bootstrap();
    });
  }

  /// Keep [SessionPhase.boot] (and this route) until brand hold + restore.
  /// Restore must not run in parallel with the hold — that left boot early and
  /// redirected away before the splash could paint meaningfully.
  Future<void> _bootstrap() async {
    final min = ref.read(splashMinDurationProvider);
    if (min > Duration.zero) {
      await Future<void>.delayed(min);
    }
    if (!mounted) return;
    await ref.read(sessionControllerProvider.notifier).restore();
  }

  @override
  Widget build(BuildContext context) {
    final animate = ref.watch(splashAnimateProvider);
    final size = MediaQuery.sizeOf(context);
    final logoWidth = (size.width * 0.62).clamp(180.0, 280.0);

    return Scaffold(
      key: const Key('merchant-splash'),
      backgroundColor: AppColors.primary,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(
            painter: MerchantSplashBackdropPainter(),
            child: SizedBox.expand(),
          ),
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 3),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: SizedBox(
                    width: logoWidth,
                    child: AspectRatio(
                      aspectRatio: 1774 / 887,
                      child: Image.asset(
                        MerchantAssets.logo,
                        key: const Key('merchant-splash-logo'),
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                        alignment: Alignment.center,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    AppStrings.splashTagline,
                    key: const Key('merchant-splash-tagline'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.onPrimary.withValues(alpha: 0.95),
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                    ),
                  ),
                ),
                const Spacer(flex: 2),
                if (animate)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 36),
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        key: Key('merchant-splash-loader'),
                        strokeWidth: 2.4,
                        color: AppColors.onPrimary,
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 64),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// M01 — initial language picker shown before onboarding.
/// Card-based design aligns with LanguageSettingsScreen (post-auth).
/// NOTE: merchant AppStrings are static-const French; locale is stored for
/// future bilingual support but UI copy does not switch at runtime (PARTIAL).
class LanguageScreen extends ConsumerStatefulWidget {
  const LanguageScreen({super.key});

  @override
  ConsumerState<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends ConsumerState<LanguageScreen> {
  String _selected = 'fr';

  Future<void> _confirm() async {
    await ref
        .read(sessionControllerProvider.notifier)
        .setLocale(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = ref.watch(sessionControllerProvider);
    final busy = session.busy;
    return Scaffold(
      key: const Key('merchant-language'),
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Langue / اللغة',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Choisissez la langue de l\u2019interface.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 28),
              _LangCard(
                key: const Key('merchant-language-fr'),
                glyph: 'A',
                title: 'Français',
                subtitle: 'Interface en français',
                selected: _selected == 'fr',
                onTap: busy ? null : () => setState(() => _selected = 'fr'),
              ),
              const SizedBox(height: 12),
              _LangCard(
                key: const Key('merchant-language-ar'),
                glyph: 'أ',
                title: 'العربية',
                subtitle: 'واجهة بالعربية',
                selected: _selected == 'ar',
                onTap: busy ? null : () => setState(() => _selected = 'ar'),
              ),
              const Spacer(),
              if (session.errorMessage != null) ...[
                Text(
                  session.errorMessage!,
                  key: const Key('merchant-language-error'),
                  style: TextStyle(color: theme.colorScheme.error),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
              ],
              FilledButton(
                key: const Key('merchant-language-confirm'),
                onPressed: busy ? null : _confirm,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: busy
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Continuer / متابعة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LangCard extends StatelessWidget {
  const _LangCard({
    super.key,
    required this.glyph,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String glyph;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primaryFixed,
                child: Text(
                  glyph,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: selected ? AppColors.primary : AppColors.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RestoreScreen extends ConsumerWidget {
  const RestoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final retryable = session.phase == SessionPhase.restoreRetryable;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 48),
              Text(
                retryable ? AppStrings.restoreOffline : AppStrings.restoreTitle,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Text(
                session.errorMessage ??
                    (retryable
                        ? AppStrings.restoreOffline
                        : AppStrings.restoreLoading),
              ),
              const Spacer(),
              if (retryable)
                FilledButton(
                  onPressed: () => ref
                      .read(sessionControllerProvider.notifier)
                      .retryRestore(),
                  child: const Text(AppStrings.restoreRetry),
                ),
              TextButton(
                onPressed: () => ref
                    .read(sessionControllerProvider.notifier)
                    .invalidateLocalSession(),
                child: const Text(AppStrings.restoreOtherAccount),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
