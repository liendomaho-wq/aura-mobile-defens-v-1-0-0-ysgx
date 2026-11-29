import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/screens/network_guard_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('NetworkGuardScreen renders correctly without error', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: NetworkGuardScreen(),
      ),
    );

    expect(find.text('DNS GUARD & FIREWALL LOCAL'), findsOneWidget);
    expect(find.text('ESTADO DEL CORTAFUEGOS'), findsOneWidget);
    expect(find.text('TELEMETRÍA DE RED EN VIVO'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);
  });
}