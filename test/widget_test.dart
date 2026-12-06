import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:jktiles/app.dart';
import 'package:jktiles/core/theme/responsive.dart';

void main() {
  testWidgets('App shell renders HomeScreen and navigates to diagnostics', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('JKtiles'), findsAtLeastNWidgets(1));
    expect(find.text('View App Diagnostics'), findsOneWidget);

    await tester.tap(find.text('View App Diagnostics'));
    await tester.pumpAndSettle();

    expect(find.text('Foundation Diagnostics'), findsOneWidget);
    expect(find.text('Dark Appearance'), findsOneWidget);
  });

  test('Responsive sizeClassForWidth classifies breakpoints accurately', () {
    expect(Responsive.sizeClassForWidth(360), ScreenSizeClass.compact);
    expect(Responsive.sizeClassForWidth(600), ScreenSizeClass.medium);
    expect(Responsive.sizeClassForWidth(900), ScreenSizeClass.expanded);
  });
}
