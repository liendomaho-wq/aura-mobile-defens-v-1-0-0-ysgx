class PermissionGrant {
  final String name;
  final bool granted;
  final bool grantKnown;

  const PermissionGrant({
    required this.name,
    required this.granted,
    this.grantKnown = true,
  });
}

class AppAuditScoring {
  static const List<String> sensitivePermissions = [
    'android.permission.CAMERA',
    'android.permission.RECORD_AUDIO',
    'android.permission.ACCESS_FINE_LOCATION',
    'android.permission.ACCESS_BACKGROUND_LOCATION',
    'android.permission.READ_SMS',
    'android.permission.RECEIVE_SMS',
    'android.permission.SEND_SMS',
    'android.permission.READ_CONTACTS',
    'android.permission.READ_CALL_LOG',
    'android.permission.REQUEST_INSTALL_PACKAGES',
    'android.permission.SYSTEM_ALERT_WINDOW',
    'android.permission.BIND_ACCESSIBILITY_SERVICE',
    'android.permission.MANAGE_EXTERNAL_STORAGE',
    'android.permission.READ_EXTERNAL_STORAGE',
  ];

  static List<PermissionGrant> classify({
    required List<String> requested,
    List<int>? flags,
    int grantedFlag = 2,
  }) {
    final out = <PermissionGrant>[];
    for (var i = 0; i < requested.length; i++) {
      final name = requested[i];
      if (!sensitivePermissions.contains(name)) continue;
      final grantKnown = flags != null && i < flags.length;
      final granted = grantKnown && (flags[i] & grantedFlag) != 0;
      out.add(PermissionGrant(
        name: name,
        granted: granted,
        grantKnown: grantKnown,
      ));
    }
    return out;
  }

  static int calculateRiskScore({
    required List<PermissionGrant> permissions,
    required bool isSideloaded,
    required bool hasAccessibility,
    required bool isDeviceAdmin,
    required int targetSdk,
  }) {
    var score = 5;
    if (isSideloaded) score += 25;
    if (hasAccessibility) score += 30;
    if (isDeviceAdmin) score += 20;
    if (targetSdk < 29) score += 15;

    int weight(String name, int grantedWeight, int declaredWeight) {
      final match = permissions.where((p) => p.name == name);
      if (match.isEmpty) return 0;
      return match.any((p) => p.granted) ? grantedWeight : declaredWeight;
    }

    score += weight('android.permission.REQUEST_INSTALL_PACKAGES', 15, 6);
    score += weight('android.permission.SYSTEM_ALERT_WINDOW', 15, 6);
    final sms = permissions.where((p) =>
        p.name == 'android.permission.READ_SMS' ||
        p.name == 'android.permission.RECEIVE_SMS');
    if (sms.any((p) => p.granted)) {
      score += 15;
    } else if (sms.isNotEmpty) {
      score += 6;
    }
    score += weight('android.permission.RECORD_AUDIO', 10, 4);
    score += weight('android.permission.CAMERA', 10, 4);
    score += weight('android.permission.ACCESS_BACKGROUND_LOCATION', 15, 6);
    return score.clamp(0, 100);
  }

  static String permissionLabel(PermissionGrant permission) {
    final short = permission.name.replaceAll('android.permission.', '');
    if (!permission.grantKnown) return '$short · estado desconocido';
    return permission.granted ? '$short · concedido' : '$short · declarado';
  }
}
