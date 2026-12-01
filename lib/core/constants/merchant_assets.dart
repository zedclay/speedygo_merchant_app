/// Flutter asset paths for Merchant branding (never absolute Mac paths).
class MerchantAssets {
  const MerchantAssets._();

  static const logo = 'assets/images/logo merchent.png';
  static const onboardingReceive = 'assets/onboarding/merchant_01_receive.json';
  static const onboardingPrepare = 'assets/onboarding/merchant_02_prepare.json';
  static const onboardingBusiness = 'assets/onboarding/merchant_03_handover.json';
  static const onboardingReceivePng = 'assets/images/onboardin1.png';
  static const onboardingPreparePng = 'assets/images/onboardin2.png';
  static const onboardingBusinessPng = 'assets/images/onboardin3.png';

  static const onboardingPages = [
    onboardingReceive,
    onboardingPrepare,
    onboardingBusiness,
  ];
}
