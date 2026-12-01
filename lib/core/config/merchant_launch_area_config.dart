/// Launch-city geography for Merchant NeedBranch / map camera.
///
/// Configuration only — never auto-POSTed as a branch without commune + pin.
class MerchantLaunchAreaConfig {
  const MerchantLaunchAreaConfig._();

  /// Sidi Bel Abbès (wilaya catalogue code).
  static const suggestedWilayaCode = '22';

  /// Camera start only — never treated as a confirmed pin by itself.
  static const explorationLatitude = 35.1939;
  static const explorationLongitude = -0.6417;
  static const explorationZoom = 13.0;
}
