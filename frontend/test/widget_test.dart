import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';

void main() {
  testWidgets('WhatnotBrazzaApp renders smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const WhatnotBrazzaApp());
    expect(find.byType(WhatnotBrazzaApp), findsOneWidget);
  });
}
