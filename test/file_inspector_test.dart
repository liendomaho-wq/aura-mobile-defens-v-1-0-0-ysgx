import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/services/phishing_analyzer.dart';

void main() {
  group('PhishingAnalyzer Tests', () {
    test('Detects Punycode Homograph attack', () {
      final result = PhishingAnalyzer.analyzeUrl('http://xn--pypal-4ve.com');
      expect(result.isSuspicious, isTrue);
      expect(result.detectedThreats.any((t) => t.contains('Punycode')), isTrue);
    });

    test('Detects direct IP address host', () {
      final result = PhishingAnalyzer.analyzeUrl('http://192.168.1.1/login');
      expect(result.isSuspicious, isTrue);
      expect(result.detectedThreats.any((t) => t.contains('IP directa')), isTrue);
    });

    test('Detects high risk TLD', () {
      final result = PhishingAnalyzer.analyzeUrl('https://mybank.update.zip');
      expect(result.isSuspicious, isTrue);
      expect(result.detectedThreats.any((t) => t.contains('TLD de alto riesgo')), isTrue);
    });

    test('Detects URL shortener and @ credential trick', () {
      final result = PhishingAnalyzer.analyzeUrl('https://bank.com@bit.ly/verify');
      expect(result.isSuspicious, isTrue);
      expect(result.riskScore, greaterThanOrEqualTo(50));
    });

    test('Safe URL returns low score', () {
      final result = PhishingAnalyzer.analyzeUrl('https://flutter.dev');
      expect(result.isSuspicious, isFalse);
      expect(result.riskScore, equals(0));
    });

    test('Exports and imports forensic JSON history', () {
      final item = PhishingAnalyzer.analyzeUrl('https://flutter.dev');
      final raw = PhishingAnalyzer.exportHistoryToJson([item]);
      final parsed = PhishingAnalyzer.importHistoryFromJson(raw);
      expect(parsed.length, equals(1));
      expect(parsed.first.url, equals('https://flutter.dev'));
    });
  });
}
