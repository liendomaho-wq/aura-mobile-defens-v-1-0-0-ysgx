enum DefenseStatus { optimal, warning, critical }

class SecurityPosture {
  final int score;
  final DefenseStatus status;
  final int activeThreats;
  final bool vpnProtected;
  final bool systemIntegrity;

  const SecurityPosture({
    required this.score,
    required this.status,
    required this.activeThreats,
    required this.vpnProtected,
    required this.systemIntegrity,
  });

  factory SecurityPosture.initial() {
    return const SecurityPosture(
      score: 96,
      status: DefenseStatus.optimal,
      activeThreats: 0,
      vpnProtected: false,
      systemIntegrity: true,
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

  factory PulseTelemetry.fallback() {
    return const PulseTelemetry(
      status: 'STABLE',
      integrityScore: 99,
      activeThreats: 0,
      nodesMonitored: 128,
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
}

class AppAuditItem {
  final String packageName;
  final String appName;
  final bool isSideloaded;
  final int riskScore;
  final List<String> permissions;
  final bool hasAccessibility;

  const AppAuditItem({
    required this.packageName,
    required this.appName,
    required this.isSideloaded,
    required this.riskScore,
    required this.permissions,
    required this.hasAccessibility,
  });

  factory AppAuditItem.fromMap(Map<String, dynamic> map) {
    return AppAuditItem(
      packageName: map['packageName']?.toString() ?? '',
      appName: map['appName']?.toString() ?? 'Unknown App',
      isSideloaded: map['isSideloaded'] as bool? ?? false,
      riskScore: (map['riskScore'] as num?)?.toInt() ?? 0,
      permissions: (map['permissions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      hasAccessibility: map['hasAccessibility'] as bool? ?? false,
    );
  }
}
