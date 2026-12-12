import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/main.dart';

void main() {
  testWidgets('PADMA PAWUKON home screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const PadmaPawukonApp());
    expect(find.text('PADMA PAWUKON'), findsOneWidget);
    expect(find.text('Pawukon • Weton • Primbon'), findsOneWidget);
  });
}
