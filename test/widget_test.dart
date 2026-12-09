import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:jktiles/app.dart';
import 'package:jktiles/core/theme/responsive.dart';

void main() {
  testWidgets('Catalog loads and navigates across Tile Detail Calculator, Inquiry, and Account', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Catalog tab renders seeded tiles without a separate Calculator tab
    expect(find.text('JK Tiles Co.'), findsOneWidget);
    expect(find.text('Calacatta Aurelia Gold'), findsOneWidget);
    expect(find.text('Calculator'), findsNothing);

    // Tap product to view details and integrated Box Calculator on same page
    await tester.tap(find.text('Calacatta Aurelia Gold'));
    await tester.pumpAndSettle();
    expect(find.text('Box Calculator'), findsOneWidget);
    expect(find.text('TOTAL BOXES'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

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

  testWidgets('App removes Customer MRP and Dealer Rate labels across Catalog and Account', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Customer MRP'), findsNothing);
    expect(find.text('Dealer Rates'), findsNothing);
    expect(find.textContaining('MRP ₹'), findsNothing);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();

    expect(find.text('Dealer Preview'), findsNothing);
    expect(find.text('Salesman Preview'), findsOneWidget);
  });

  test('Responsive sizeClassForWidth classifies breakpoints accurately', () {
    expect(Responsive.sizeClassForWidth(360), ScreenSizeClass.compact);
    expect(Responsive.sizeClassForWidth(600), ScreenSizeClass.medium);
    expect(Responsive.sizeClassForWidth(900), ScreenSizeClass.expanded);
  });
}
