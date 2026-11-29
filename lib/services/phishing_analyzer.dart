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

  factory PhishingAnalysisResult.fromJson(Map<String, dynamic> map) {
    return PhishingAnalysisResult(
      url: map['url']?.toString() ?? '',
      isSuspicious: map['isSuspicious'] == true,
      riskScore: (map['riskScore'] as num?)?.toInt() ?? 0,
      detectedThreats: (map['detectedThreats'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      timestamp: DateTime.tryParse(map['timestamp']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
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
    '.buzz',
    '.cam',
    '.loan',
    '.rest',
    '.cfd',
  ];

  static const List<String> shorteners = [
    'bit.ly',
    'tinyurl.com',
    't.co',
    'is.gd',
    'cutt.ly',
    'rb.gy',
    'ow.ly',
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
    'binance',
    'mercadolibre',
    'banesco',
    'provincial',
    'mercantil',
    'whatsapp',
    'soporte',
  ];

  static PhishingAnalysisResult analyzeUrl(String input) {
    final rawUrl = input.trim();
    final threats = <String>[];
    int score = 0;

    final hasHttp = rawUrl.toLowerCase().startsWith('http://');
    final uri =
        Uri.tryParse(rawUrl.startsWith('http') ? rawUrl : 'https://$rawUrl');
    final host = uri?.host.toLowerCase() ?? '';
    final lowerUrl = rawUrl.toLowerCase();

    if (host.contains('xn--')) {
      score += 40;
      threats.add('Ataque Homógrafo Punycode (IDN spoofing)');
    }

    if (host.codeUnits.any((c) => c > 127)) {
      score += 40;
      threats.add('Caracteres Unicode no ASCII en el dominio (posible suplantación)');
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

    if (shorteners.any((s) => host == s || host.endsWith('.$s'))) {
      score += 25;
      threats.add('Acortador de enlaces que oculta el destino real ($host)');
    }

    final parts = host.split('.');
    if (parts.length > 4) {
      score += 20;
      threats.add('Exceso de subdominios sospechosos (${parts.length} niveles)');
    }

    for (final kw in keywords) {
      if (host.contains(kw) && !host.startsWith(kw)) {
        score += 15;
        threats.add('Palabra clave sensible en subdominio ($kw)');
      }
    }

    if (rawUrl.contains('@')) {
      score += 30;
      threats.add('Símbolo @ en URL (posible manipulación de credenciales)');
    }

    if (lowerUrl.contains('password=') ||
        lowerUrl.contains('seed=') ||
        lowerUrl.contains('mnemonic=') ||
        lowerUrl.contains('otp=')) {
      score += 25;
      threats.add('Parámetros sensibles expuestos en la URL');
    }

    if (hasHttp && keywords.any((kw) => lowerUrl.contains(kw))) {
      score += 15;
      threats.add('HTTP sin cifrar en enlace con términos sensibles');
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

  static List<PhishingAnalysisResult> importHistoryFromJson(String jsonStr) {
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) =>
                PhishingAnalysisResult.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    return [];
  }
}
