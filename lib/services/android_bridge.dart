import 'package:flutter/services.dart';
import '../models/defense_models.dart';

class AndroidBridge {
  static const MethodChannel _channel =
      MethodChannel('com.auramo.defense/native');
  static const EventChannel _telemetryChannel =
      EventChannel('com.auramo.defense/network_telemetry');

  static const String nativeUnavailable =
      'El motor nativo de Android no está disponible en este entorno.';

  static Map<String, dynamic> unavailable(String error) => {
        'available': false,
        'error': error,
      };

  static Future<Map<String, dynamic>> getSystemTelemetry() async {
    try {
      final res = await _channel.invokeMethod('getSystemTelemetry');
      if (res is Map) {
        final map = Map<String, dynamic>.from(res);
        map['available'] = map['available'] != false;
        return map;
      }
      return unavailable('La telemetría nativa devolvió un formato inválido.');
    } on MissingPluginException {
      return unavailable(nativeUnavailable);
    } catch (e) {
      return unavailable('No se pudo leer la telemetría nativa: $e');
    }
  }

  static Future<bool> isVpnActive() async {
    try {
      final bool? res = await _channel.invokeMethod('isVpnActive');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Stream<dynamic> get networkTelemetryStream async* {
    try {
      await for (final event in _telemetryChannel.receiveBroadcastStream()) {
        yield event;
      }
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> startVpn() => startVpnService();

  static Future<Map<String, dynamic>> stopVpn() => stopVpnService();

  static Future<Map<String, dynamic>> startVpnService() async {
    try {
      final res = await _channel.invokeMethod('startVpnService');
      if (res is Map) {
        return Map<String, dynamic>.from(res);
      }
      if (res is bool) {
        return {
          'started': res,
          'tunnelEstablished': res,
          'error': res ? '' : 'Android no confirmó el túnel VPN.',
        };
      }
      return {
        'started': false,
        'tunnelEstablished': false,
        'error': 'Respuesta inválida al iniciar la VPN.',
      };
    } on MissingPluginException {
      return {
        'started': false,
        'tunnelEstablished': false,
        'error': nativeUnavailable,
      };
    } catch (e) {
      return {
        'started': false,
        'tunnelEstablished': false,
        'error': 'No se pudo iniciar el filtro DNS: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> stopVpnService() async {
    try {
      final res = await _channel.invokeMethod('stopVpnService');
      final stopped = res == true;
      return {
        'stopped': stopped,
        'tunnelEstablished': !stopped && await isVpnActive(),
      };
    } catch (e) {
      return {
        'stopped': false,
        'error': 'No se pudo detener el filtro DNS: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> getVpnRules() async {
    try {
      final res = await _channel.invokeMethod('getVpnRules');
      if (res is Map) {
        final map = Map<String, dynamic>.from(res);
        map['available'] = map['available'] != false;
        return map;
      }
      return unavailable('No se pudieron leer las reglas DNS nativas.');
    } on MissingPluginException {
      return unavailable(nativeUnavailable);
    } catch (e) {
      return unavailable('No se pudieron leer las reglas DNS: $e');
    }
  }

  static Future<bool> addCustomBlockedDomain(String domain) async {
    try {
      final bool? res = await _channel
          .invokeMethod('addCustomBlockedDomain', {'domain': domain});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> removeCustomBlockedDomain(String domain) async {
    try {
      final bool? res = await _channel
          .invokeMethod('removeCustomBlockedDomain', {'domain': domain});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> addCustomAllowedDomain(String domain) async {
    try {
      final bool? res = await _channel
          .invokeMethod('addCustomAllowedDomain', {'domain': domain});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> removeCustomAllowedDomain(String domain) async {
    try {
      final bool? res = await _channel
          .invokeMethod('removeCustomAllowedDomain', {'domain': domain});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> setUpstreamDns(String dnsIp) async {
    try {
      final bool? res =
          await _channel.invokeMethod('setUpstreamDns', {'dnsIp': dnsIp});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> clearDnsLogs() async {
    try {
      final bool? res = await _channel.invokeMethod('clearDnsLogs');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<List<AppAuditItem>> fetchInstalledApps() async {
    final raw = await getInstalledApps();
    return raw.map((e) => AppAuditItem.fromMap(e)).toList();
  }

  static Future<Map<String, dynamic>> fetchInstalledAppsResult() async {
    try {
      final List<dynamic>? res =
          await _channel.invokeMethod('getInstalledApps');
      if (res != null) {
        return {
          'available': true,
          'apps': res
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(),
        };
      }
      return unavailable('El inventario de apps nativo no devolvió datos.');
    } on MissingPluginException {
      return unavailable(nativeUnavailable);
    } catch (e) {
      return unavailable('No se pudo auditar las apps instaladas: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getInstalledApps() async {
    final result = await fetchInstalledAppsResult();
    if (result['available'] == true) {
      return (result['apps'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  static Future<bool> openAppSettings(String packageName) async {
    try {
      final bool? res = await _channel.invokeMethod(
        'openAppSettings',
        {'packageName': packageName},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openSystemSettings(String target) async {
    try {
      final bool? res = await _channel.invokeMethod(
        'openSystemSettings',
        {'target': target},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> getNetworkPostureStatus() async {
    try {
      final res = await _channel.invokeMethod('getNetworkPostureStatus');
      if (res is Map) {
        final map = Map<String, dynamic>.from(res);
        map['available'] = map['available'] != false;
        return map;
      }
      return unavailable('La postura de red nativa no está disponible.');
    } on MissingPluginException {
      return unavailable(
        'Inspector de red no disponible: el canal nativo de Android no respondió.',
      );
    } catch (e) {
      return unavailable('No se pudo inspeccionar la red: $e');
    }
  }

  static Future<Map<String, dynamic>?> inspectNetworkTrust() =>
      getNetworkPostureStatus();

  static Future<Map<String, dynamic>> inspectTlsCertificate(
      String domain) async {
    try {
      final res = await _channel.invokeMethod(
        'inspectTlsCertificate',
        {'domain': domain},
      );
      if (res is Map) return Map<String, dynamic>.from(res);
      return {
        'success': false,
        'error': 'La inspección TLS nativa devolvió un formato inválido.',
      };
    } on MissingPluginException {
      return {
        'success': false,
        'error':
            'Auditor TLS no disponible: el canal nativo de Android no respondió.',
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'No se pudo inspeccionar el certificado TLS: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> getWifiPermissionStatus() async {
    try {
      final res = await _channel.invokeMethod('getWifiPermissionStatus');
      if (res is Map) return Map<String, dynamic>.from(res);
      return unavailable('No se pudo leer el estado de permisos Wi-Fi.');
    } catch (e) {
      return unavailable('Permisos Wi-Fi no disponibles: $e');
    }
  }

  static Future<Map<String, dynamic>> requestWifiPermissions() async {
    try {
      final res = await _channel.invokeMethod('requestWifiPermissions');
      if (res is Map) return Map<String, dynamic>.from(res);
      return unavailable('Android no devolvió el resultado de permisos Wi-Fi.');
    } catch (e) {
      return unavailable('No se pudieron solicitar permisos Wi-Fi: $e');
    }
  }

  static Future<Map<String, dynamic>?> pickAndInspectFile() async {
    try {
      final res = await _channel.invokeMethod('pickAndInspectFile');
      if (res is Map) return Map<String, dynamic>.from(res);
    } catch (_) {}
    return null;
  }

  static Future<String> getForensicHistoryJson() async {
    try {
      final String? res = await _channel.invokeMethod('getForensicHistory');
      return res ?? '[]';
    } catch (_) {
      return '[]';
    }
  }

  static Future<bool> saveForensicHistoryJson(String jsonStr) async {
    try {
      final bool? res = await _channel
          .invokeMethod('saveForensicHistory', {'json': jsonStr});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }
}
