import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:digital_gardrop_mobile/main.dart';

void main() {
  for (final boyut in [
    const Size(320, 568),
    const Size(800, 360),
    const Size(768, 1024),
  ]) {
    testWidgets('Giriş ve gardırop taşma testi $boyut', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = boyut;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const DigitalGardropApp());
      final buton = find.byKey(const Key('ornekVeriModuButonu'));
      await tester.ensureVisible(buton);
      await tester.tap(buton);
      await tester.pumpAndSettle();
      expect(find.text('Gardırobuna Hoş Geldin!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
