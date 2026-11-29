import 'dart:convert';

class PhishingAnalysisResult {
  final String url;
  final bool isSuspicious;
  final int riskScore;
  final List<String> detectedThreats;
  final DateTime timestamp;

  PhishingAnalysisResult({
    required this.url,
    required this.isSuspicious,
    required this.riskScore,
    required this.detectedThreats,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'url': url,
        'isSuspicious': isSuspicious,
        'riskScore': riskScore,
        'detectedThreats': detectedThreats,
        'timestamp': timestamp.toIso8601String(),
      };
}

class PhishingAnalyzer {
  static const List<String> highRiskTlds = [
    '.zip',
    '.mov',
    '.top',
    '.xyz',
    '.work',
    '.click',
    '.gq',
    '.ml',
    '.cf',
    '.tk',
  ];

  static const List<String> keywords = [
    'login',
    'verify',
    'update',
    'banking',
    'secure',
    'account',
    'wallet',
    'paypal',
  ];

  static PhishingAnalysisResult analyzeUrl(String input) {
    final rawUrl = input.trim();
    final threats = <String>[];
    int score = 0;

    final uri =
        Uri.tryParse(rawUrl.startsWith('http') ? rawUrl : 'http://$rawUrl');
    final host = uri?.host.toLowerCase() ?? '';

    if (host.contains('xn--')) {
      score += 40;
      threats.add('Ataque Homógrafo Punycode (IDN spoofing)');
    }

    final ipRegex = RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$');
    if (ipRegex.hasMatch(host)) {
      score += 35;
      threats.add('Dirección IP directa detectada en lugar de dominio');
    }

    for (final tld in highRiskTlds) {
      if (host.endsWith(tld)) {
        score += 25;
        threats.add('TLD de alto riesgo o engañoso ($tld)');
        break;
      }
    }

    final parts = host.split('.');
    if (parts.length > 4) {
      score += 20;
      threats.add('Exceso de subdominios sospechosos');
    }

    for (final kw in keywords) {
      if (host.contains(kw) && !host.startsWith(kw)) {
        score += 15;
        threats.add('Palabra clave bancaria/seguridad en subdominio ($kw)');
      }
    }

    if (rawUrl.contains('@')) {
      score += 30;
      threats.add('Símbolo @ en URL (posible manipulación de credenciales)');
    }

    score = score.clamp(0, 100);
    return PhishingAnalysisResult(
      url: rawUrl,
      isSuspicious: score >= 30,
      riskScore: score,
      detectedThreats: threats,
      timestamp: DateTime.now(),
    );
  }

  static String exportHistoryToJson(List<PhishingAnalysisResult> history) {
    return jsonEncode(history.map((e) => e.toJson()).toList());
  }
}
