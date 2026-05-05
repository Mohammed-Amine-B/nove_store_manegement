import 'package:flutter_test/flutter_test.dart';

import 'package:nove_store_manegement/main.dart';

void main() {
  testWidgets('App starts with Today Sales preview shell', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const NoveStoreManagementApp());

    expect(find.text('Today Sales'), findsWidgets);
    expect(find.text('Sell Product'), findsOneWidget);
  });
}
