import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/screens/network_guard_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('NetworkGuardScreen renders all firewall and rule controls', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: NetworkGuardScreen(),
      ),
    );
    await tester.pump();

    expect(find.text('DNS GUARD & FIREWALL LOCAL'), findsOneWidget);
    expect(find.text('ESTADO DEL CORTAFUEGOS'), findsOneWidget);
    expect(find.text('TELEMETRÍA DE RED EN VIVO'), findsOneWidget);
    expect(find.text('SERVIDOR DNS SEGURO (UPSTREAM)'), findsOneWidget);
    expect(find.text('FEED DNS EN TIEMPO REAL'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);
  });
}
