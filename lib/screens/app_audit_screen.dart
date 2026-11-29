import 'package:flutter/material.dart';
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
  List<AppAuditItem> _apps = [];
  AuditFilter _activeFilter = AuditFilter.all;

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    setState(() => _isLoading = true);
    final apps = await AndroidBridge.fetchInstalledApps();
    if (mounted) {
      setState(() {
        _apps = apps;
        _isLoading = false;
      });
    }
  }

  List<AppAuditItem> get _filteredApps {
    switch (_activeFilter) {
      case AuditFilter.highRisk:
        return _apps.where((a) => a.riskScore >= 50).toList();
      case AuditFilter.sideloaded:
        return _apps.where((a) => a.isSideloaded).toList();
      case AuditFilter.accessibility:
        return _apps.where((a) => a.hasAccessibility).toList();
      case AuditFilter.all:
      default:
        return _apps;
    }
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
              const SizedBox(height: 16),
              _buildFilterChips(),
              const SizedBox(height: 16),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: AuraTheme.cyanCore))
                    : _filteredApps.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            itemCount: _filteredApps.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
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
        border: Border.all(color: AuraTheme.cyanCore.withOpacity(0.2)),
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
              _buildMetricBadge('ANALYZED', '${_apps.length}', AuraTheme.cyanCore),
              const SizedBox(width: 12),
              _buildMetricBadge('HIGH RISK', '$totalHighRisk', totalHighRisk > 0 ? AuraTheme.neonViolet : Colors.greenAccent),
              const SizedBox(width: 12),
              _buildMetricBadge('SIDELOADED', '$totalSideloaded', totalSideloaded > 0 ? Colors.orangeAccent : AuraTheme.cyanCore),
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
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 9, letterSpacing: 0.5)),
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
      label: Text(label, style: TextStyle(color: isSelected ? AuraTheme.background : Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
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

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AuraTheme.surfaceGlass,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: riskColor.withOpacity(0.3)),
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
                    Text(app.appName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                    Text(app.packageName, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: riskColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: riskColor),
                ),
                child: Text('RISK ${app.riskScore}%', style: TextStyle(color: riskColor, fontWeight: FontWeight.bold, fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (app.isSideloaded) _buildTag('SIDELOADED', Colors.orangeAccent),
              if (app.hasAccessibility) _buildTag('ACCESSIBILITY ACTIVE', AuraTheme.neonViolet),
              ...app.permissions.map((p) => _buildTag(p.replaceAll('android.permission.', ''), Colors.white60)),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                backgroundColor: AuraTheme.cyanCore.withOpacity(0.1),
              ),
              onPressed: () => AndroidBridge.openAppSettings(app.packageName),
              child: const Text('OPEN IN SETTINGS', style: TextStyle(color: AuraTheme.cyanCore, fontSize: 11, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w600)),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Text(
        'NO APPS FOUND MATCHING FILTER',
        style: TextStyle(color: Colors.white.withOpacity(0.4), letterSpacing: 1.0, fontSize: 12),
      ),
    );
  }
}