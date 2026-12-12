import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/main.dart';

void main() {
  testWidgets('PADMA PAWUKON branded home screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const PadmaPawukonApp());
    expect(find.text('PADMA PAWUKON'), findsOneWidget);
    expect(find.text('Pawukon'), findsOneWidget);
    expect(find.text('CREATED BY'), findsOneWidget);
    expect(find.text('PADMA PROJECT'), findsOneWidget);
  });
}
