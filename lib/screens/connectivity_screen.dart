import 'package:material_ui/material_ui.dart';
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
  String? _loadError;
  final TextEditingController _domainController =
      TextEditingController(text: 'google.com');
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
      _loadError = res['available'] == false
          ? (res['error']?.toString() ??
              'Inspector de red no disponible.')
          : null;
      _loading = false;
    });
  }

  Future<void> _requestWifiPermissions() async {
    await AndroidBridge.requestWifiPermissions();
    await _fetchData();
  }

  Future<void> _runTlsCheck([String? customDomain]) async {
    final target = (customDomain ?? _domainController.text).trim();
    if (target.isEmpty) return;
    if (customDomain != null) _domainController.text = customDomain;
    setState(() {
      _inspectingTls = true;
      _tlsResult = null;
    });
    final res = await AndroidBridge.inspectTlsCertificate(target);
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
                  height: 85,
                  label: 'WIFI & TLS INSPECTION ENGINE',
                ),
                const SizedBox(height: 16),
                if (_loadError != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AuraTheme.alertWarning.withAlpha(28),
                      borderRadius: BorderRadius.circular(12),
                      border:
                          Border.all(color: AuraTheme.alertWarning.withAlpha(90)),
                    ),
                    child: Text(
                      _loadError!,
                      style: const TextStyle(
                        color: AuraTheme.alertWarning,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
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
    final localIp = _networkPosture['localIp']?.toString() ?? 'N/A';
    final gatewayIp = _networkPosture['gatewayIp']?.toString() ?? 'N/A';
    final dnsList = (_networkPosture['dnsServers'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .join(', ');
    final proxy = _networkPosture['httpProxy']?.toString() ?? 'Ninguno';
    final freq = (_networkPosture['wifiFreqMhz'] as num?)?.toInt() ?? 0;
    final speed = (_networkPosture['wifiLinkMbps'] as num?)?.toInt() ?? 0;
    final hasProxy = proxy != 'Ninguno' && proxy.isNotEmpty;
    final wifiPermissionGranted =
        _networkPosture['wifiPermissionGranted'] != false;
    final vpnActive = _networkPosture['vpnActive'] == true;
    final unavailable = _loadError != null;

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
                'INSPECTOR DE RED WI-FI / GATEWAY',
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
                  unavailable
                      ? 'SIN LECTURA'
                      : (captive ? 'PORTAL CAUTIVO' : 'LECTURA REAL'),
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
            unavailable
                ? 'No disponible'
                : (isWifi
                    ? 'Wi-Fi Activo'
                    : (_networkPosture['isCellular'] == true
                        ? 'Red Celular'
                        : 'Sin red física')),
          ),
          if (vpnActive)
            _buildInfoRow('VPN local', 'Activa · inspeccionando red física'),
          _buildInfoRow('SSID / Red', ssid),
          _buildInfoRow(
            'Protocolo Cifrado',
            sec,
            alert: sec == 'Abierta' || sec == 'WEP' || sec == 'Desconocido',
          ),
          if (isWifi && !wifiPermissionGranted) ...[
            const SizedBox(height: 8),
            const Text(
              'Android oculta el SSID y el tipo de cifrado sin permiso de ubicación o Wi-Fi cercano. Aura Mo no inventa esos datos.',
              style: TextStyle(color: AuraTheme.alertWarning, fontSize: 12),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.wifi_find, size: 15),
              label: const Text(
                'Conceder permisos Wi-Fi',
                style: TextStyle(fontSize: 11),
              ),
              onPressed: _requestWifiPermissions,
            ),
          ],
          if (freq > 0)
            _buildInfoRow(
              'Banda / Enlace',
              '${freq > 4900 ? "5 GHz" : "2.4 GHz"} ($speed Mbps)',
            ),
          _buildInfoRow('IP Local', localIp),
          _buildInfoRow('Gateway (Router)', gatewayIp),
          _buildInfoRow(
            'Servidores DNS',
            dnsList.isEmpty ? 'Automático' : dnsList,
          ),
          _buildInfoRow(
            'Proxy HTTP',
            hasProxy ? 'ALERTA: $proxy' : 'Ninguno (Directo)',
            alert: hasProxy,
          ),
        ],
      ),
    );
  }

  Widget _buildPostureCard() {
    final dnsMode = _networkPosture['privateDnsMode']?.toString() ?? 'off';
    final dnsSpec = _networkPosture['privateDnsSpecifier']?.toString() ?? '';
    final secureDev = _networkPosture['isDeviceSecure'] == true;
    final usbDebug = _networkPosture['usbDebugging'] == true;
    final devOpts = _networkPosture['devOptionsEnabled'] == true;
    final patch = _networkPosture['securityPatch']?.toString() ?? 'N/A';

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
          _buildInfoRow('Parche Seguridad', patch),
          _buildInfoRow(
            'DNS Privado (DoT)',
            dnsMode == 'off'
                ? 'Inactivo / No configurado'
                : 'Activo ($dnsMode $dnsSpec)',
            alert: dnsMode == 'off',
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
          _buildInfoRow(
            'Modo Desarrollador',
            devOpts ? 'Habilitado' : 'Deshabilitado',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.wifi, size: 15),
                label: const Text('Ajustes Wi-Fi', style: TextStyle(fontSize: 11)),
                onPressed: () => AndroidBridge.openSystemSettings('wifi'),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.dns, size: 15),
                label: const Text('Red / DNS Privado',
                    style: TextStyle(fontSize: 11)),
                onPressed: () => AndroidBridge.openSystemSettings('network'),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.lock_outline, size: 15),
                label: const Text('Seguridad / PIN',
                    style: TextStyle(fontSize: 11)),
                onPressed: () => AndroidBridge.openSystemSettings('security'),
              ),
              if (usbDebug)
                OutlinedButton.icon(
                  icon: const Icon(Icons.usb_off, size: 15),
                  label: const Text('Desactivar ADB',
                      style: TextStyle(fontSize: 11)),
                  onPressed: () =>
                      AndroidBridge.openSystemSettings('developer'),
                ),
            ],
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
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: ['google.com', 'github.com', 'cloudflare.com']
                .map(
                  (d) => ActionChip(
                    label: Text(d, style: const TextStyle(fontSize: 11)),
                    onPressed: _inspectingTls ? null : () => _runTlsCheck(d),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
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
                onPressed: _inspectingTls ? null : () => _runTlsCheck(),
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
              _buildInfoRow('Cipher Suite',
                  _tlsResult!['cipherSuite']?.toString() ?? 'N/A'),
              _buildInfoRow(
                  'Algoritmo', _tlsResult!['sigAlgName']?.toString() ?? ''),
              _buildInfoRow(
                  'Emisor CA', _tlsResult!['issuer']?.toString() ?? ''),
              _buildInfoRow(
                'Vigente hasta',
                '${DateTime.fromMillisecondsSinceEpoch((_tlsResult!['validUntil'] as num?)?.toInt() ?? 0).toIso8601String().split("T").first} (${_tlsResult!['daysRemaining'] ?? 0} días)',
              ),
              _buildInfoRow(
                'Huella SHA-256',
                _tlsResult!['sha256Fingerprint']?.toString() ?? '',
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
