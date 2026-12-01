import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:speedygo_merchant_app/app/theme/app_theme.dart';
import 'package:speedygo_merchant_app/core/constants/app_strings.dart';
import 'package:speedygo_merchant_app/core/widgets/merchant_ui.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_controller.dart';

/// Post-auth language picker aligned with `merchant_language_french`.
/// Catalog/product copy is never rewritten — UI locale only.
class LanguageSettingsScreen extends ConsumerStatefulWidget {
  const LanguageSettingsScreen({super.key, this.initialLocale});

  /// Optional seed for UAT harnesses before session restore settles.
  final String? initialLocale;

  @override
  ConsumerState<LanguageSettingsScreen> createState() =>
      _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState
    extends ConsumerState<LanguageSettingsScreen> {
  late String _selected;

  @override
  void initState() {
    super.initState();
    final seeded = widget.initialLocale;
    final fromSession = ref.read(sessionControllerProvider).locale;
    _selected = (seeded == 'ar' || fromSession == 'ar') ? 'ar' : 'fr';
    // Session restore is async — sync selection once locale is loaded.
    ref.listenManual(sessionControllerProvider, (prev, next) {
      final code = next.locale == 'ar' ? 'ar' : 'fr';
      if (code != _selected && mounted) {
        setState(() => _selected = code);
      }
    });
  }

  Future<void> _apply() async {
    final current = ref.read(sessionControllerProvider).locale == 'ar'
        ? 'ar'
        : 'fr';
    if (_selected == current) {
      if (mounted) context.pop();
      return;
    }
    await ref.read(sessionControllerProvider.notifier).setLocale(_selected);
    if (!mounted) return;
    final err = ref.read(sessionControllerProvider).errorMessage;
    if (err == null) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = ref.watch(sessionControllerProvider);
    final busy = session.busy;

    return MerchantScaffold(
      title: AppStrings.languageSettingsTitle,
      centerTitle: true,
      titleStyle: theme.textTheme.headlineSmall?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: AppColors.primary,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              key: const Key('language-settings-screen'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  AppStrings.languageSettingsChoose,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                _LanguageOptionCard(
                  key: const Key('language-option-fr'),
                  selected: _selected == 'fr',
                  glyph: 'A',
                  title: AppStrings.languageSettingsFrench,
                  subtitle: AppStrings.languageSettingsFrenchHint,
                  onTap: busy ? null : () => setState(() => _selected = 'fr'),
                ),
                const SizedBox(height: 12),
                _LanguageOptionCard(
                  key: const Key('language-option-ar'),
                  selected: _selected == 'ar',
                  glyph: 'أ',
                  title: AppStrings.languageSettingsArabic,
                  subtitle: AppStrings.languageSettingsArabicHint,
                  onTap: busy ? null : () => setState(() => _selected = 'ar'),
                ),
                const SizedBox(height: 28),
                Text(
                  AppStrings.languageSettingsPreview.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 12),
                _LocalePreviewSkeleton(rtl: _selected == 'ar'),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppStrings.languageSettingsNote,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                if (session.errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    session.errorMessage!,
                    key: const Key('language-settings-error'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: const Key('language-settings-apply'),
                  onPressed: busy ? null : _apply,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          AppStrings.languageSettingsApply,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: AppColors.onPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageOptionCard extends StatelessWidget {
  const _LanguageOptionCard({
    super.key,
    required this.selected,
    required this.glyph,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final String glyph;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(MerchantLayout.radiusCard),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(MerchantLayout.radiusCard),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MerchantLayout.radiusCard),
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

class _LocalePreviewSkeleton extends StatelessWidget {
  const _LocalePreviewSkeleton({required this.rtl});

  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final bar = Align(
      alignment: rtl ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        height: 10,
        width: 120,
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
    Widget row() => Row(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: rtl
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 8,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 6),
                  FractionallySizedBox(
                    widthFactor: 0.55,
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(MerchantLayout.radiusCard),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        children: [
          bar,
          const SizedBox(height: 14),
          row(),
          const SizedBox(height: 12),
          row(),
        ],
      ),
    );
  }
}
