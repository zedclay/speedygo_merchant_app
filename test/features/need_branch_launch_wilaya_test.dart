import 'package:flutter_test/flutter_test.dart';
import 'package:speedygo_merchant_app/core/config/merchant_launch_area_config.dart';
import 'package:speedygo_merchant_app/features/access/data/map_config.dart';

void main() {
  test('MerchantLaunchAreaConfig suggests wilaya 22 (SBA) without inventing commune', () {
    expect(MerchantLaunchAreaConfig.suggestedWilayaCode, '22');
    expect(MerchantLaunchAreaConfig.explorationLatitude, 35.1939);
    expect(MerchantLaunchAreaConfig.explorationLongitude, -0.6417);
    // Camera defaults align with launch centre — never a confirmed pin by itself.
    expect(MerchantMapConfig.explorationLatitude, MerchantLaunchAreaConfig.explorationLatitude);
    expect(MerchantMapConfig.explorationLongitude, MerchantLaunchAreaConfig.explorationLongitude);
  });
}
