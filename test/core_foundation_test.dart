import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:jktiles/app.dart';
import 'package:jktiles/core/errors/app_exception.dart';
import 'package:jktiles/core/network/network_client.dart';
import 'package:jktiles/core/utils/platform_utils.dart';
import 'package:jktiles/shared/widgets/error_view.dart';

void main() {
  testWidgets('Dark mode toggle updates ThemeMode via Riverpod', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('View App Diagnostics'));
    await tester.pumpAndSettle();

    expect(find.text('Following system setting'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('Following system setting'), findsNothing);
  });

  testWidgets('ErrorView displays message and invokes retry callback', (
    WidgetTester tester,
  ) async {
    var retried = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ErrorView(
            title: 'Connection Issue',
            message: 'Please try again.',
            onRetry: () => retried = true,
            retryLabel: 'Retry',
          ),
        ),
      ),
    );

    expect(find.text('Connection Issue'), findsOneWidget);
    expect(find.text('Please try again.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
  });

  test('UnconfiguredNetworkClient fails explicitly with NetworkException', () async {
    const client = UnconfiguredNetworkClient();

    await expectLater(
      client.get<String>('/health', parser: (json) => json.toString()),
      throwsA(isA<NetworkException>()),
    );
  });

  test('PlatformUtils returns human-readable platform names', () {
    expect(PlatformUtils.platformDisplayName(TargetPlatform.android), 'Android');
    expect(PlatformUtils.platformDisplayName(TargetPlatform.iOS), 'iOS');
  });
}
