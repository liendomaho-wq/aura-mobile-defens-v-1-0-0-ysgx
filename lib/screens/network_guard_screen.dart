import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/aura_theme.dart';
import '../services/android_bridge.dart';
import '../widgets/neural_telemetry_wave.dart';

class NetworkGuardScreen extends StatefulWidget {
  const NetworkGuardScreen({Key? key}) : super(key: key);

  @override
  State<NetworkGuardScreen> me => _NetworkGuardScreenState();
}

class _NetworkGuardScreenState extends State<NetworkGuardScreen> {
  bool _isActive = false;
  int _blockedCount = 0;
  int _totalQueries = 0;
  final List<String> _logs = [];
  StreamSubscription<String>? _logSub;
  Timer? _statusTimer;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
    _statusTimer = Timer.periodic(const Duration(seconds: 2), (_) => _refreshStatus());
    _logSub = AndroidBridge.networkLogs.listen((log) {
      if (mounted) {
        setState(() {
          _logs.insert(0, "["${DateTime.now().toString().substring(11, 19)}"] $log");
          if (_logs.length > 50) _logs.removeLast();
        });
      }
    });
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _logSub?.cancel();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    final status = await AndroidBridge.getFirewallStatus();
    if (mounted) {
      setState(() {
        _isActive = status['active'] ?? false;
        _blockedCount = status['blockedCount'] ?? 0;
        _totalQueries = status['totalQueries'] ?? 0;
      });
    }
  }

  Future<void> _toggleFirewall(bool value) async {
    if (value) {
      await AndroidBridge.startFirewall();
    } else {
      await AndroidBridge.stopFirewall();
    }
    await _refreshStatus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuraTheme.bgColor,
      appBar: AppBar(
        backgroundColor: AuraTheme.surfaceColor,
        title: const Text('DNS GUARD & CORTAFUEGOS LOCAL', style: TextStyle(fontFamily: 'monospace', fontSize: 16)),
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AuraTheme.surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _isActive ? AuraTheme.accentCyan : AuraTheme.alertRed.withOpacity(0.5)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isActive ? 'DEFENSA DNS ACTIVA' : 'CORTAFUEGOS DETENIDO',
                          style: TextStyle(
                            color: _isActive ? AuraTheme.accentCyan : AuraTheme.alertRed,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Modo Local VPN • 100% Sin Root',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                    Switch(
                      value: _isActive,
                      activeColor: AuraTheme.accentCyan,
                      onChanged: _toggleFirewall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 80,
                child: NeuralTelemetryWave(isActive: _isActive),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _buildMetricCard('DNS Evaluados', '$_totalQueries', Colors.white)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildMetricCard('Bloqueos Malware', '$_blockedCount', AuraTheme.alertRed)),
                ],
              ),
              const SizedBox(height: 16),
              const Text('REGISTRO DE AMENAZAS EN TIEMPO REAL', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: _logs.isEmpty
                      ? const Center(child: Text('Sin eventos DNS registrados', style: TextStyle(color: Colors.white30, fontSize: 12)))
                      : ListView.builder(
                          itemCount: _logs.length,
                          itemBuilder: (context, index) {
                            final log = _logs[index];
                            final isBlocked = log.contains('BLOQUEADO');
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2.0),
                              child: Text(
                                log,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: isBlocked ? AuraTheme.alertRed : AuraTheme.accentCyan,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricCard(String title, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AuraTheme.surfaceColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(color: valueColor, fontSize: 22, fontWeight: FontWeight.bold)),
        ],
      ),
     Tham
    );
  }
}