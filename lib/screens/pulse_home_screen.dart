import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme/aura_theme.dart';
import '../widgets/neural_telemetry_wave.dart';
import '../models/defense_models.dart';
import '../services/android_bridge.dart';

class PulseHomeScreen extends StatefulWidget {
  final int refreshTick;
  final ValueChanged<int>? onNavigateTab;

  const PulseHomeScreen({
    super.key,
    this.refreshTick = 0,
    this.onNavigateTab,
  });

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

  @override
  void didUpdateWidget(covariant PulseHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _fetchTelemetry();
    }
  }

  Future<void> _fetchTelemetry() async {
    if (!mounted) return;
    setState(() => _isChecking = true);
    final data = await AndroidBridge.getSystemTelemetry();
    if (!mounted) return;
    setState(() {
      _isChecking = false;
      _posture = SecurityPosture.fromTelemetry(data);
    });
  }

  Future<void> _copyReport() async {
    final payload = jsonEncode({
      'app': 'Aura Mo V-2.0.0',
      'timestamp': DateTime.now().toIso8601String(),
      'score': _posture.score,
      'status': _posture.status.name,
      'vpnProtected': _posture.vpnProtected,
      'systemIntegrity': _posture.systemIntegrity,
      'securityPatch': _posture.securityPatch,
      'adbEnabled': _posture.adbEnabled,
      'privateDnsMode': _posture.privateDnsMode,
      'deviceSecure': _posture.deviceSecure,
      'totalQueries': _posture.totalQueries,
      'blockedQueries': _posture.blockedQueries,
      'checks': _posture.checks
          .map((c) => {'title': c.title, 'ok': c.ok, 'detail': c.detail})
          .toList(),
    });
    await Clipboard.setData(ClipboardData(text: payload));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Reporte de postura copiado en JSON')),
    );
  }

  void _handleCheckTap(PostureCheckItem check) {
    if (check.actionType == 'vpn') {
      widget.onNavigateTab?.call(1);
    } else if (check.actionType == 'apps') {
      widget.onNavigateTab?.call(2);
    } else if (check.actionType == 'wifi' ||
        check.actionType == 'security' ||
        check.actionType == 'developer') {
      AndroidBridge.openSystemSettings(check.actionType);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scoreColor = _posture.score >= 85
        ? AuraTheme.cyanNeon
        : (_posture.score >= 60
            ? AuraTheme.alertWarning
            : AuraTheme.alertCritical);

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
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Copiar reporte JSON',
                        icon: const Icon(
                          Icons.content_copy,
                          color: AuraTheme.purpleNeural,
                          size: 20,
                        ),
                        onPressed: _copyReport,
                      ),
                      IconButton(
                        tooltip: 'Re-escanear dispositivo',
                        icon: const Icon(
                          Icons.bolt,
                          color: AuraTheme.cyanNeon,
                        ),
                        onPressed: _isChecking ? null : _fetchTelemetry,
                      ),
                    ],
                  ),
                ],
              ),
              if (_isChecking)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: LinearProgressIndicator(
                    color: AuraTheme.cyanNeon,
                    minHeight: 2,
                  ),
                ),
              if (!_posture.available && _posture.error != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AuraTheme.alertWarning.withAlpha(28),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AuraTheme.alertWarning.withAlpha(90)),
                  ),
                  child: Text(
                    _posture.error!,
                    style: const TextStyle(
                      color: AuraTheme.alertWarning,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                decoration: AuraTheme.glassDecoration,
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'POSTURA GENERAL',
                              style: TextStyle(
                                color: AuraTheme.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Parche Android: ${_posture.securityPatch}',
                              style: const TextStyle(
                                color: AuraTheme.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: scoreColor.withAlpha(38),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: scoreColor.withAlpha(90)),
                          ),
                          child: Text(
                            _posture.available
                                ? '${_posture.score} / 100'
                                : 'N/D',
                            style: TextStyle(
                              color: scoreColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    NeuralTelemetryWave(
                      height: 92,
                      isActive: _posture.vpnProtected || !_isChecking,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMetric(
                          'Integridad',
                          _posture.systemIntegrity ? 'Nativa' : 'Alerta',
                          _posture.systemIntegrity
                              ? AuraTheme.cyanNeon
                              : AuraTheme.alertCritical,
                        ),
                        _buildMetric(
                          'Filtro DNS',
                          _posture.vpnProtected ? 'Activo' : 'Inactivo',
                          _posture.vpnProtected
                              ? AuraTheme.alertSafe
                              : AuraTheme.purpleNeural,
                        ),
                        _buildMetric(
                          'Hallazgos',
                          '${_posture.activeThreats}',
                          _posture.activeThreats > 0
                              ? AuraTheme.alertWarning
                              : AuraTheme.alertSafe,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'AUDITORÍA EN VIVO DEL DISPOSITIVO',
                style: TextStyle(
                  color: AuraTheme.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              ..._posture.checks.map(_buildPostureCheckTile),
              const SizedBox(height: 16),
              const Text(
                'MOTORES EN TIEMPO REAL (TOCA PARA ABRIR)',
                style: TextStyle(
                  color: AuraTheme.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              _buildEngineStatus(
                'Red VPN Local',
                _posture.vpnProtected
                    ? 'Activo · ${_posture.totalQueries} DNS / ${_posture.blockedQueries} bloqueados'
                    : 'Cortafuegos DNS local sin root (1.1.1.1 / Quad9)',
                Icons.dns,
                AuraTheme.cyanNeon,
                () => widget.onNavigateTab?.call(1),
              ),
              _buildEngineStatus(
                'Auditoría de Apps',
                'Firmas SHA-256, sideloading, permisos y accesibilidad',
                Icons.grid_view,
                AuraTheme.purpleNeural,
                () => widget.onNavigateTab?.call(2),
              ),
              _buildEngineStatus(
                'Vigilancia Wi-Fi / TLS',
                'Proxy, Gateway, DNS Privado DoT y certificados X.509',
                Icons.router,
                AuraTheme.cyanNeon,
                () => widget.onNavigateTab?.call(3),
              ),
              _buildEngineStatus(
                'Integridad de Archivos',
                'SHA-256 / MD5, APK debuggable y analizador anti-phishing',
                Icons.fingerprint,
                AuraTheme.purpleNeural,
                () => widget.onNavigateTab?.call(4),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPostureCheckTile(PostureCheckItem check) {
    final color = check.ok ? AuraTheme.alertSafe : AuraTheme.alertWarning;
    return InkWell(
      onTap: check.actionType != 'none' ? () => _handleCheckTap(check) : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AuraTheme.glassSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withAlpha(70)),
        ),
        child: Row(
          children: [
            Icon(
              check.ok
                  ? Icons.check_circle_outline
                  : Icons.warning_amber_rounded,
              color: color,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    check.title,
                    style: const TextStyle(
                      color: AuraTheme.textWhite,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    check.detail,
                    style: const TextStyle(
                      color: AuraTheme.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (check.actionType != 'none')
              const Icon(Icons.tune, color: AuraTheme.textMuted, size: 18),
          ],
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
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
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
      ),
    );
  }
}
