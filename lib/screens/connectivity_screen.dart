import 'package:flutter/material.dart';
import '../services/android_bridge.dart';
import '../theme/aura_theme.dart';
import '../widgets/neural_telemetry_wave.dart';

class ConnectivityScreen extends StatefulWidget {
  const ConnectivityScreen({super.key});

  @override
  State<ConnectivityScreen> createState() => _ConnectivityScreenState();
}

class _ConnectivityScreenState extends State<ConnectivityScreen> {
  bool _loading = true;
  Map<String, dynamic> _networkPosture = {};
  final TextEditingController _domainController =
      TextEditingController(text: 'auradefense.io');
  bool _inspectingTls = false;
  Map<String, dynamic>? _tlsResult;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  @override
  void dispose() {
    _domainController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final res = await AndroidBridge.getNetworkPostureStatus();
    if (!mounted) return;
    setState(() {
      _networkPosture = res;
      _loading = false;
    });
  }

  Future<void> _runTlsCheck() async {
    if (_domainController.text.trim().isEmpty) return;
    setState(() {
      _inspectingTls = true;
      _tlsResult = null;
    });
    final res = await AndroidBridge.inspectTlsCertificate(
        _domainController.text.trim());
    if (!mounted) return;
    setState(() {
      _tlsResult = res;
      _inspectingTls = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuraTheme.amoledBackground,
      appBar: AppBar(
        backgroundColor: AuraTheme.amoledBackground,
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: AuraTheme.neonCyan,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'WI-FI / TLS & POSTURA DE RED',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AuraTheme.neonCyan, size: 20),
            onPressed: _fetchData,
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AuraTheme.neonCyan),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const NeuralTelemetryWave(
                  height: 90,
                  label: 'WIFI & TLS INSPECTION ENGINE',
                ),
                const SizedBox(height: 16),
                _buildNetworkCard(),
                const SizedBox(height: 16),
                _buildPostureCard(),
                const SizedBox(height: 16),
                _buildTlsInspectorCard(),
              ],
            ),
    );
  }

  Widget _buildNetworkCard() {
    final isWifi = _networkPosture['isWifi'] == true;
    final ssid = _networkPosture['wifiSSID']?.toString() ?? 'N/A';
    final sec = _networkPosture['wifiSecurity']?.toString() ?? 'N/A';
    final captive = _networkPosture['isCaptivePortal'] == true;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AuraTheme.glassCardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AuraTheme.neonCyan.withAlpha(76)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'INSPECTOR DE RED WI-FI',
                style: TextStyle(
                  color: AuraTheme.neonCyan,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: captive
                      ? Colors.red.withAlpha(51)
                      : AuraTheme.neonCyan.withAlpha(38),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  captive ? 'PORTAL CAUTIVO DETECTADO' : 'RED SEGURA',
                  style: TextStyle(
                    color: captive ? Colors.redAccent : AuraTheme.neonCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildInfoRow(
            'Modo Conexión',
            isWifi ? 'Wi-Fi Activo' : 'Red Celular / Ninguna',
          ),
          _buildInfoRow('SSID / Identificador', ssid),
          _buildInfoRow('Protocolo Cifrado', sec),
        ],
      ),
    );
  }

  Widget _buildPostureCard() {
    final dnsMode = _networkPosture['privateDnsMode']?.toString() ?? 'off';
    final dnsSpec = _networkPosture['privateDnsSpecifier']?.toString() ?? '';
    final secureDev = _networkPosture['isDeviceSecure'] == true;
    final usbDebug = _networkPosture['usbDebugging'] == true;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AuraTheme.glassCardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AuraTheme.neonPurple.withAlpha(76)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'POSTURA DEL DISPOSITIVO',
            style: TextStyle(
              color: AuraTheme.neonPurple,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          _buildInfoRow(
            'DNS Privado (DoT)',
            dnsMode == 'off'
                ? 'Inactivo / No configurado'
                : 'Activo ($dnsMode $dnsSpec)',
          ),
          _buildInfoRow(
            'Bloqueo Pantalla / PIN',
            secureDev
                ? 'Protegido (Biometría/PIN)'
                : 'ALERTA: Sin PIN / Desbloqueado',
            alert: !secureDev,
          ),
          _buildInfoRow(
            'Depuración USB (ADB)',
            usbDebug ? 'ALERTA: ADB Habilitado' : 'Deshabilitado (Seguro)',
            alert: usbDebug,
          ),
        ],
      ),
    );
  }

  Widget _buildTlsInspectorCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AuraTheme.glassCardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AuraTheme.neonCyan.withAlpha(76)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'AUDITOR TLS/HTTPS INTERACTIVO',
            style: TextStyle(
              color: AuraTheme.neonCyan,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _domainController,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Ej. google.com',
                    hintStyle: const TextStyle(color: Colors.white30),
                    filled: true,
                    fillColor: Colors.black26,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: const BorderSide(color: AuraTheme.neonCyan),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: const BorderSide(color: AuraTheme.neonCyan),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _inspectingTls ? null : _runTlsCheck,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AuraTheme.neonCyan,
                  foregroundColor: Colors.black,
                ),
                child: _inspectingTls
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.black,
                        ),
                      )
                    : const Text(
                        'AUDITAR',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
              ),
            ],
          ),
          if (_tlsResult != null) ...[
            const SizedBox(height: 12),
            const Divider(color: Colors.white12),
            if (_tlsResult!['success'] == true) ...[
              _buildInfoRow(
                  'Dominio', _tlsResult!['domain']?.toString() ?? ''),
              _buildInfoRow(
                  'Algoritmo', _tlsResult!['sigAlgName']?.toString() ?? ''),
              _buildInfoRow(
                  'Emisor CA', _tlsResult!['issuer']?.toString() ?? ''),
              _buildInfoRow(
                'Vigente hasta',
                DateTime.fromMillisecondsSinceEpoch(
                  (_tlsResult!['validUntil'] as num?)?.toInt() ?? 0,
                ).toIso8601String(),
              ),
              _buildInfoRow(
                'Expirado',
                _tlsResult!['isExpired'] == true
                    ? 'SÍ (PELIGRO)'
                    : 'NO (VÁLIDO)',
                alert: _tlsResult!['isExpired'] == true,
              ),
            ] else ...[
              Text(
                'Error en TLS: ${_tlsResult!['error']}',
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow(String title, String value, {bool alert = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white60, fontSize: 12),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: alert ? Colors.redAccent : Colors.white,
                fontSize: 12,
                fontWeight: alert ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
