import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/models/defense_models.dart';
import 'package:aura_mobile_defense/services/android_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('telemetría sin canal nativo no fabrica score 92 ni Safe Mode', () async {
    final data = await AndroidBridge.getSystemTelemetry();
    expect(data['available'], isFalse);
    expect(data['error'], isNotEmpty);
    expect(data['threatScore'], isNot(equals(92)));
    expect(data['nodesMonitored'], isNot(equals(128)));
    expect(data['securityPatch'], isNot(equals('Android Safe Mode')));
    expect(data['checks'], isNull);
  });

  test('SecurityPosture inicial no muestra score fabricado 92', () {
    final initial = SecurityPosture.initial();
    expect(initial.available, isFalse);
    expect(initial.score, isNot(equals(92)));
    expect(initial.checks.any((c) => c.ok && c.title.contains('PIN')), isFalse);
  });

  test('SecurityPosture.fromTelemetry respeta estado no disponible', () {
    final posture = SecurityPosture.fromTelemetry({
      'available': false,
      'error': 'Motor nativo ausente',
    });
    expect(posture.available, isFalse);
    expect(posture.score, 0);
    expect(posture.error, contains('Motor nativo'));
  });

  test('PulseTelemetry.unavailable no usa 128 nodos inventados', () {
    final pulse = PulseTelemetry.unavailable();
    expect(pulse.nodesMonitored, 0);
    expect(pulse.integrityScore, 0);
    expect(pulse.status, 'UNAVAILABLE');
  });
}
