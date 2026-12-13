import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnloop/data/mistake_store.dart';
import 'package:learnloop/views/dashboard_screen.dart';

void main() {
  testWidgets('Dashboard navigates to the empty mistake library', (
    tester,
  ) async {
    final store = MistakeStore(File('unused-in-this-test.json'));
    await tester.pumpWidget(MaterialApp(home: DashboardScreen(store: store)));
    expect(find.text('0 due for review'), findsOneWidget);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('Mistake Library'), findsOneWidget);
    expect(
      find.text('Log your first mistake to build your library.'),
      findsOneWidget,
    );
  });
}
