import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Buradaki 'kisisel_kasa' kısmı senin pubspec.yaml içindeki proje adın olmalı.
// Eğer import hata verirse o satırın altını çizer, oradan Ampul ikonuna tıklayıp düzeltebilirsin.
import 'package:kisisel_kasa/main.dart';

void main() {
  testWidgets('Counter increments smoke test', (WidgetTester tester) async {
    // TasarimPassApp olarak güncellendi
    await tester.pumpWidget(const TasarimPassApp());

    expect(find.text('0'), findsNothing);
    expect(find.text('1'), findsNothing);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    expect(find.text('0'), findsNothing);
    expect(find.text('1'), findsNothing);
  });
}
