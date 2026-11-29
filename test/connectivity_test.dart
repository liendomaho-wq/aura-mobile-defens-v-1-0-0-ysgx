import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/services/android_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AndroidBridge.getNetworkPostureStatus retorne fallback en testing', () async {
    final status = await AndroidBridge.getNetworkPostureStatus();
    expect(status, isNotNull);
    expect(status.containsKey('isDeviceSecure'), isTrue);
    expect(status.containsKey('privateDnsMode'), isTrue);
  });

  test('AndroidBridge.inspectTlsCertificate retorne fallback de tls', () async {
    final res = await AndroidBridge.inspectTlsCertificate('google.com');
    expect(res, isNotNull);
    expect(res['success'], isTrue);
    expect(res['domain'], equals('google.com'));
  });
}