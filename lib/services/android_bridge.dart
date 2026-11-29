import 'package:flutter/services.dart';

class AndroidBridge {
  static const MethodChannel _methodChannel = MethodChannel('com.auramo.defense/vpn_control');
  static const EventChannel _eventChannel = EventChannel('com.auramo.defense/network_stream');

  static Future<bool> startVpn() async {
    try {
      final bool result = await _methodChannel.invokeMethod('startVpn');
      return result;
    } on PlatformException catch (_) {
      return false;
    }
  }

  static Future<bool> stopVpn() async {
    try {
      final bool result = await _methodChannel.invokeMethod('stopVpn');
      return result;
    } on PlatformException catch (_) {
      return false;
    }
  }

  static Future<bool> isVpnActive() async {
    try {
      final bool result = await _methodChannel.invokeMethod('isVpnActive');
      return result;
    } on PlatformException catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> getTelemetryStats() async {
    try {
      final Map<dynamic, dynamic>? result = await _methodChannel.invokeMethod('getTelemetryStats');
      if (result != null) {
        return Map<String, dynamic>.from(result);
      }
    } on PlatformException catch (_) {}
    return {'queries': 0, 'blocked': 0};
  }

  static Stream<dynamic> get networkTelemetryStream {
    return _eventChannel.receiveBroadcastStream();
  }
}