/// Honest Wi-Fi security labels. Never invents WPA2/WPA3 protection.
class WifiSecurityParser {
  static const int securityTypeOpen = 0;
  static const int securityTypeWep = 1;
  static const int securityTypePsk = 2;
  static const int securityTypeEap = 3;
  static const int securityTypeSae = 4;
  static const int securityTypeOwe = 5;
  static const int securityTypeEapWpa3Enterprise = 8;
  static const int securityTypeEapWpa3Enterprise192Bit = 9;
  static const int securityTypeDpp = 12;
  static const int securityTypeUnknown = -1;

  static String fromAndroidSecurityType(int? type) {
    switch (type) {
      case securityTypeOpen:
        return 'Abierta';
      case securityTypeWep:
        return 'WEP';
      case securityTypePsk:
        return 'WPA2';
      case securityTypeSae:
      case securityTypeDpp:
        return 'WPA3';
      case securityTypeEap:
      case securityTypeEapWpa3Enterprise:
      case securityTypeEapWpa3Enterprise192Bit:
        return 'WPA2/WPA3-Enterprise';
      case securityTypeOwe:
        return 'OWE';
      default:
        return 'Desconocido';
    }
  }

  static String fromCapabilities(String? capabilities) {
    final caps = capabilities?.toUpperCase() ?? '';
    if (caps.trim().isEmpty) return 'Desconocido';
    final hasSae = caps.contains('SAE') || caps.contains('WPA3');
    final hasPsk = caps.contains('WPA2') ||
        caps.contains('RSN') ||
        caps.contains('WPA-PSK') ||
        caps.contains('WPA_PSK') ||
        (caps.contains('WPA') && !hasSae);
    final hasWep = caps.contains('WEP');
    final hasEap = caps.contains('EAP');
    if (hasSae && hasPsk) return 'WPA2/WPA3';
    if (hasSae) return 'WPA3';
    if (hasEap && hasPsk) return 'WPA2-Enterprise';
    if (hasPsk) return 'WPA2';
    if (hasWep) return 'WEP';
    if (caps.contains('OWE')) return 'OWE';
    if (caps.contains('ESS') && !hasSae && !hasPsk && !hasWep && !hasEap) {
      return 'Abierta';
    }
    return 'Desconocido';
  }

  static String resolve({int? securityType, String? capabilities}) {
    final fromType = fromAndroidSecurityType(securityType);
    if (fromType != 'Desconocido') return fromType;
    return fromCapabilities(capabilities);
  }

  static bool isFabricatedProtectedLabel(String label) {
    return label == 'WPA2/WPA3 Protegida';
  }
}
