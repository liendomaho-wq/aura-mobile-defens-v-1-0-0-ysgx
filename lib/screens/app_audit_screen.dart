import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/defense_models.dart';
import '../services/android_bridge.dart';
import '../theme/aura_theme.dart';

enum AuditFilter { all, highRisk, sideloaded, accessibility }

class AppAuditScreen extends StatefulWidget {
  const AppAuditScreen({super.key});

  @override
  State<AppAuditScreen> createState() => _AppAuditScreenState();
}

class _AppAuditScreenState extends State<AppAuditScreen> {
  bool _isLoading = true;
  String? _loadError;
  List<AppAuditItem> _apps = [];
  AuditFilter _activeFilter = AuditFilter.all;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    final result = await AndroidBridge.fetchInstalledAppsResult();
    if (!mounted) return;
    setState(() {
      if (result['available'] == true) {
        _loadError = null;
        _apps = (result['apps'] as List<dynamic>? ?? [])
            .whereType<Map>()
            .map((e) => AppAuditItem.fromMap(Map<String, dynamic>.from(e)))
            .toList();
      } else {
        _apps = [];
        _loadError = result['error']?.toString() ??
            'No se pudo auditar las apps instaladas.';
      }
      _isLoading = false;
    });
  }

  List<AppAuditItem> get _filteredApps {
    Iterable<AppAuditItem> list = _apps;
    switch (_activeFilter) {
      case AuditFilter.highRisk:
        list = list.where((a) => a.riskScore >= 50);
        break;
      case AuditFilter.sideloaded:
        list = list.where((a) => a.isSideloaded);
        break;
      case AuditFilter.accessibility:
        list = list.where((a) => a.hasAccessibility);
        break;
      case AuditFilter.all:
        break;
    }
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((a) =>
          a.appName.toLowerCase().contains(q) ||
          a.packageName.toLowerCase().contains(q));
    }
    return list.toList();
  }

  void _showAppDetails(AppAuditItem app) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AuraTheme.amoledBlack,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            app.appName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          Text(
                            '${app.packageName} · v${app.versionName}',
                            style: const TextStyle(
                              color: AuraTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Chip(
                      label: Text(
                        'RIESGO ${app.riskScore}%',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _detailRow('Origen', app.installerName),
                _detailRow('Target SDK', 'API ${app.targetSdk}'),
                _detailRow(
                    'Admin Dispositivo', app.isDeviceAdmin ? 'SÍ' : 'No'),
                _detailRow(
                    'Accesibilidad', app.hasAccessibility ? 'ACTIVA' : 'No'),
                if (app.sha256Signature.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Firma SHA-256:',
                    style: TextStyle(color: AuraTheme.cyanNeon, fontSize: 12),
                  ),
                  SelectableText(
                    app.sha256Signature,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
                if (app.riskReasons.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Motivos de Riesgo:',
                    style: TextStyle(
                      color: Colors.orangeAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...app.riskReasons.map(
                    (r) => Text(
                      '• $r',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'Permisos sensibles (${app.permissions.length}): concedidos vs declarados',
                  style: const TextStyle(
                    color: AuraTheme.cyanNeon,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: app.permissions.isEmpty
                      ? [
                          const Text(
                            'Ningún permiso sensible declarado',
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          )
                        ]
                      : [
                          ...app.grantedPermissions.map(
                            (p) => _buildTag(
                              '${p.replaceAll('android.permission.', '')} · concedido',
                              Colors.orangeAccent,
                            ),
                          ),
                          ...app.declaredOnlyPermissions.map(
                            (p) => _buildTag(
                              '${p.replaceAll('android.permission.', '')} · declarado',
                              Colors.white70,
                            ),
                          ),
                          if (app.grantedPermissions.isEmpty &&
                              app.declaredOnlyPermissions.isEmpty)
                            ...app.permissions.map(
                              (p) => _buildTag(
                                '${p.replaceAll('android.permission.', '')} · declarado',
                                Colors.white70,
                              ),
                            ),
                        ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.content_copy, size: 16),
                        label: const Text('Copiar JSON'),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final navigator = Navigator.of(ctx);
                          await Clipboard.setData(
                            ClipboardData(text: jsonEncode(app.toJson())),
                          );
                          navigator.pop();
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Ficha de app copiada en JSON'),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AuraTheme.cyanCore,
                          foregroundColor: Colors.black,
                        ),
                        icon: const Icon(Icons.settings, size: 16),
                        label: const Text('Ajustes'),
                        onPressed: () =>
                            AndroidBridge.openAppSettings(app.packageName),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white54, fontSize: 12)),
          Text(val, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuraTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 12),
              TextField(
                style: const TextStyle(color: Colors.white, fontSize: 13),
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Buscar app o paquete...',
                  hintStyle: const TextStyle(color: Colors.white38),
                  prefixIcon:
                      const Icon(Icons.search, color: AuraTheme.cyanCore),
                  filled: true,
                  fillColor: AuraTheme.surfaceGlass,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildFilterChips(),
              const SizedBox(height: 12),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AuraTheme.cyanCore,
                        ),
                      )
                    : _loadError != null
                        ? _buildErrorState()
                        : _filteredApps.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            itemCount: _filteredApps.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              return _buildAppTile(_filteredApps[index]);
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final totalHighRisk = _apps.where((a) => a.riskScore >= 50).length;
    final totalSideloaded = _apps.where((a) => a.isSideloaded).length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AuraTheme.surfaceGlass,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AuraTheme.cyanCore.withAlpha(51)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('APP AUDITOR', style: AuraTheme.titleStyle),
              IconButton(
                icon: const Icon(Icons.refresh, color: AuraTheme.cyanCore),
                onPressed: _loadApps,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildMetricBadge(
                  'ANALYZED', '${_apps.length}', AuraTheme.cyanCore),
              const SizedBox(width: 12),
              _buildMetricBadge(
                'HIGH RISK',
                '$totalHighRisk',
                totalHighRisk > 0 ? AuraTheme.neonViolet : Colors.greenAccent,
              ),
              const SizedBox(width: 12),
              _buildMetricBadge(
                'SIDELOADED',
                '$totalSideloaded',
                totalSideloaded > 0 ? Colors.orangeAccent : AuraTheme.cyanCore,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricBadge(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withAlpha(25),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withAlpha(76)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildChip('ALL', AuditFilter.all),
          const SizedBox(width: 8),
          _buildChip('HIGH RISK', AuditFilter.highRisk),
          const SizedBox(width: 8),
          _buildChip('SIDELOADED', AuditFilter.sideloaded),
          const SizedBox(width: 8),
          _buildChip('ACCESSIBILITY', AuditFilter.accessibility),
        ],
      ),
    );
  }

  Widget _buildChip(String label, AuditFilter filter) {
    final isSelected = _activeFilter == filter;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: isSelected ? AuraTheme.background : Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
      selected: isSelected,
      selectedColor: AuraTheme.cyanCore,
      backgroundColor: AuraTheme.surfaceGlass,
      onSelected: (_) => setState(() => _activeFilter = filter),
    );
  }

  Widget _buildAppTile(AppAuditItem app) {
    final riskColor = app.riskScore >= 70
        ? AuraTheme.neonViolet
        : app.riskScore >= 40
            ? Colors.orangeAccent
            : AuraTheme.cyanCore;

    return InkWell(
      onTap: () => _showAppDetails(app),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AuraTheme.surfaceGlass,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: riskColor.withAlpha(76)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app.appName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${app.packageName} · ${app.installerName}',
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: riskColor.withAlpha(38),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: riskColor),
                  ),
                  child: Text(
                    'RISK ${app.riskScore}%',
                    style: TextStyle(
                      color: riskColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (app.isSideloaded)
                  _buildTag('SIDELOADED', Colors.orangeAccent),
                if (app.hasAccessibility)
                  _buildTag('ACCESSIBILITY ACTIVE', AuraTheme.neonViolet),
                if (app.isDeviceAdmin)
                  _buildTag('DEVICE ADMIN', Colors.redAccent),
                if (app.targetSdk < 29)
                  _buildTag('SDK API ${app.targetSdk}', Colors.amberAccent),
                ...app.grantedPermissions.take(4).map(
                      (p) => _buildTag(
                        '${p.replaceAll('android.permission.', '')} · concedido',
                        Colors.orangeAccent,
                      ),
                    ),
                ...app.declaredOnlyPermissions.take(3).map(
                      (p) => _buildTag(
                        '${p.replaceAll('android.permission.', '')} · declarado',
                        Colors.white60,
                      ),
                    ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Toca para ver firma SHA-256 y detalles',
                  style: TextStyle(color: Colors.white38, fontSize: 10),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    backgroundColor: AuraTheme.cyanCore.withAlpha(25),
                  ),
                  onPressed: () =>
                      AndroidBridge.openAppSettings(app.packageName),
                  child: const Text(
                    'OPEN IN SETTINGS',
                    style: TextStyle(
                      color: AuraTheme.cyanCore,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withAlpha(76)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Text(
        'NO APPS FOUND MATCHING FILTER',
        style: TextStyle(
          color: Colors.white.withAlpha(102),
          letterSpacing: 1.0,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          _loadError ?? 'No se pudo auditar las apps instaladas.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AuraTheme.alertWarning,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
