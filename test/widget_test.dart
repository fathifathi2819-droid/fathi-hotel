import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fathi_hotel/main.dart';

void main() {
  testWidgets('FATHI HOTEL app starts', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
