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

  factory SecurityPosture.initial() => const SecurityPosture(
        score: 95,
        status: DefenseStatus.optimal,
        activeThreats: 0,
        vpnProtected: true,
        systemIntegrity: true,
      );
}

class TelemetryEvent {
  final String timestamp;
  final String module;
  final String description;
  final DefenseStatus severity;

  TelemetryEvent({
    required this.timestamp,
    required this.module,
    required this.description,
    required this.severity,
  });
}
