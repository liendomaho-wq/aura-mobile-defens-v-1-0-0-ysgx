import 'package:flutter/material.dart';
import '../services/android_bridge.dart';
import '../services/phishing_analyzer.dart';
import '../theme/aura_theme.dart';

class FileInspectorScreen extends StatefulWidget {
  const FileInspectorScreen({super.key});

  @override
  State<FileInspectorScreen> createState() => _FileInspectorScreenState();
}

class _FileInspectorScreenState extends State<FileInspectorScreen> {
  Map<String, dynamic>? _fileDetails;
  final TextEditingController _urlController = TextEditingController();
  PhishingAnalysisResult? _urlResult;
  final List<PhishingAnalysisResult> _phishingHistory = [];
  bool _isInspecting = false;

  Future<void> _pickAndInspectFile() async {
    setState(() => _isInspecting = true);
    final res = await AndroidBridge.pickAndInspectFile();
    setState(() {
      _fileDetails = res;
      _isInspecting = false;
    });
  }

  void _analyzePhishingUrl() {
    if (_urlController.text.trim().isEmpty) return;
    final res = PhishingAnalyzer.analyzeUrl(_urlController.text.trim());
    setState(() {
      _urlResult = res;
      _phishingHistory.insert(0, res);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuraTheme.backgroundDark,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Inspección de Archivos & Anti-Phishing', style: AuraTheme.titleStyle),
            const SizedBox(height: 16),
            _buildFileCard(),
            const SizedBox(height: 20),
            _buildPhishingCard(),
            if (_phishingHistory.isNotEmpty) ...[
              const SizedBox(height: 20),
              _buildHistoryList(),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildFileCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AuraTheme.glassCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Análisis Estático de APK / SHA-256', style: TextStyle(color: AuraTheme.neonCyan, fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: _isInspecting ? null : _pickAndInspectFile,
            style: ElevatedButton.styleFrom(backgroundColor: AuraTheme.neonViolet),
            child: Text(_isInspecting ? 'Analizando...' : 'Seleccionar Archivo u APK'),
          ),
          if (_fileDetails != null) ...[
            const SizedBox(height: 12),
            Text('SHA-256: ${_fileDetails!['sha256'] ?? 'N/A'}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
            if (_fileDetails!['isApk'] == true) ...[
              const SizedBox(height: 6),
              Text('Paquete: ${_fileDetails!['packageName']}', style: const TextStyle(color: AuraTheme.neonCyan)),
              Text('Versión: ${_fileDetails!['versionName']}', style: const TextStyle(color: Colors.white)),
              Text('Permisos Peligrosos: ${(_fileDetails!['dangerousPermissions'] as List?)?.join(', ') ?? 'Ninguno'}', style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
            ]
          ]
        ],
      ),
    );
  }

  Widget _buildPhishingCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AuraTheme.glassCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Motor Anti-Phishing Offline', style: TextStyle(color: AuraTheme.neonCyan, fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          TextField(
            controller: _urlController,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              hintText: 'https://ejemplo.com o xn--...',
              hintStyle: TextStyle(color: Colors.white38),
              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AuraTheme.neonViolet)),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AuraTheme.neonCyan)),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: _analyzePhishingUrl,
            style: ElevatedButton.styleFrom(backgroundColor: AuraTheme.neonCyan),
            child: const Text('Analizar Enlace', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
          if (_urlResult != null) ...[
            const SizedBox(height: 12),
            Text('Puntaje de Riesgo: ${_urlResult!.riskScore}/100', style: TextStyle(color: _urlResult!.isSuspicious ? Colors.redAccent : Colors.greenAccent, fontWeight: FontWeight.bold)),
            ..._urlResult!.detectedThreats.map((t) => Text('• $t', style: const TextStyle(color: Colors.amberAccent, fontSize: 12))),
          ]
        ],
      ),
    );
  }

  Widget _buildHistoryList() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AuraTheme.glassCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Historial Forense Reciente', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._phishingHistory.map((item) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text('${item.url} -> Riesgo: ${item.riskScore}', style: TextStyle(color: item.isSuspicious ? Colors.redAccent : Colors.white70, fontSize: 12)),
          )),
        ],
      ),
    );
  }
}