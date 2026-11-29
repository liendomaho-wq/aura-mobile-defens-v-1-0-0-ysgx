import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defense/main.dart';
import 'package:aura_mobile_defense/widgets/neural_telemetry_wave.dart';

void main() {
  testWidgets('Aura Mo App smoke and UI integrity test', (WidgetTester tester) async {
    await tester.pumpWidget(const AuraMobileDefenseApp());
    await tester.pump();

    expect(find.text('AURA MO'), findsOneWidget);
    expect(find.text('Pulso de Ciberdefensa'), findsOneWidget);
    expect(find.byType(NeuralTelemetryWave), findsOneWidget);

    // Verify bottom navigation items
    expect(find.byIcon(Icons.show_chart), findsOneWidget);
    expect(find.byIcon(Icons.alt_route), findsOneWidget);
    expect(find.byIcon(Icons.apps), findsOneWidget);
    expect(find.byIcon(Icons.wifi_tethering), findsOneWidget);
    expect(find.byIcon(Icons.find_in_page), findsOneWidget);
  });

  testWidgets('Strict UI rules check: No shield or radar icons used', (WidgetTester tester) async {
    await tester.pumpWidget(const AuraMobileDefenseApp());
    await tester.pump();

    expect(find.byIcon(Icons.shield), findsNothing);
    expect(find.byIcon(Icons.verified_user), findsNothing);
    expect(find.byIcon(Icons.security), findsNothing);
  });
}
