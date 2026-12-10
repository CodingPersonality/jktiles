import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:jktiles/app.dart';
import 'package:jktiles/core/theme/responsive.dart';

import 'test_fixtures.dart';

void main() {
  testWidgets('Empty production catalog shows clean empty state with no dummy data', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('JK Trading Co.'), findsOneWidget);
    expect(find.text('No Tiles in Catalog Yet'), findsOneWidget);
    expect(find.text('Calacatta Aurelia Gold'), findsNothing);

    await tester.tap(find.text('Salesmen'));
    await tester.pumpAndSettle();
    expect(find.text('No salesmen added yet'), findsOneWidget);
    expect(find.text('Arjun Rao'), findsNothing);
  });

  testWidgets('Catalog loads test fixtures and navigates across Tile Detail, Inquiry, and Account', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: TestFixtures.providerOverrides(),
        child: const JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Catalog tab renders tiles without a separate Calculator tab
    expect(find.text('JK Trading Co.'), findsOneWidget);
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

    // Navigate to Account tab: clean production UI without diagnostics/preview banners
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Account & Role'), findsOneWidget);
    expect(find.text('Dark Atelier Appearance'), findsOneWidget);
    expect(find.text('Foundation Diagnostics'), findsNothing);
    expect(find.text('Cloud Sync: Preview Mode'), findsNothing);
    expect(find.text('Firebase Cloud Connected'), findsNothing);
    expect(find.text('Salesman Preview'), findsNothing);
  });

  testWidgets('App removes Customer MRP and Dealer Rate labels across Catalog and Account', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: TestFixtures.providerOverrides(),
        child: const JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Customer MRP'), findsNothing);
    expect(find.text('Dealer Rates'), findsNothing);
    expect(find.textContaining('MRP ₹'), findsNothing);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();

    expect(find.text('Dealer Preview'), findsNothing);
  });

  test('Responsive sizeClassForWidth classifies breakpoints accurately', () {
    expect(Responsive.sizeClassForWidth(360), ScreenSizeClass.compact);
    expect(Responsive.sizeClassForWidth(600), ScreenSizeClass.medium);
    expect(Responsive.sizeClassForWidth(900), ScreenSizeClass.expanded);
  });
}
