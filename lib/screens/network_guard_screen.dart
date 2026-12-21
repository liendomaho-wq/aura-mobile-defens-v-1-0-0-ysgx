import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/defense_models.dart';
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
  bool _togglingVpn = false;
  int _totalQueries = 0;
  int _blockedQueries = 0;
  String _upstreamDns = '1.1.1.1';
  String? _vpnError;
  String? _rulesError;
  List<String> _customBlocked = [];
  List<String> _customAllowed = [];
  List<DnsLogItem> _recentLogs = [];
  bool _onlyBlocked = false;
  final TextEditingController _domainCtrl = TextEditingController();
  StreamSubscription? _telemetrySub;

  @override
  void initState() {
    super.initState();
    _checkVpnStatus();
    _loadRules();
    _listenToTelemetry();
  }

  Future<void> _checkVpnStatus() async {
    final active = await AndroidBridge.isVpnActive();
    if (!mounted) return;
    setState(() => _isVpnActive = active);
  }

  Future<void> _loadRules() async {
    final rules = await AndroidBridge.getVpnRules();
    if (!mounted) return;
    setState(() {
      if (rules['available'] == false) {
        _rulesError = rules['error']?.toString() ??
            'No se pudieron leer las reglas DNS nativas.';
        return;
      }
      _rulesError = null;
      _customBlocked = (rules['blocked'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList();
      _customAllowed = (rules['allowed'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList();
      _upstreamDns = rules['upstreamDns']?.toString() ?? '1.1.1.1';
    });
  }

  void _listenToTelemetry() {
    _telemetrySub = AndroidBridge.networkTelemetryStream.listen((data) {
      if (!mounted || data is! Map) return;
      final rawLogs = data['recentLogs'] as List<dynamic>? ?? [];
      setState(() {
        _totalQueries = (data['queries'] as num?)?.toInt() ?? 0;
        _blockedQueries = (data['blocked'] as num?)?.toInt() ?? 0;
        if (data['upstreamDns'] != null) {
          _upstreamDns = data['upstreamDns'].toString();
        }
        if (data['tunnelEstablished'] == true || data['status'] == 'ACTIVE') {
          _isVpnActive = true;
          _vpnError = null;
        } else if (data['status'] == 'INACTIVE') {
          _isVpnActive = false;
        }
        final startError = data['lastStartError']?.toString() ?? '';
        if (startError.isNotEmpty && !_isVpnActive) {
          _vpnError = startError;
        }
        _recentLogs = rawLogs
            .whereType<Map>()
            .map((e) => DnsLogItem.fromMap(e))
            .toList();
      });
    }, onError: (_) {});
  }

  Future<void> _toggleVpn(bool value) async {
    setState(() {
      _togglingVpn = true;
      _vpnError = null;
    });
    if (value) {
      final result = await AndroidBridge.startVpn();
      final active = await AndroidBridge.isVpnActive();
      if (!mounted) return;
      setState(() {
        _isVpnActive = active && result['tunnelEstablished'] == true;
        _togglingVpn = false;
        if (!_isVpnActive) {
          _vpnError = result['error']?.toString().isNotEmpty == true
              ? result['error'].toString()
              : 'La interfaz TUN no quedó establecida.';
        }
      });
    } else {
      await AndroidBridge.stopVpn();
      final active = await AndroidBridge.isVpnActive();
      if (!mounted) return;
      setState(() {
        _isVpnActive = active;
        _togglingVpn = false;
        if (active) {
          _vpnError = 'El túnel TUN sigue activo tras solicitar la detención.';
        }
      });
    }
  }

  Future<void> _selectUpstream(String dnsIp) async {
    await AndroidBridge.setUpstreamDns(dnsIp);
    if (!mounted) return;
    setState(() => _upstreamDns = dnsIp);
  }

  Future<void> _addRule({required bool block}) async {
    final domain = _domainCtrl.text.trim().toLowerCase();
    if (domain.isEmpty) return;
    if (block) {
      await AndroidBridge.addCustomBlockedDomain(domain);
    } else {
      await AndroidBridge.addCustomAllowedDomain(domain);
    }
    _domainCtrl.clear();
    await _loadRules();
  }

  Future<void> _exportLogs() async {
    final jsonStr = jsonEncode(_recentLogs.map((e) => e.toJson()).toList());
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Registro DNS copiado al portapapeles')),
    );
  }

  @override
  void dispose() {
    _telemetrySub?.cancel();
    _domainCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visibleLogs = _onlyBlocked
        ? _recentLogs.where((l) => l.isBlocked).toList()
        : _recentLogs;

    return Scaffold(
      backgroundColor: AuraTheme.backgroundDark,
      appBar: AppBar(
        title: const Text('DNS GUARD & FIREWALL LOCAL'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                color: AuraTheme.cardBackground,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color:
                        _isVpnActive ? AuraTheme.neonCyan : AuraTheme.alertRed,
                    width: 1.5,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ESTADO DEL CORTAFUEGOS',
                            style: AuraTheme.cyberHeaderStyle
                                .copyWith(fontSize: 14),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _isVpnActive
                                ? 'TÚNEL TUN ACTIVO'
                                : 'DESCONECTADO',
                            style: TextStyle(
                              color: _isVpnActive
                                  ? AuraTheme.neonCyan
                                  : AuraTheme.alertRed,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          Text(
                            _isVpnActive
                                ? 'Interfaz TUN establecida · DNS $_upstreamDns'
                                : 'Túnel DNS local inactivo · $_upstreamDns',
                            style: const TextStyle(
                              color: AuraTheme.textMuted,
                              fontSize: 11,
                            ),
                          ),
                          if (_vpnError != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              _vpnError!,
                              style: const TextStyle(
                                color: AuraTheme.alertRed,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                      Switch(
                        value: _isVpnActive,
                        onChanged: _togglingVpn ? null : _toggleVpn,
                        activeThumbColor: AuraTheme.neonCyan,
                        activeTrackColor: AuraTheme.neonCyan.withAlpha(76),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'TELEMETRÍA DE RED EN VIVO',
                style: AuraTheme.cyberHeaderStyle,
              ),
              const SizedBox(height: 10),
              Container(
                height: 145,
                decoration: BoxDecoration(
                  color: AuraTheme.cardBackground,
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.all(14),
                child: NeuralTelemetryWave(height: 110, isActive: _isVpnActive),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      'CONSULTAS DNS',
                      _totalQueries.toString(),
                      AuraTheme.neonCyan,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricTile(
                      'AMENAZAS BLOQUEADAS',
                      _blockedQueries.toString(),
                      AuraTheme.alertRed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (_rulesError != null) ...[
                Text(
                  _rulesError!,
                  style: const TextStyle(color: AuraTheme.alertRed, fontSize: 12),
                ),
                const SizedBox(height: 12),
              ],
              _buildDnsResolverCard(),
              const SizedBox(height: 16),
              _buildCustomRulesCard(),
              const SizedBox(height: 16),
              _buildLiveLogCard(visibleLogs),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDnsResolverCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AuraTheme.glassCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'SERVIDOR DNS SEGURO (UPSTREAM)',
            style: TextStyle(
              color: AuraTheme.neonCyan,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildDnsChip('Cloudflare (1.1.1.1)', '1.1.1.1'),
              _buildDnsChip('Anti-Malware (1.1.1.2)', '1.1.1.2'),
              _buildDnsChip('Quad9 Sec (9.9.9.9)', '9.9.9.9'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDnsChip(String label, String ip) {
    final selected = _upstreamDns == ip;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.black : Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
      selected: selected,
      selectedColor: AuraTheme.neonCyan,
      backgroundColor: AuraTheme.amoledBlack,
      onSelected: (_) => _selectUpstream(ip),
    );
  }

  Widget _buildCustomRulesCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AuraTheme.glassCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'REGLAS PERSONALIZADAS (BLOQUEO / LISTA BLANCA)',
            style: TextStyle(
              color: AuraTheme.neonPurple,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _domainCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'Ej. tracker.dominio.com',
                    hintStyle: TextStyle(color: Colors.white38, fontSize: 12),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () => _addRule(block: true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AuraTheme.alertRed,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Bloquear', style: TextStyle(fontSize: 11)),
              ),
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: () => _addRule(block: false),
                child: const Text('Permitir', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          if (_customBlocked.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('Bloqueados por ti:',
                style: TextStyle(color: Colors.redAccent, fontSize: 11)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: _customBlocked
                  .map(
                    (d) => InputChip(
                      label: Text(d, style: const TextStyle(fontSize: 11)),
                      onDeleted: () async {
                        await AndroidBridge.removeCustomBlockedDomain(d);
                        await _loadRules();
                      },
                    ),
                  )
                  .toList(),
            ),
          ],
          if (_customAllowed.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Lista blanca:',
                style: TextStyle(color: Colors.greenAccent, fontSize: 11)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: _customAllowed
                  .map(
                    (d) => InputChip(
                      label: Text(d, style: const TextStyle(fontSize: 11)),
                      onDeleted: () async {
                        await AndroidBridge.removeCustomAllowedDomain(d);
                        await _loadRules();
                      },
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLiveLogCard(List<DnsLogItem> logs) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AuraTheme.glassCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'FEED DNS EN TIEMPO REAL',
                style: TextStyle(
                  color: AuraTheme.neonCyan,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              Row(
                children: [
                  FilterChip(
                    label: const Text('Solo bloqueos',
                        style: TextStyle(fontSize: 10)),
                    selected: _onlyBlocked,
                    onSelected: (v) => setState(() => _onlyBlocked = v),
                  ),
                  IconButton(
                    tooltip: 'Copiar log JSON',
                    icon: const Icon(Icons.content_copy, size: 18),
                    onPressed: logs.isEmpty ? null : _exportLogs,
                  ),
                  IconButton(
                    tooltip: 'Limpiar log',
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () async {
                      await AndroidBridge.clearDnsLogs();
                      if (mounted) setState(() => _recentLogs = []);
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (logs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Activa el cortafuegos para inspeccionar consultas DNS reales de tu teléfono.',
                style: TextStyle(color: AuraTheme.textMuted, fontSize: 12),
              ),
            )
          else
            ...logs.take(25).map(
                  (item) => Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AuraTheme.amoledBlack,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: item.isBlocked
                            ? AuraTheme.alertRed.withAlpha(90)
                            : AuraTheme.glassBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: item.isBlocked
                                ? AuraTheme.alertRed.withAlpha(45)
                                : AuraTheme.alertSafe.withAlpha(45),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.isBlocked ? 'BLOQ' : 'OK',
                            style: TextStyle(
                              color: item.isBlocked
                                  ? AuraTheme.alertRed
                                  : AuraTheme.alertSafe,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.domain,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                item.category,
                                style: const TextStyle(
                                  color: AuraTheme.textMuted,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: item.isBlocked
                              ? 'Permitir dominio'
                              : 'Bloquear dominio',
                          icon: Icon(
                            item.isBlocked ? Icons.check : Icons.block,
                            size: 16,
                            color: item.isBlocked
                                ? AuraTheme.alertSafe
                                : AuraTheme.alertRed,
                          ),
                          onPressed: () async {
                            if (item.isBlocked) {
                              await AndroidBridge.addCustomAllowedDomain(
                                  item.domain);
                            } else {
                              await AndroidBridge.addCustomBlockedDomain(
                                  item.domain);
                            }
                            await _loadRules();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildMetricTile(String title, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.all(14),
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
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
