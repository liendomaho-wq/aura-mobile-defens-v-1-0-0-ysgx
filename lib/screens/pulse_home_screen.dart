import 'package:flutter/material.dart';
import '../theme/aura_theme.dart';
import '../widgets/neural_telemetry_wave.dart';
import '../models/defense_models.dart';
import '../services/android_bridge.dart';

class PulseHomeScreen extends StatefulWidget {
  const PulseHomeScreen({super.key});

  @override
  State<PulseHomeScreen> createState() => _PulseHomeScreenState();
}

class _PulseHomeScreenState extends State<PulseHomeScreen> {
  SecurityPosture _posture = SecurityPosture.initial();
  bool _isChecking = false;

  @override
  void initState() {
    super.initState();
    _fetchTelemetry();
  }

  Future<void> _fetchTelemetry() async {
    if (!mounted) return;
    setState(() => _isChecking = true);
    final data = await AndroidBridge.getSystemTelemetry();
    if (!mounted) return;
    setState(() {
      _isChecking = false;
      final rooted = data['isRooted'] == true;
      _posture = SecurityPosture(
        score: (data['threatScore'] as num?)?.toInt() ?? 95,
        status: rooted ? DefenseStatus.critical : DefenseStatus.optimal,
        activeThreats: rooted ? 1 : 0,
        vpnProtected: data['vpnActive'] == true,
        systemIntegrity: !rooted,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuraTheme.amoledBlack,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AURA MO',
                        style: TextStyle(
                          color: AuraTheme.cyanNeon,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Pulso de Ciberdefensa',
                        style: TextStyle(
                          color: AuraTheme.textWhite,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.bolt, color: AuraTheme.cyanNeon),
                    onPressed: _isChecking ? null : _fetchTelemetry,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                decoration: AuraTheme.glassDecoration,
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'POSTURA GENERAL',
                          style: TextStyle(
                            color: AuraTheme.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AuraTheme.cyanNeon.withAlpha(38),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_posture.score} / 100',
                            style: const TextStyle(
                              color: AuraTheme.cyanNeon,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const NeuralTelemetryWave(height: 100),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMetric(
                          'Integridad',
                          _posture.systemIntegrity ? 'Nativa' : 'Riesgo',
                          AuraTheme.cyanNeon,
                        ),
                        _buildMetric(
                          'Filtro Network',
                          _posture.vpnProtected ? 'Activo' : 'Inactivo',
                          AuraTheme.purpleNeural,
                        ),
                        _buildMetric(
                          'Amenazas',
                          '${_posture.activeThreats}',
                          _posture.activeThreats > 0
                              ? AuraTheme.alertCritical
                              : AuraTheme.alertSafe,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'MOTORES EN TIEMPO REAL',
                style: TextStyle(
                  color: AuraTheme.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              _buildEngineStatus(
                'Red VPN Local',
                'Bucle de filtrado e inspección DNS',
                Icons.dns,
                AuraTheme.cyanNeon,
              ),
              _buildEngineStatus(
                'Auditoría de Apps',
                'Validación APK y permisos de riesgo',
                Icons.grid_view,
                AuraTheme.purpleNeural,
              ),
              _buildEngineStatus(
                'Vigilancia Wi-Fi / TLS',
                'Detección ARP Spoofing y TLS MitM',
                Icons.router,
                AuraTheme.cyanNeon,
              ),
              _buildEngineStatus(
                'Integridad de Archivos',
                'Rastreador SHA-256 de almacenamiento',
                Icons.fingerprint,
                AuraTheme.purpleNeural,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetric(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: AuraTheme.textMuted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildEngineStatus(
    String title,
    String desc,
    IconData icon,
    Color accent,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: AuraTheme.glassDecoration,
      child: Row(
        children: [
          Icon(icon, color: accent, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AuraTheme.textWhite,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                Text(
                  desc,
                  style: const TextStyle(
                    color: AuraTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AuraTheme.textMuted),
        ],
      ),
    );
  }
}
