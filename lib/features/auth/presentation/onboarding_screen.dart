import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';
import 'package:speedygo_merchant_app/app/theme/app_theme.dart';
import 'package:speedygo_merchant_app/core/constants/app_strings.dart';
import 'package:speedygo_merchant_app/core/constants/merchant_assets.dart';
import 'package:speedygo_merchant_app/core/widgets/merchant_primary_button.dart';
import 'package:speedygo_merchant_app/features/auth/application/session_controller.dart';

class _OnboardingPage {
  const _OnboardingPage({
    required this.asset,
    required this.title,
    required this.body,
    required this.alt,
  });

  final String asset;
  final String title;
  final String body;
  final String alt;
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.initialPage = 0});

  final int initialPage;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with TickerProviderStateMixin {
  static const _paper = Color(0xFFFCFDF9);
  static const _ink = Color(0xFF142540);
  static const _muted = Color(0xFF64718A);
  static const _posterFrame = 120 / 300;

  late final PageController _controller;
  late int _index;
  var _completing = false;
  late final AnimationController _lottie0;
  late final AnimationController _lottie1;
  late final AnimationController _lottie2;

  List<_OnboardingPage> get _pages => [
        _OnboardingPage(
          asset: MerchantAssets.onboardingReceive,
          title: AppStrings.onboardingPage1Title,
          body: AppStrings.onboardingPage1Body,
          alt: AppStrings.onboardingPage1Alt,
        ),
        _OnboardingPage(
          asset: MerchantAssets.onboardingPrepare,
          title: AppStrings.onboardingPage2Title,
          body: AppStrings.onboardingPage2Body,
          alt: AppStrings.onboardingPage2Alt,
        ),
        _OnboardingPage(
          asset: MerchantAssets.onboardingBusiness,
          title: AppStrings.onboardingPage3Title,
          body: AppStrings.onboardingPage3Body,
          alt: AppStrings.onboardingPage3Alt,
        ),
      ];

  List<AnimationController> get _lotties => [_lottie0, _lottie1, _lottie2];

  @override
  void initState() {
    super.initState();
    _index = widget.initialPage.clamp(0, 2);
    _controller = PageController(initialPage: _index);
    _lottie0 = AnimationController(vsync: this);
    _lottie1 = AnimationController(vsync: this);
    _lottie2 = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    for (final c in _lotties) {
      c.dispose();
    }
    _controller.dispose();
    super.dispose();
  }

  void _sync(int index, {required bool reduceMotion}) {
    for (var i = 0; i < _lotties.length; i++) {
      final c = _lotties[i];
      if (i != index) {
        c.stop();
        continue;
      }
      if (c.duration == null) continue;
      if (reduceMotion) {
        c.value = _posterFrame.clamp(0.0, 1.0);
        c.stop();
      } else if (!c.isAnimating) {
        c.repeat();
      }
    }
  }

  Future<void> _complete() async {
    if (_completing) return;
    final session = ref.read(sessionControllerProvider);
    if (session.busy || session.onboardingSeen) return;
    setState(() => _completing = true);
    await ref.read(sessionControllerProvider.notifier).completeOnboarding();
    if (!mounted) return;
    final after = ref.read(sessionControllerProvider);
    if (!after.onboardingSeen) {
      setState(() => _completing = false);
    }
  }

  void _go(int page, {required bool reduceMotion}) {
    if (page < 0 || page >= _pages.length) return;
    if (reduceMotion) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    final last = _index == _pages.length - 1;
    final busy = session.busy || _completing;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sync(_index, reduceMotion: reduceMotion);
    });

    return Scaffold(
      key: const Key('merchant-onboarding'),
      backgroundColor: _paper,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
              child: Row(
                children: [
                  Image.asset(
                    MerchantAssets.logo,
                    height: 28,
                    errorBuilder: (_, __, ___) => Text(
                      AppStrings.brandName,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const Spacer(),
                  if (!last)
                    TextButton(
                      key: const Key('merchant-onboarding-skip'),
                      onPressed: busy ? null : _complete,
                      child: Text(AppStrings.onboardingSkip),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                key: const Key('merchant-onboarding-pager'),
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (value) {
                  setState(() => _index = value);
                  _sync(value, reduceMotion: reduceMotion);
                },
                itemBuilder: (context, index) {
                  final page = _pages[index];
                  final lottie = _lotties[index];
                  return Semantics(
                    label:
                        '${AppStrings.onboardingPageSemantics} ${index + 1}. ${page.alt}',
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          key: Key('merchant-onboarding-scroll-$index'),
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight - 8,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                  height: (constraints.maxHeight * 0.48).clamp(
                                    180.0,
                                    400.0,
                                  ),
                                  child: Lottie.asset(
                                    page.asset,
                                    key: Key('merchant-onboarding-lottie-$index'),
                                    controller: lottie,
                                    fit: BoxFit.contain,
                                    onLoaded: (composition) {
                                      lottie.duration = composition.duration;
                                      if (!mounted) return;
                                      if (index == _index) {
                                        _sync(
                                          index,
                                          reduceMotion: reduceMotion,
                                        );
                                      } else {
                                        lottie
                                          ..value = 0
                                          ..stop();
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  page.title,
                                  key: Key('merchant-onboarding-title-$index'),
                                  textAlign: TextAlign.start,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        color: _ink,
                                        fontWeight: FontWeight.w800,
                                        height: 1.15,
                                      ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  page.body,
                                  key: Key('merchant-onboarding-body-$index'),
                                  textAlign: TextAlign.start,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyLarge
                                      ?.copyWith(color: _muted),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                8,
                24,
                bottomInset > 0 ? 12 : 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (_index > 0)
                        IconButton(
                          key: const Key('merchant-onboarding-back'),
                          onPressed: busy
                              ? null
                              : () => _go(
                                    _index - 1,
                                    reduceMotion: reduceMotion,
                                  ),
                          icon: Icon(
                            rtl ? Icons.arrow_forward : Icons.arrow_back,
                          ),
                        )
                      else
                        const SizedBox(width: 48),
                      Expanded(
                        child: Row(
                          key: const Key('merchant-onboarding-dots'),
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(_pages.length, (i) {
                            final active = i == _index;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              height: 8,
                              width: active ? 22 : 8,
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.primary
                                    : AppColors.outlineVariant,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                  const SizedBox(height: 16),
                  MerchantPrimaryButton(
                    key: const Key('merchant-onboarding-primary'),
                    label: last
                        ? AppStrings.onboardingStart
                        : AppStrings.onboardingNext,
                    loading: busy && last,
                    onPressed: busy
                        ? null
                        : () {
                            if (last) {
                              _complete();
                            } else {
                              _go(
                                _index + 1,
                                reduceMotion: reduceMotion,
                              );
                            }
                          },
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('merchant-onboarding-existing'),
                    onPressed: busy ? null : _complete,
                    child: Text(AppStrings.onboardingHaveAccount),
                  ),
                  if (kDebugMode)
                    TextButton(
                      key: const Key('merchant-onboarding-qa-reset'),
                      onPressed: () async {
                        await ref
                            .read(sessionControllerProvider.notifier)
                            .resetOnboardingForQa();
                        if (mounted) setState(() => _completing = false);
                      },
                      child: const Text('QA reset onboarding'),
                    ),
                  if (session.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      session.errorMessage!,
                      key: const Key('merchant-onboarding-error'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

