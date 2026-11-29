import 'package:flutter/services.dart';
import '../models/defense_models.dart';

class AndroidBridge {
  static const MethodChannel _channel = MethodChannel('com.auramo.defense/native');

  static Future<PulseTelemetry> fetchEnginePulse() async {
    try {
      final Map<dynamic, dynamic>? result = await _channel.invokeMethod('getEnginePulse');
      if (result != null) {
        return PulseTelemetry.fromMap(result);
      }
    } on PlatformException catch (_) {}
    return PulseTelemetry.fallback();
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

  static Future<bool> getVpnState() async {
    try {
      final bool? result = await _channel.invokeMethod('getVpnState');
      return result ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }

  static Future<List<AppAuditItem>> fetchInstalledApps() async {
    try {
      final List<dynamic>? result = await _channel.invokeListMethod('getAuditApps');
      if (result != null) {
        return result.map((item) => AppAuditItem.fromMap(Map<String, dynamic>.from(item))).toList();
      }
    } on PlatformException catch (_) {}
    return [];
  }

  static Future<bool> openAppSettings(String packageName) async {
    try {
      final bool? result = await _channel.invokeMethod('openAppSettings', {'packageName': packageName});
      return result ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }
}