import 'dart:async';
import 'package:flutter/material.dart';
import '../services/android_bridge.dart';
import '../theme/aura_theme.dart';
import '../widgets/neural_telemetry_wave.dart';

class NetworkGuardScreen extends StatefulWidget {
  const NetworkGuardScreen({super.key});

  @override
  State<NetworkGuardScreen> createState() => _NetworkGuardScreenState();
}

class _NetworkGuardScreenState extends State<NetworkGuardScreen> {
  bool _isVpnActive = false;
  int _totalQueries = 0;
  int _blockedQueries = 0;
  StreamSubscription? _telemetrySub;

  @override
  void initState() {
    super.initState();
    _checkVpnStatus();
    _listenToTelemetry();
  }

  Future<void> _checkVpnStatus() async {
    final active = await AndroidBridge.isVpnActive();
    if (!mounted) return;
    setState(() {
      _isVpnActive = active;
    });
  }

  void _listenToTelemetry() {
    _telemetrySub = AndroidBridge.networkTelemetryStream.listen((data) {
      if (!mounted) return;
      if (data is Map) {
        setState(() {
          _totalQueries = (data['queries'] as num?)?.toInt() ?? 0;
          _blockedQueries = (data['blocked'] as num?)?.toInt() ?? 0;
          if (data['status'] == 'ACTIVE') {
            _isVpnActive = true;
          } else if (data['status'] == 'INACTIVE') {
            _isVpnActive = false;
          }
        });
      }
    }, onError: (_) {});
  }

  Future<void> _toggleVpn(bool value) async {
    if (value) {
      final success = await AndroidBridge.startVpn();
      if (!mounted) return;
      setState(() {
        _isVpnActive = success;
      });
    } else {
      await AndroidBridge.stopVpn();
      if (!mounted) return;
      setState(() {
        _isVpnActive = false;
      });
    }
  }

  @override
  void dispose() {
    _telemetrySub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuraTheme.backgroundDark,
      appBar: AppBar(
        title: const Text('DNS GUARD & FIREWALL LOCAL'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                color: AuraTheme.cardBackground,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: _isVpnActive
                        ? AuraTheme.neonCyan
                        : AuraTheme.alertRed,
                    width: 1.5,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ESTADO DEL CORTAFUEGOS',
                            style: AuraTheme.cyberHeaderStyle.copyWith(
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _isVpnActive
                                ? 'PROTECCIÓN ACTIVA'
                                : 'DESCONECTADO',
                            style: TextStyle(
                              color: _isVpnActive
                                  ? AuraTheme.neonCyan
                                  : AuraTheme.alertRed,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ),
                      Switch(
                        value: _isVpnActive,
                        onChanged: _toggleVpn,
                        activeColor: AuraTheme.neonCyan,
                        activeTrackColor: AuraTheme.neonCyan.withAlpha(76),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'TELEMETRÍA DE RED EN VIVO',
                style: AuraTheme.cyberHeaderStyle,
              ),
              const SizedBox(height: 12),
              Container(
                height: 160,
                decoration: BoxDecoration(
                  color: AuraTheme.cardBackground,
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.all(16),
                child: NeuralTelemetryWave(height: 120, isActive: _isVpnActive),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      'CONSULTAS DNS',
                      _totalQueries.toString(),
                      AuraTheme.neonCyan,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildMetricTile(
                      'AMENAZAS BLOQUEADAS',
                      _blockedQueries.toString(),
                      AuraTheme.alertRed,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricTile(String title, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AuraTheme.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withAlpha(76)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
