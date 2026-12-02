// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ssc_door_openclose/app_theme.dart';

void main() {
  testWidgets('Glass theme builds', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: const Scaffold(body: Center(child: Text('SSC Door OpenClose')))));

    expect(find.text('SSC Door OpenClose'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
