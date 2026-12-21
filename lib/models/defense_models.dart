enum DefenseStatus { optimal, warning, critical }

class PostureCheckItem {
  final String id;
  final String title;
  final String detail;
  final bool ok;
  final String actionType;

  const PostureCheckItem({
    required this.id,
    required this.title,
    required this.detail,
    required this.ok,
    this.actionType = 'none',
  });

  factory PostureCheckItem.fromMap(Map<dynamic, dynamic> map) {
    return PostureCheckItem(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      detail: map['detail']?.toString() ?? '',
      ok: map['ok'] == true,
      actionType: map['actionType']?.toString() ?? 'none',
    );
  }
}

class SecurityPosture {
  final int score;
  final DefenseStatus status;
  final int activeThreats;
  final bool vpnProtected;
  final bool systemIntegrity;
  final String securityPatch;
  final bool adbEnabled;
  final String privateDnsMode;
  final bool deviceSecure;
  final int totalQueries;
  final int blockedQueries;
  final List<PostureCheckItem> checks;

  const SecurityPosture({
    required this.score,
    required this.status,
    required this.activeThreats,
    required this.vpnProtected,
    required this.systemIntegrity,
    this.securityPatch = 'N/A',
    this.adbEnabled = false,
    this.privateDnsMode = 'off',
    this.deviceSecure = true,
    this.totalQueries = 0,
    this.blockedQueries = 0,
    this.checks = const [],
    this.available = true,
    this.error,
  });

  final bool available;
  final String? error;

  factory SecurityPosture.initial() {
    return const SecurityPosture(
      score: 0,
      status: DefenseStatus.warning,
      activeThreats: 0,
      vpnProtected: false,
      systemIntegrity: true,
      available: false,
      error: 'Leyendo telemetría nativa del dispositivo…',
      checks: [
        PostureCheckItem(
          id: 'pending',
          title: 'Telemetría nativa pendiente',
          detail: 'Esperando lectura real del motor Android',
          ok: false,
        ),
      ],
    );
  }

  factory SecurityPosture.unavailable(String error) {
    return SecurityPosture(
      score: 0,
      status: DefenseStatus.critical,
      activeThreats: 1,
      vpnProtected: false,
      systemIntegrity: true,
      available: false,
      error: error,
      checks: [
        PostureCheckItem(
          id: 'native',
          title: 'Motor nativo no disponible',
          detail: error,
          ok: false,
        ),
      ],
    );
  }

  factory SecurityPosture.fromTelemetry(Map<String, dynamic> data) {
    if (data['available'] == false) {
      return SecurityPosture.unavailable(
        data['error']?.toString() ??
            'La telemetría nativa no está disponible.',
      );
    }
    final rooted = data['isRooted'] == true;
    final score = (data['threatScore'] as num?)?.toInt() ?? 0;
    final rawChecks = (data['checks'] as List<dynamic>?) ?? const [];
    final checks = rawChecks
        .whereType<Map>()
        .map((m) => PostureCheckItem.fromMap(m))
        .toList();
    final failedChecks = checks.where((c) => !c.ok).length;
    final threats = rooted ? failedChecks + 1 : failedChecks;
    final status = (rooted || score < 60)
        ? DefenseStatus.critical
        : (score < 85 ? DefenseStatus.warning : DefenseStatus.optimal);

    return SecurityPosture(
      score: score.clamp(0, 100),
      status: status,
      activeThreats: threats,
      vpnProtected: data['vpnActive'] == true,
      systemIntegrity: !rooted,
      securityPatch: data['securityPatch']?.toString() ?? 'N/A',
      adbEnabled: data['adbEnabled'] == true,
      privateDnsMode: data['privateDnsMode']?.toString() ?? 'off',
      deviceSecure: data['deviceSecure'] != false,
      totalQueries: (data['totalQueries'] as num?)?.toInt() ?? 0,
      blockedQueries: (data['blockedQueries'] as num?)?.toInt() ?? 0,
      checks: checks,
      available: true,
    );
  }
}

class PulseTelemetry {
  final String status;
  final int integrityScore;
  final int activeThreats;
  final int nodesMonitored;
  final String vpnStatus;

  const PulseTelemetry({
    required this.status,
    required this.integrityScore,
    required this.activeThreats,
    required this.nodesMonitored,
    required this.vpnStatus,
  });

  factory PulseTelemetry.fromMap(Map<dynamic, dynamic> map) {
    return PulseTelemetry(
      status: map['status']?.toString() ?? 'STABLE',
      integrityScore: (map['integrityScore'] as num?)?.toInt() ?? 100,
      activeThreats: (map['activeThreats'] as num?)?.toInt() ?? 0,
      nodesMonitored: (map['nodesMonitored'] as num?)?.toInt() ?? 0,
      vpnStatus: map['vpnStatus']?.toString() ?? 'DISCONNECTED',
    );
  }

  factory PulseTelemetry.unavailable() {
    return const PulseTelemetry(
      status: 'UNAVAILABLE',
      integrityScore: 0,
      activeThreats: 0,
      nodesMonitored: 0,
      vpnStatus: 'DISCONNECTED',
    );
  }
}

class DnsLogItem {
  final String id;
  final String domain;
  final bool isBlocked;
  final DateTime timestamp;
  final String category;

  const DnsLogItem({
    required this.id,
    required this.domain,
    required this.isBlocked,
    required this.timestamp,
    required this.category,
  });

  factory DnsLogItem.fromMap(Map<dynamic, dynamic> map) {
    final tsMs = (map['timestamp'] as num?)?.toInt();
    return DnsLogItem(
      id: map['id']?.toString() ??
          '${map['domain'] ?? ''}_${tsMs ?? DateTime.now().millisecondsSinceEpoch}',
      domain: map['domain']?.toString() ?? 'unknown',
      isBlocked: map['blocked'] == true || map['isBlocked'] == true,
      timestamp: tsMs != null
          ? DateTime.fromMillisecondsSinceEpoch(tsMs)
          : DateTime.now(),
      category: map['category']?.toString() ?? 'DNS',
    );
  }

  Map<String, dynamic> toJson() => {
        'domain': domain,
        'blocked': isBlocked,
        'category': category,
        'timestamp': timestamp.toIso8601String(),
      };
}

class AppAuditItem {
  final String packageName;
  final String appName;
  final String versionName;
  final int targetSdk;
  final String installerName;
  final String sha256Signature;
  final bool isSideloaded;
  final int riskScore;
  final List<String> permissions;
  final List<String> grantedPermissions;
  final List<String> declaredOnlyPermissions;
  final List<String> riskReasons;
  final bool hasAccessibility;
  final bool isDeviceAdmin;

  const AppAuditItem({
    required this.packageName,
    required this.appName,
    this.versionName = '1.0',
    this.targetSdk = 33,
    this.installerName = 'Desconocido',
    this.sha256Signature = '',
    required this.isSideloaded,
    required this.riskScore,
    required this.permissions,
    this.grantedPermissions = const [],
    this.declaredOnlyPermissions = const [],
    this.riskReasons = const [],
    required this.hasAccessibility,
    this.isDeviceAdmin = false,
  });

  factory AppAuditItem.fromMap(Map<String, dynamic> map) {
    return AppAuditItem(
      packageName: map['packageName']?.toString() ?? '',
      appName: map['appName']?.toString() ?? 'Unknown App',
      versionName: map['versionName']?.toString() ?? '1.0',
      targetSdk: (map['targetSdk'] as num?)?.toInt() ?? 33,
      installerName: map['installerName']?.toString() ?? 'Desconocido',
      sha256Signature: map['sha256Signature']?.toString() ?? '',
      isSideloaded: map['isSideloaded'] as bool? ?? false,
      riskScore: (map['riskScore'] as num?)?.toInt() ?? 0,
      permissions: (map['permissions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      grantedPermissions: (map['grantedPermissions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      declaredOnlyPermissions: (map['declaredOnlyPermissions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      riskReasons: (map['riskReasons'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      hasAccessibility: map['hasAccessibility'] as bool? ?? false,
      isDeviceAdmin: map['isDeviceAdmin'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'appName': appName,
        'packageName': packageName,
        'versionName': versionName,
        'targetSdk': targetSdk,
        'installerName': installerName,
        'sha256Signature': sha256Signature,
        'isSideloaded': isSideloaded,
        'hasAccessibility': hasAccessibility,
        'isDeviceAdmin': isDeviceAdmin,
        'riskScore': riskScore,
        'riskReasons': riskReasons,
        'permissions': permissions,
        'grantedPermissions': grantedPermissions,
        'declaredOnlyPermissions': declaredOnlyPermissions,
      };
}
