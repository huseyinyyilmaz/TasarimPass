import 'package:flutter_test/flutter_test.dart';
import 'package:kisisel_kasa/main.dart';

void main() {
  testWidgets('Uygulama acilir', (tester) async {
    await tester.pumpWidget(const TasarimPassApp());
    expect(find.text('Tasar\u0131mPass'), findsOneWidget);
  });
}
