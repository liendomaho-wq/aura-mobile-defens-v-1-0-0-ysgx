import 'package:flutter/services.dart';

class AndroidBridge {
  static const MethodChannel _channel =
      MethodChannel('com.auramo.defense/native');

  static Future<Map<String, dynamic>> getSystemTelemetry() async {
    try {
      final Map<dynamic, dynamic>? result =
          await _channel.invokeMethod('getTelemetry');
      if (result != null) {
        return Map<String, dynamic>.from(result);
      }
    } on MissingPluginException {
      // Safe fallback for testing on non-Android platforms or preview mode
      return {
        'isRooted': false,
        'vpnActive': false,
        'threatScore': 98,
        'wifiSsid': 'Aura-Secured-Net',
        'status': 'Simulated/Platform Native Bridge Fallback'
      };
    } catch (e) {
      return {'error': e.toString(), 'isRooted': false, 'threatScore': 0};
    }
    return {'isRooted': false, 'threatScore': 100};
  }

  static Future<bool> checkRootStatus() async {
    try {
      final bool isRooted = await _channel.invokeMethod('checkRoot');
      return isRooted;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
