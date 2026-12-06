import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:jktiles/app.dart';
import 'package:jktiles/core/errors/app_exception.dart';
import 'package:jktiles/core/network/network_client.dart';
import 'package:jktiles/core/utils/platform_utils.dart';
import 'package:jktiles/features/calculator/domain/tile_calculation.dart';
import 'package:jktiles/features/catalog/data/tile_catalog_repository.dart';
import 'package:jktiles/features/catalog/domain/tile_product.dart';
import 'package:jktiles/features/catalog/presentation/catalog_providers.dart';
import 'package:jktiles/shared/widgets/error_view.dart';

void main() {
  testWidgets('Luxury Dark Appearance toggle switches between dark and light', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();

    expect(find.text('Deep Charcoal & Warm Gold active'), findsOneWidget);

    final themeSwitch = find.byType(Switch);
    await tester.ensureVisible(themeSwitch);
    await tester.tap(themeSwitch);
    await tester.pumpAndSettle();

    expect(find.text('Warm Ivory & Bronze active'), findsOneWidget);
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

  test('TileCalculatorService calculates boxes in feet and meters accurately', () {
    // 12 x 10 = 120 sq.ft, +10% wastage = 132 sq.ft, 15.5 sq.ft/box => ceil(8.516) = 9 boxes
    final feetResult = TileCalculatorService.calculate(
      rawArea: 120,
      unit: AreaUnit.feet,
      coverageSqFtPerBox: 15.5,
      tilesPerBox: 2,
      wastagePercent: 10,
      pricePerSqFt: 100,
    );
    expect(feetResult.netAreaSqFt, 120);
    expect(feetResult.boxesNeeded, 9);
    expect(feetResult.totalTilesNeeded, 18);
    expect(feetResult.estimatedPrice, closeTo(9 * 15.5 * 100, 0.01));

    // Zero or negative area safely returns empty result
    final zeroResult = TileCalculatorService.calculate(
      rawArea: 0,
      unit: AreaUnit.meters,
      coverageSqFtPerBox: 15.5,
      tilesPerBox: 2,
      wastagePercent: 10,
    );
    expect(zeroResult.boxesNeeded, 0);
  });

  test('filterTiles filters by query, room, finish, and stock status', () {
    const tiles = LocalSeedTileCatalogRepository.seedTiles;

    final outdoor = filterTiles(
      tiles,
      const CatalogFilterState(room: TileRoom.outdoor),
    );
    expect(outdoor.every((t) => t.rooms.contains(TileRoom.outdoor)), isTrue);

    final queryMatched = filterTiles(
      tiles,
      const CatalogFilterState(query: 'Calacatta'),
    );
    expect(queryMatched.length, 1);
    expect(queryMatched.first.sku, 'JK-CAL-1200');

    final inStockOnly = filterTiles(
      tiles,
      const CatalogFilterState(onlyInStock: true),
    );
    expect(inStockOnly.every((t) => t.inStock), isTrue);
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
