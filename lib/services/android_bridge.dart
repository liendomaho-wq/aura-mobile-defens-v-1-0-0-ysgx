import 'package:flutter/services.dart';
import '../models/defense_models.dart';

class AndroidBridge {
  static const MethodChannel _channel = MethodChannel('com.auramo.defense/native');

  static Future<SystemMetrics> getMetrics() async {
    try {
      final Map<dynamic, dynamic>? result = await _channel.invokeMethod('getSystemMetrics');
      if (result != null) {
        return SystemMetrics.fromMap(result);
      }
    } on PlatformException catch (_) {}
    return SystemMetrics.fallback();
  }

  static Future<bool> startVpn() async {
    try {
      final bool? result = await _channel.invokeMethod('startVpn');
      return result ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }

  static Future<bool> stopVpn() async {
    try {
      final bool? result = await _channel.invokeMethod('stopVpn');
      return result ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }

  static Future<List<AppAuditInfo>> getInstalledApps() async {
    try {
      final List<dynamic>? result = await _channel.invokeMethod('getInstalledApps');
      if (result != null) {
        return result.map((item) => AppAuditInfo.fromMap(Map<String, dynamic>.from(item))).toList();
      }
    } on PlatformException catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> getNetworkPostureStatus() async {
    try {
      final Map<dynamic, dynamic>? result = await _channel.invokeMethod('getNetworkPostureStatus');
      if (result != null) {
        return Map<String, dynamic>.from(result);
      }
    } on PlatformException catch (_) {}
    return {
      'isConnected': false,
      'isWifi': false,
      'isCellular': false,
      'wifiSSID': 'Desconocido (Modo Demo)',
      'wifiSecurity': 'WPA2/WPA3 Estándar',
      'isCaptivePortal': false,
      'privateDnsMode': 'hostname',
      'privateDnsSpecifier': 'dns.quad9.net',
      'isDeviceSecure': true,
      'usbDebugging': false,
    };
  }

  static Future<Map<String, dynamic>> inspectTlsCertificate(String domain) async {
    try {
      final Map<dynamic, dynamic>? result = await _channel.invokeMethod('inspectTlsCertificate', {'domain': domain});
      if (result != null) {
        return Map<String, dynamic>.from(result);
      }
    } on PlatformException catch (_) {}
    return {
      'success': true,
      'domain': domain,
      'subject': 'CN=$domain, O=Demo Telemetry Authority',
      'issuer': 'CN=Aura Cyber Security Root CA',
      'validFrom': DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch,
      'validUntil': DateTime.now().add(const Duration(days: 335)).millisecondsSinceEpoch,
      'sigAlgName': 'SHA256withRSA',
      'isExpired': false,
    };
  }
}