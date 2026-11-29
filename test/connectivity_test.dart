import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/services/android_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AndroidBridge.getNetworkPostureStatus retorne fallback en testing', () async {
    final status = await AndroidBridge.getNetworkPostureStatus();
    expect(status, isNotNull);
    expect(status.containsKey('isDeviceSecure'), isTrue);
    expect(status.containsKey('privateDnsMode'), isTrue);
    expect(status.containsKey('httpProxy'), isTrue);
  });

  test('AndroidBridge.inspectTlsCertificate retorne fallback de tls', () async {
    final res = await AndroidBridge.inspectTlsCertificate('google.com');
    expect(res, isNotNull);
    expect(res['success'], isTrue);
    expect(res['domain'], equals('google.com'));
    expect(res.containsKey('sha256Fingerprint'), isTrue);
  });

  test('AndroidBridge.getVpnRules retorne fallback limpio', () async {
    final rules = await AndroidBridge.getVpnRules();
    expect(rules['upstreamDns'], equals('1.1.1.1'));
  });
}
