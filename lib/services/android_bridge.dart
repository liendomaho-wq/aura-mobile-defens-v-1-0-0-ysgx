import 'package:flutter/services.dart';

class AndroidBridge {
  static const MethodChannel _channel = MethodChannel('com.auramo.defense/native');

  static Future<Map<String, dynamic>?> pickAndInspectFile() async {
    try {
      final res = await _channel.invokeMethod('pickAndInspectFile');
      if (res != null) return Map<String, dynamic>.from(res);
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> inspectNetworkTrust() async {
    try {
      final res = await _channel.invokeMethod('inspectNetworkTrust');
      if (res != null) return Map<String, dynamic>.from(res);
    } catch (_) {}
    return null;
  }

  static Future<List<Map<String, dynamic>>> getInstalledApps() async {
    try {
      final List<dynamic>? res = await _channel.invokeMethod('getInstalledApps');
      if (res != null) {
        return res.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<bool> startVpnService() async {
    try {
      final bool? res = await _channel.invokeMethod('startVpnService');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> stopVpnService() async {
    try {
      final bool? res = await _channel.invokeMethod('stopVpnService');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }
}