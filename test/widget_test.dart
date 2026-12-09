import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:jktiles/app.dart';
import 'package:jktiles/core/theme/responsive.dart';

void main() {
  testWidgets('Catalog loads and navigates across Calculator, Inquiry, and Account tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Catalog tab renders seeded tiles
    expect(find.text('JK Tiles Co.'), findsOneWidget);
    expect(find.text('Calacatta Aurelia Gold'), findsOneWidget);

    // Navigate to Calculator tab
    await tester.tap(find.text('Calculator'));
    await tester.pumpAndSettle();
    expect(find.text('Tile & Box Calculator'), findsOneWidget);
    expect(find.text('TOTAL BOXES'), findsOneWidget);

    // Navigate to Inquiry tab
    await tester.tap(find.text('Inquiry'));
    await tester.pumpAndSettle();
    expect(find.text('Quote & Inquiry'), findsOneWidget);
    expect(find.text('Your inquiry list is empty'), findsOneWidget);

    // Navigate to Account tab
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Account & Role'), findsOneWidget);
    expect(find.text('Cloud Sync: Preview Mode'), findsOneWidget);
  });

  testWidgets('Dealer Preview updates catalog pricing from MRP to Dealer Rates', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Catalog defaults to Customer MRP pricing (no struck-through MRP)
    expect(find.textContaining('MRP ₹'), findsNothing);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();

    final dealerBtn = find.text('Dealer Preview');
    await tester.ensureVisible(dealerBtn);
    await tester.tap(dealerBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Catalog'));
    await tester.pumpAndSettle();

    expect(find.textContaining('MRP ₹'), findsAtLeastNWidgets(1));
  });

  test('Responsive sizeClassForWidth classifies breakpoints accurately', () {
    expect(Responsive.sizeClassForWidth(360), ScreenSizeClass.compact);
    expect(Responsive.sizeClassForWidth(600), ScreenSizeClass.medium);
    expect(Responsive.sizeClassForWidth(900), ScreenSizeClass.expanded);
  });
}
