import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/screens/network_guard_screen.dart';

void main() {
  testWidgets('NetworkGuardScreen carga correctamente', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: NetworkGuardScreen(),
      ),
    );

    expect(find.text('DNS GUARD & CORTAFUEGOS LOCAL'), findsOneWidget);
    expect(find.text('Modo Local VPN • 100% Sin Root'), findsOneWidget);
    expect(find.text('DNS Evaluados'), findsOneWidget);
    expect(find.text('Bloqueos Malware'), findsOneWidget);
  });
}