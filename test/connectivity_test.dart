import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/services/android_bridge.dart';
import 'package:aura_mobile_defense/logic/wifi_security.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sin canal nativo no se fabrica postura de red saludable', () async {
    final status = await AndroidBridge.getNetworkPostureStatus();
    expect(status['available'], isFalse);
    expect(status['error'], isNotEmpty);
    expect(status['wifiSSID'], isNot(equals('Entorno Seguro')));
    expect(status.containsKey('isDeviceSecure'), isFalse);
    expect(status['wifiSecurity'], isNot(equals('WPA2/WPA3 Protegida')));
  });

  test('sin canal nativo TLS no inventa certificado Fallback CA', () async {
    final res = await AndroidBridge.inspectTlsCertificate('google.com');
    expect(res['success'], isFalse);
    expect(res['error'], isNotEmpty);
    expect(res['sha256Fingerprint'], isNot(equals('FALLBACK-TEST-FINGERPRINT')));
    expect(res['issuer'], isNot(equals('CN=Fallback CA')));
    expect(res['daysRemaining'], isNot(equals(90)));
  });

  test('sin canal nativo las reglas DNS no inventan conteo integrado', () async {
    final rules = await AndroidBridge.getVpnRules();
    expect(rules['available'], isFalse);
    expect(rules['builtInCount'], isNot(equals(65)));
  });

  test('parseo honesto de seguridad Wi-Fi', () {
    expect(WifiSecurityParser.fromAndroidSecurityType(0), 'Abierta');
    expect(WifiSecurityParser.fromAndroidSecurityType(1), 'WEP');
    expect(WifiSecurityParser.fromAndroidSecurityType(2), 'WPA2');
    expect(WifiSecurityParser.fromAndroidSecurityType(4), 'WPA3');
    expect(WifiSecurityParser.fromAndroidSecurityType(-1), 'Desconocido');
    expect(WifiSecurityParser.fromAndroidSecurityType(null), 'Desconocido');
    expect(WifiSecurityParser.fromCapabilities('[ESS]'), 'Abierta');
    expect(WifiSecurityParser.fromCapabilities('[WEP][ESS]'), 'WEP');
    expect(WifiSecurityParser.fromCapabilities('[WPA2-PSK-CCMP][ESS]'), 'WPA2');
    expect(WifiSecurityParser.fromCapabilities('[WPA3-SAE-CCMP][ESS]'), 'WPA3');
    expect(
      WifiSecurityParser.resolve(securityType: -1, capabilities: null),
      'Desconocido',
    );
    expect(
      WifiSecurityParser.isFabricatedProtectedLabel('WPA2/WPA3 Protegida'),
      isTrue,
    );
    expect(
      WifiSecurityParser.isFabricatedProtectedLabel(
        WifiSecurityParser.fromCapabilities('[ESS]'),
      ),
      isFalse,
    );
  });
}
