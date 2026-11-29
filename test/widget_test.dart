import 'package:flutter_test/flutter_test.dart';
import 'package:aura_mobile_defens_v_1_0_0_ysgx/main.dart';

void main() {
  testWidgets('Renderiza pantalla inicial', (tester) async {
    await tester.pumpWidget(const DevCorpApp());
    expect(find.text('AURA MOBILE DEFENS (V-1.0.0'), findsOneWidget);
  });
}
