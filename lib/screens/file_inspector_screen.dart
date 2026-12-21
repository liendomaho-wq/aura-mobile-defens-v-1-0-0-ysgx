import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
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
  List<PhishingAnalysisResult> _phishingHistory = [];
  bool _isInspecting = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final raw = await AndroidBridge.getForensicHistoryJson();
    if (!mounted) return;
    final items = PhishingAnalyzer.importHistoryFromJson(raw);
    if (items.isNotEmpty) {
      setState(() => _phishingHistory = items);
    }
  }

  Future<void> _persistHistory() async {
    final jsonStr = PhishingAnalyzer.exportHistoryToJson(
      _phishingHistory.take(40).toList(),
    );
    await AndroidBridge.saveForensicHistoryJson(jsonStr);
  }

  Future<void> _pickAndInspectFile() async {
    setState(() => _isInspecting = true);
    final res = await AndroidBridge.pickAndInspectFile();
    if (!mounted) return;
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
    _persistHistory();
  }

  Future<void> _copyText(String text, String msg) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuraTheme.backgroundDark,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Inspección de Archivos & Anti-Phishing',
              style: AuraTheme.titleStyle,
            ),
            const SizedBox(height: 16),
            _buildFileCard(),
            const SizedBox(height: 20),
            _buildPhishingCard(),
            if (_phishingHistory.isNotEmpty) ...[
              const SizedBox(height: 20),
              _buildHistoryList(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFileCard() {
    final details = _fileDetails;
    final dangerous =
        (details?['dangerousPermissions'] as List?)?.cast<dynamic>() ?? [];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AuraTheme.glassCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Análisis Estático de APK / SHA-256 & MD5',
            style: TextStyle(
              color: AuraTheme.neonCyan,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _isInspecting ? null : _pickAndInspectFile,
            style: ElevatedButton.styleFrom(backgroundColor: AuraTheme.neonViolet),
            icon: const Icon(Icons.upload_file, size: 18),
            label: Text(
              _isInspecting ? 'Analizando...' : 'Seleccionar Archivo u APK',
            ),
          ),
          if (details != null) ...[
            const SizedBox(height: 12),
            Text(
              'Archivo: ${details['fileName'] ?? 'Desconocido'} (${details['fileSizeBytes'] ?? 0} bytes)',
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: SelectableText(
                    'SHA-256: ${details['sha256'] ?? 'N/A'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
                IconButton(
                  tooltip: 'Copiar SHA-256',
                  icon: const Icon(Icons.content_copy,
                      size: 16, color: AuraTheme.neonCyan),
                  onPressed: () => _copyText(
                    details['sha256']?.toString() ?? '',
                    'Hash SHA-256 copiado',
                  ),
                ),
              ],
            ),
            if (details['md5'] != null)
              SelectableText(
                'MD5: ${details['md5']}',
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
            if (details['isApk'] == true) ...[
              const Divider(color: Colors.white12, height: 18),
              Text(
                'App: ${details['appLabel'] ?? details['packageName']}',
                style: const TextStyle(
                  color: AuraTheme.neonCyan,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Paquete: ${details['packageName']} · v${details['versionName']}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              Text(
                'SDK: min ${details['minSdk'] ?? '?'} / target ${details['targetSdk'] ?? '?'} · Riesgo APK: ${details['apkRiskScore'] ?? 0}/100',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              if (details['isDebuggable'] == true)
                const Text(
                  'ALERTA: APK compilado en modo DEBUGGABLE',
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              if (details['certSha256'] != null)
                Text(
                  'Firma Cert SHA-256: ${details['certSha256']}',
                  style: const TextStyle(color: Colors.white54, fontSize: 10),
                ),
              const SizedBox(height: 4),
              Text(
                'Permisos Peligrosos: ${dangerous.isEmpty ? 'Ninguno' : dangerous.join(', ')}',
                style: TextStyle(
                  color:
                      dangerous.isEmpty ? Colors.greenAccent : Colors.redAccent,
                  fontSize: 12,
                ),
              ),
            ],
          ],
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
          const Text(
            'Motor Anti-Phishing Offline',
            style: TextStyle(
              color: AuraTheme.neonCyan,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _urlController,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              hintText: 'https://ejemplo.com o xn--...',
              hintStyle: TextStyle(color: Colors.white38),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: AuraTheme.neonViolet),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: AuraTheme.neonCyan),
              ),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: _analyzePhishingUrl,
            style: ElevatedButton.styleFrom(backgroundColor: AuraTheme.neonCyan),
            child: const Text(
              'Analizar Enlace',
              style:
                  TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
          if (_urlResult != null) ...[
            const SizedBox(height: 12),
            Text(
              'Puntaje de Riesgo: ${_urlResult!.riskScore}/100',
              style: TextStyle(
                color: _urlResult!.isSuspicious
                    ? Colors.redAccent
                    : Colors.greenAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
            ..._urlResult!.detectedThreats.map(
              (t) => Text(
                '• $t',
                style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
              ),
            ),
          ],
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Historial Forense Persistente',
                style:
                    TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Exportar JSON',
                    icon: const Icon(Icons.content_copy,
                        size: 18, color: AuraTheme.neonCyan),
                    onPressed: () => _copyText(
                      PhishingAnalyzer.exportHistoryToJson(_phishingHistory),
                      'Historial forense JSON copiado',
                    ),
                  ),
                  IconButton(
                    tooltip: 'Limpiar historial',
                    icon: const Icon(Icons.delete_outline,
                        size: 18, color: Colors.white70),
                    onPressed: () {
                      setState(() => _phishingHistory = []);
                      _persistHistory();
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._phishingHistory.map(
            (item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '${item.url} -> Riesgo: ${item.riskScore}/100',
                style: TextStyle(
                  color: item.isSuspicious ? Colors.redAccent : Colors.white70,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
