import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/models/defense_models.dart';

void main() {
  group('AppAuditItem Model Tests', () {
    test('should parse correctly from Map', () {
      final map = {
        'packageName': 'com.test.sideloaded',
        'appName': 'Test Sideload App',
        'versionName': '2.1.0',
        'targetSdk': 28,
        'installerName': 'APK Externo / Sideload',
        'sha256Signature': 'AA:BB:CC',
        'isSideloaded': true,
        'riskScore': 75,
        'permissions': ['android.permission.CAMERA', 'android.permission.RECORD_AUDIO'],
        'riskReasons': ['Instalada fuera de tiendas verificadas (+25)'],
        'hasAccessibility': true,
        'isDeviceAdmin': true,
      };

      final item = AppAuditItem.fromMap(map);

      expect(item.packageName, 'com.test.sideloaded');
      expect(item.appName, 'Test Sideload App');
      expect(item.versionName, '2.1.0');
      expect(item.targetSdk, 28);
      expect(item.sha256Signature, 'AA:BB:CC');
      expect(item.isSideloaded, isTrue);
      expect(item.riskScore, 75);
      expect(item.permissions.length, 2);
      expect(item.riskReasons.length, 1);
      expect(item.hasAccessibility, isTrue);
      expect(item.isDeviceAdmin, isTrue);
    });

    test('should handle missing fields safely', () {
      final map = <String, dynamic>{};
      final item = AppAuditItem.fromMap(map);

      expect(item.packageName, '');
      expect(item.appName, 'Unknown App');
      expect(item.isSideloaded, isFalse);
      expect(item.riskScore, 0);
      expect(item.permissions, isEmpty);
      expect(item.hasAccessibility, isFalse);
      expect(item.isDeviceAdmin, isFalse);
    });
  });
}
