/// Default DNS blocklist and matching rules used by Aura Mo.
/// Dummy RFC 2606 names are excluded on purpose.
class DnsBlocklist {
  static const List<String> builtIn = [
    'ads.malware-domain.org',
    'telemetry.badapp.io',
    'doubleclick.net',
    'adservice.google.com',
    'pagead2.googlesyndication.com',
    'googlesyndication.com',
    'google-analytics.com',
    'app-measurement.com',
    'mixpanel.com',
    'api.mixpanel.com',
    'amplitude.com',
    'api.amplitude.com',
    'appsflyer.com',
    'launches.appsflyer.com',
    'adjust.com',
    'app.adjust.com',
    'branch.io',
    'api.branch.io',
    'onesignal.com',
    'bugsnag.com',
    'sentry.io',
    'pixel.facebook.com',
    'an.facebook.com',
    'ads.tiktok.com',
    'analytics.tiktok.com',
    'log.tiktokv.com',
    'ads.twitter.com',
    'analytics.twitter.com',
    'ads.yahoo.com',
    'metrics.icloud.com',
    'telemetry.xiaomi.com',
    'tracking.miui.com',
    'data.mistat.xiaomi.com',
    'sdkconfig.ad.xiaomi.com',
    'ad.doubleclick.net',
    'stats.g.doubleclick.net',
    'pubads.g.doubleclick.net',
    'securepubads.g.doubleclick.net',
    'ads.pubmatic.com',
    'openx.net',
    'rubiconproject.com',
    'criteo.com',
    'taboola.com',
    'outbrain.com',
    'scorecardresearch.com',
    'quantserve.com',
    'moatads.com',
    'chartboost.com',
    'unityads.unity3d.com',
    'vungle.com',
    'applovin.com',
    'inmobi.com',
    'mopub.com',
    'flurry.com',
    'crashlytics.com',
    'coinhive.com',
    'coin-hive.com',
    'cryptoloot.pro',
    'authedmine.com',
  ];

  static bool matches(String domain, String rule) {
    final host = domain.trim().toLowerCase().replaceAll(RegExp(r'\.$'), '');
    final needle = rule.trim().toLowerCase().replaceAll(RegExp(r'\.$'), '');
    if (host.isEmpty || needle.isEmpty) return false;
    return host == needle || host.endsWith('.$needle');
  }

  static DnsDecision decide({
    required String? domain,
    List<String> customAllowed = const [],
    List<String> customBlocked = const [],
    List<String> builtInList = builtIn,
  }) {
    if (domain == null || domain.trim().isEmpty) {
      return const DnsDecision(blocked: false, category: 'Permitido');
    }
    final host = domain.trim().toLowerCase();
    if (customAllowed.any((rule) => matches(host, rule))) {
      return const DnsDecision(blocked: false, category: 'Lista Blanca');
    }
    if (customBlocked.any((rule) => matches(host, rule))) {
      return const DnsDecision(blocked: true, category: 'Regla Personalizada');
    }
    if (builtInList.any((rule) => matches(host, rule))) {
      return const DnsDecision(blocked: true, category: 'Rastreador / Ads');
    }
    if (host.contains('phishing') ||
        host.contains('malware') ||
        host.contains('spyware') ||
        host.contains('cryptoloot')) {
      return const DnsDecision(blocked: true, category: 'Amenaza Heurística');
    }
    if (host.endsWith('.gq') ||
        host.endsWith('.tk') ||
        host.endsWith('.cf') ||
        host.endsWith('.ml')) {
      return const DnsDecision(blocked: true, category: 'TLD Alto Riesgo');
    }
    return const DnsDecision(blocked: false, category: 'Permitido');
  }

  static bool containsDummyEntries([List<String> list = builtIn]) {
    return list.any((d) =>
        d.endsWith('.example.com') ||
        d.endsWith('.test.net') ||
        d == 'example.com' ||
        d == 'test.net' ||
        d.contains('example.com') ||
        d.contains('test.net'));
  }
}

class DnsDecision {
  final bool blocked;
  final String category;

  const DnsDecision({required this.blocked, required this.category});
}

class DnsFailurePolicy {
  static const int rcodeServfail = 2;
  static const int rcodeNxdomain = 3;

  /// When upstream forwarding fails the resolver must answer SERVFAIL
  /// instead of dropping the query and leaving the client hanging.
  static int rcodeForUpstreamFailure() => rcodeServfail;
}
