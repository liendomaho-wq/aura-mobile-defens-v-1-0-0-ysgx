import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/logic/dns_blocklist.dart';

void main() {
  test('la lista por defecto no incluye dominios dummy example.com/test.net', () {
    expect(DnsBlocklist.containsDummyEntries(), isFalse);
    expect(DnsBlocklist.builtIn, isNot(contains('tracking.example.com')));
    expect(DnsBlocklist.builtIn, isNot(contains('phishing.test.net')));
  });

  test('bloqueo por dominio exacto y subdominio', () {
    final blocked = DnsBlocklist.decide(domain: 'ads.doubleclick.net');
    expect(blocked.blocked, isTrue);
    expect(blocked.category, 'Rastreador / Ads');

    final apex = DnsBlocklist.decide(domain: 'doubleclick.net');
    expect(apex.blocked, isTrue);
  });

  test('lista blanca tiene prioridad sobre bloqueo', () {
    final decision = DnsBlocklist.decide(
      domain: 'pixel.facebook.com',
      customAllowed: ['facebook.com'],
    );
    expect(decision.blocked, isFalse);
    expect(decision.category, 'Lista Blanca');
  });

  test('regla personalizada bloquea aunque no esté en la lista integrada', () {
    final decision = DnsBlocklist.decide(
      domain: 'tracker.midominio.com',
      customBlocked: ['midominio.com'],
    );
    expect(decision.blocked, isTrue);
    expect(decision.category, 'Regla Personalizada');
  });

  test('fallo de upstream se traduce a SERVFAIL y no a silencio', () {
    expect(DnsFailurePolicy.rcodeForUpstreamFailure(), 2);
    expect(DnsFailurePolicy.rcodeNxdomain, 3);
  });
}
