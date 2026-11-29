import 'dart:async';
import 'package:flutter/services.dart';

class AndroidBridge {
  static const MethodChannel _methodChannel = MethodChannel('com.auramo.defense/network_guard');
  static const EventChannel _eventChannel = EventChannel('com.auramo.defense/network_events');

  static Future<bool> startFirewall() async {
    try {
      final bool result = await _methodChannel.invokeMethod('startFirewall');
      return result;
    } on PlatformException catch (_) {
      return false;
    }
  }

  static Future<bool> stopFirewall() async {
    try {
      final bool result = await _methodChannel.invokeMethod('stopFirewall');
      return result;
    } on PlatformException catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> getFirewallStatus() async {
    try {
      final Map<dynamic, dynamic> result = await _methodChannel.invokeMethod('getFirewallStatus');
      return Map<String, dynamic>.from(result);
    } on PlatformException catch (_) {
      return {'active': false, 'blockedCount': 0, 'totalQueries': 0};
    }
  }

  static Stream<String> get networkLogs {
    return _eventChannel.receiveBroadcastStream().map((event) => event.toString());
  }
}