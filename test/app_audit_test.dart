import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/models/defense_models.dart';
import 'package:aura_mobile_defense/logic/app_audit_scoring.dart';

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
        'grantedPermissions': ['android.permission.CAMERA'],
        'declaredOnlyPermissions': ['android.permission.RECORD_AUDIO'],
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
      expect(item.grantedPermissions, ['android.permission.CAMERA']);
      expect(item.declaredOnlyPermissions, ['android.permission.RECORD_AUDIO']);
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
      expect(item.grantedPermissions, isEmpty);
      expect(item.hasAccessibility, isFalse);
      expect(item.isDeviceAdmin, isFalse);
    });
  });

  group('Granted vs declared permission audit', () {
    test('REQUESTED_PERMISSION_GRANTED distingue concedido y declarado', () {
      const grantedFlag = 2;
      final classified = AppAuditScoring.classify(
        requested: [
          'android.permission.CAMERA',
          'android.permission.INTERNET',
          'android.permission.RECORD_AUDIO',
        ],
        flags: [grantedFlag, grantedFlag, 0],
      );

      expect(classified.length, 2);
      expect(classified[0].name, 'android.permission.CAMERA');
      expect(classified[0].granted, isTrue);
      expect(classified[1].name, 'android.permission.RECORD_AUDIO');
      expect(classified[1].granted, isFalse);
      expect(
        AppAuditScoring.permissionLabel(classified[0]),
        contains('concedido'),
      );
      expect(
        AppAuditScoring.permissionLabel(classified[1]),
        contains('declarado'),
      );
    });

    test('el riesgo pondera más un permiso concedido que uno solo declarado', () {
      final granted = AppAuditScoring.calculateRiskScore(
        permissions: const [
          PermissionGrant(name: 'android.permission.CAMERA', granted: true),
        ],
        isSideloaded: false,
        hasAccessibility: false,
        isDeviceAdmin: false,
        targetSdk: 34,
      );
      final declared = AppAuditScoring.calculateRiskScore(
        permissions: const [
          PermissionGrant(name: 'android.permission.CAMERA', granted: false),
        ],
        isSideloaded: false,
        hasAccessibility: false,
        isDeviceAdmin: false,
        targetSdk: 34,
      );
      expect(granted, greaterThan(declared));
    });
  });
}
