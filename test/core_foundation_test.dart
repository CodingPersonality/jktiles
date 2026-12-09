import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:jktiles/app.dart';
import 'package:jktiles/core/errors/app_exception.dart';
import 'package:jktiles/core/network/network_client.dart';
import 'package:jktiles/core/theme/app_colors.dart';
import 'package:jktiles/core/theme/app_theme.dart';
import 'package:jktiles/core/utils/platform_utils.dart';
import 'package:jktiles/core/utils/terra_format.dart';
import 'package:jktiles/features/auth/data/auth_repository.dart';
import 'package:jktiles/features/auth/domain/app_user.dart';
import 'package:jktiles/routes/app_router.dart';
import 'package:jktiles/features/auth/presentation/auth_providers.dart';
import 'package:jktiles/features/calculator/domain/tile_calculation.dart';
import 'package:jktiles/features/calculator/presentation/calculator_providers.dart';
import 'package:jktiles/features/catalog/data/tile_catalog_repository.dart';
import 'package:jktiles/features/catalog/domain/tile_product.dart';
import 'package:jktiles/features/catalog/presentation/catalog_providers.dart';
import 'package:jktiles/features/inquiry/domain/inquiry_item.dart';
import 'package:jktiles/features/inquiry/domain/quote_formatter.dart';
import 'package:jktiles/features/inquiry/domain/quote_pdf_generator.dart';
import 'package:jktiles/features/salesmen/domain/salesman_models.dart';
import 'package:jktiles/shared/widgets/error_view.dart';

void main() {
  testWidgets('Dark Atelier Appearance toggle switches cleanly between light and dark', (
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

    expect(find.text('Warm Stone & Umber active'), findsOneWidget);

    final themeSwitch = find.byType(Switch);
    await tester.ensureVisible(themeSwitch);
    await tester.tap(themeSwitch);
    await tester.pumpAndSettle();

    expect(find.text('Deep Espresso & Almond active'), findsOneWidget);

    await tester.tap(themeSwitch);
    await tester.pumpAndSettle();

    expect(find.text('Warm Stone & Umber active'), findsOneWidget);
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

  test('TileCalculatorService calculates boxes directly from sq.ft area accurately', () {
    // 120 sq.ft / 15.5 sq.ft/box => ceil(7.742) = 8 boxes
    final result = TileCalculatorService.calculateForSqFtArea(
      netAreaSqFt: 120,
      coverageSqFtPerBox: 15.5,
      tilesPerBox: 2,
      pricePerSqFt: 100,
    );
    expect(result.netAreaSqFt, 120);
    expect(result.boxesNeeded, 8);
    expect(result.totalTilesNeeded, 16);
    expect(result.estimatedPrice, closeTo(8 * 15.5 * 100, 0.01));

    // Zero or negative area safely returns empty result
    final zeroResult = TileCalculatorService.calculateForSqFtArea(
      netAreaSqFt: 0,
      coverageSqFtPerBox: 15.5,
      tilesPerBox: 2,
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

    final favOnly = filterTiles(
      tiles,
      const CatalogFilterState(onlyFavorites: true),
      favoriteIds: {'jk-001', 'jk-003'},
    );
    expect(favOnly.map((t) => t.id), ['jk-001', 'jk-003']);
  });

  test('QuoteFormatter generates text summary and valid CSV output', () {
    final tile = LocalSeedTileCatalogRepository.seedTiles.first;
    final items = [InquiryItem(tile: tile, boxes: 4)];

    final text = QuoteFormatter.formatTextSummary(
      items: items,
      isDealer: true,
      total: 4 * tile.coverageSqFtPerBox * tile.dealerPricePerSqFt,
      contactName: 'Apex Studio',
    );
    expect(text, contains('JK Tiles Co. Quote Summary (Dealer)'));
    expect(text, contains(tile.sku));
    expect(text, contains('4 boxes'));

    final csv = QuoteFormatter.formatCsv(items: items, isDealer: false);
    expect(csv, contains('SKU,Tile Name,Size,Finish,Boxes'));
    expect(csv, contains(tile.sku));
  });

  testWidgets('Catalog Favorites toggle and Favorites filter chip work', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Favorite the first visible tile
    await tester.tap(find.byTooltip('Save favorite').first);
    await tester.pumpAndSettle();

    // Tap Favorites filter chip
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();

    expect(find.text('Calacatta Aurelia Gold'), findsOneWidget);
    expect(find.text('Nero Marquina Royale'), findsNothing);
  });

  testWidgets('Calculator Total Area updates room area and box count live without LxW or wastage', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Calculator'));
    await tester.pumpAndSettle();

    expect(find.text('Cutting & Breakage Wastage: 10%'), findsNothing);
    expect(find.text('L × W'), findsNothing);
    expect(find.text('m / sq.m'), findsNothing);

    // Update Total Area (120 -> 320) on Random Room
    final areaField = find.widgetWithText(TextField, '120');
    await tester.enterText(areaField, '320');
    await tester.pumpAndSettle();

    // 320 / 15.5 sq.ft/box => ceil(20.645) = 21 boxes
    expect(find.text('21'), findsOneWidget);
    expect(find.text('320.00 sq.ft'), findsNWidgets(2));
  });

  testWidgets('Compare tiles flow adds tiles and opens CompareScreen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    final firstCompare = find.byTooltip('Compare tile').first;
    await tester.ensureVisible(firstCompare);
    await tester.tap(firstCompare);
    await tester.pumpAndSettle();

    final secondCompare = find.byTooltip('Compare tile').first;
    await tester.ensureVisible(secondCompare);
    await tester.tap(secondCompare);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Compare selected tiles'));
    await tester.pumpAndSettle();

    expect(find.text('Compare Tiles'), findsOneWidget);
    expect(find.text('Calacatta Aurelia Gold'), findsOneWidget);
    expect(find.text('Nero Marquina Royale'), findsOneWidget);
  });

  testWidgets('Admin Catalog Editor blocks non-admin and adds tile for admin', (
    WidgetTester tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Non-admin does not see Admin Catalog Editor button
    expect(find.byTooltip('Admin Catalog Editor'), findsNothing);

    // Grant preview admin role
    container
        .read(authControllerProvider.notifier)
        .enterPreviewRole(UserRole.dealer, isAdmin: true);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Admin Catalog Editor'), findsOneWidget);
    await tester.tap(find.byTooltip('Admin Catalog Editor'));
    await tester.pumpAndSettle();

    expect(find.text('Admin Catalog Editor'), findsOneWidget);
    await tester.tap(find.text('Add Tile'));
    await tester.pumpAndSettle();

    expect(find.text('Add New Tile'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tile Name'),
      'Royal Carrara Test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'SKU Code'),
      'JK-ROY-999',
    );

    final saveBtn = find.text('Save Tile');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Royal Carrara Test'), findsOneWidget);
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

  test('TerraFormat formats Indian INR, 2-decimal sq.ft, and mm dimensions', () {
    expect(TerraFormat.inr(18295.2), '₹18,295.20');
    expect(TerraFormat.inr(1234567.89), '₹12,34,567.89');
    expect(TerraFormat.sqFt(15.5), '15.50 sq.ft');
    expect(TerraFormat.dimensionsMm(600, 600), '600 × 600 mm');
    expect(TerraFormat.formatSizeLabel('600x1200 mm'), '600 × 1200 mm');
  });

  test('Terra Atelier themes provide light/dark tokens and semantic extensions', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();

    expect(light.colorScheme.primary, const Color(0xFF604630));
    expect(light.scaffoldBackgroundColor, const Color(0xFFF7F3EE));
    expect(light.extension<TerraSemanticColors>()?.success, const Color(0xFF2E6A44));

    expect(dark.colorScheme.primary, const Color(0xFFE4C0A3));
    expect(dark.scaffoldBackgroundColor, const Color(0xFF161311));
    expect(dark.extension<TerraSemanticColors>(), isNotNull);
  });

  testWidgets('390px mobile-first viewport renders Catalog, Detail, Calculator, and Account without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Showroom Collection'), findsOneWidget);

    await tester.tap(find.text('Calacatta Aurelia Gold'));
    await tester.pumpAndSettle();
    expect(find.text('Calculate Boxes'), findsOneWidget);

    final calcBtn = find.text('Calculate Boxes');
    await tester.ensureVisible(calcBtn);
    await tester.tap(calcBtn);
    await tester.pumpAndSettle();
    expect(find.text('TOTAL BOXES'), findsOneWidget);
    expect(find.text('Combined Area'), findsOneWidget);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Dark Atelier Appearance'), findsOneWidget);
  });

  test('CalculatorController replaces Random Room on first add and combines multi-room totals', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(calculatorControllerProvider.notifier);
    // Default Random Room is 120 sq.ft
    final initial = container.read(calculatorControllerProvider);
    expect(initial.rooms.single.name, 'Random Room');
    expect(initial.rooms.single.isDefault, isTrue);
    expect(initial.totalNetAreaSqFt, 120.0);

    // Adding first specific room replaces Random Room (remains 1 room, 80 sq.ft)
    notifier.addRoom(
      name: 'Kitchen',
      roomType: 'Kitchen Tiles',
      spaceType: SpaceSurfaceType.wall,
      areaSqFt: 80,
    );

    final afterFirstAdd = container.read(calculatorControllerProvider);
    expect(afterFirstAdd.rooms.length, 1);
    expect(afterFirstAdd.rooms.single.name, 'Kitchen');
    expect(afterFirstAdd.rooms.single.isDefault, isFalse);
    expect(afterFirstAdd.totalNetAreaSqFt, closeTo(80.0, 0.01));

    // Adding a second specific room appends cleanly -> 80 + 120 = 200 sq.ft
    notifier.addRoom(
      name: 'Bedroom',
      roomType: 'Bedroom Tiles',
      spaceType: SpaceSurfaceType.floor,
      areaSqFt: 120,
    );

    final calc = container.read(calculatorControllerProvider);
    expect(calc.rooms.length, 2);
    expect(calc.totalNetAreaSqFt, closeTo(200.0, 0.01));

    // 200 sq.ft / 15.5 = ceil(12.903) = 13 boxes -> 201.5 sq.ft supplied
    final result = container.read(calculatorResultProvider);
    expect(result.boxesNeeded, 13);
    expect(result.actualCoveredSqFt, closeTo(201.5, 0.01));

    final companions = container.read(companionMaterialsProvider);
    expect(companions.adhesiveBags, 5);
    expect(companions.groutKg, 4);
    expect(companions.spacerPacks, 3);

    // Removing room returns cleanly to 80 sq.ft and never deletes the last room
    notifier.removeRoom(calc.rooms.last.id);
    notifier.removeRoom(calc.rooms.first.id);
    expect(container.read(calculatorControllerProvider).rooms.length, 1);
  });

  testWidgets('Calculator Pro replaces Random Room on first Add Room and opens Share Sample Quotation at 390px', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Calculator'));
    await tester.pumpAndSettle();

    expect(find.text('Selected Material'), findsOneWidget);
    expect(find.text('No tiles selected'), findsOneWidget);
    expect(find.text('Random Room'), findsOneWidget);
    expect(find.text('Project Spaces (1)'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
    expect(find.text('Share Spec'), findsNothing);
    expect(find.text('Cutting & Breakage Wastage: 10%'), findsNothing);

    // User adds a tile from the material picker
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calacatta Aurelia Gold'));
    await tester.pumpAndSettle();

    expect(find.text('No tiles selected'), findsNothing);
    expect(find.text('JK-CAL-1200'), findsOneWidget);
    expect(find.text('Calacatta Aurelia Gold'), findsOneWidget);

    // First Add Room replaces Random Room (no LxW, Deduct, or sq.m fields)
    final addRoomBtn = find.text('Add Room');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    expect(find.text('Room Type'), findsOneWidget);
    expect(find.text('L × W'), findsNothing);
    expect(find.text('m / sq.m'), findsNothing);
    expect(find.text('Deduct'), findsNothing);
    await tester.tap(find.text('Room Type'));
    await tester.pumpAndSettle();

    expect(find.text('Select Room Type'), findsOneWidget);
    expect(find.text('Scroll down for more'), findsOneWidget);
    await tester.tap(find.text('Kitchen Tiles'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Wall'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Add Room'));
    await tester.pumpAndSettle();

    expect(find.text('Random Room'), findsNothing);
    expect(find.text('Kitchen'), findsOneWidget);
    expect(find.text('Project Spaces (1)'), findsOneWidget);

    // Second Add Room chooses "Other" -> opens empty Custom Room Name field -> appends 2nd room
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Room Type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();

    expect(find.text('Custom Room Name'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Custom Room Name'),
      'Home Office',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add Room'));
    await tester.pumpAndSettle();

    expect(find.text('Home Office'), findsOneWidget);
    expect(find.text('Project Spaces (2)'), findsOneWidget);
    expect(find.text('TOTAL BOXES'), findsOneWidget);
    final shareSampleBtn = find.text('Share Sample Quotation');
    expect(shareSampleBtn, findsOneWidget);

    // Open Share Sample Quotation sheet -> verify disclaimer + Share as PDF, Preview, CSV options
    await tester.ensureVisible(shareSampleBtn);
    await tester.tap(shareSampleBtn);
    await tester.pumpAndSettle();

    expect(
      find.text('Disclaimer: This is a sample quotation, not a final quotation.'),
      findsOneWidget,
    );
    expect(find.text('Share as PDF'), findsOneWidget);
    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('CSV'), findsOneWidget);

    final csvBtn = find.text('CSV');
    await tester.ensureVisible(csvBtn);
    await tester.tap(csvBtn);
    await tester.pump();
    // Allow Clipboard.setData platform channel call to resolve before settling.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Share as PDF'), findsNothing);
    expect(find.text('Sample quotation CSV copied for Excel/Sheets'), findsOneWidget);
  });

  testWidgets('Inquiry Quote Pro supports client toggle, Add Tile, Discount & GST, Drafts, and Save Quote on 390px mobile', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Inquiry'));
    await tester.pumpAndSettle();

    expect(find.text('JK Tiles Co.'), findsOneWidget);
    expect(find.text('Quote Pro · v0.2.0'), findsOneWidget);
    expect(find.text('0 SKUs'), findsOneWidget);
    expect(find.text('Customer Details'), findsOneWidget);
    expect(find.text('Line Items (0)'), findsOneWidget);
    expect(find.text('Your inquiry list is empty'), findsOneWidget);
    expect(find.text('9876543210'), findsNothing);

    // Fill customer details and toggle to compact summary view via Edit -> Done
    await tester.enterText(
      find.widgetWithText(TextField, 'Your Name / Firm Name'),
      'Aarav Mehta',
    );
    await tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextField && w.keyboardType == TextInputType.phone,
      ),
      '9876543210',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Project / Site'),
      'Mercury Residency',
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Aarav Mehta'), findsOneWidget);
    expect(find.text('9876543210'), findsOneWidget);
    expect(find.text('Site: Mercury Residency'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);

    // Add a tile from catalog picker sheet directly on Inquiry page
    await tester.tap(find.widgetWithText(FilledButton, 'Add Tile').first);
    await tester.pumpAndSettle();
    expect(find.text('Add Tile to Quote'), findsOneWidget);

    await tester.tap(find.text('Calacatta Aurelia Gold').first);
    await tester.pumpAndSettle();

    expect(find.text('1 SKU'), findsOneWidget);
    expect(find.text('Line Items (1)'), findsOneWidget);
    expect(find.text('Your inquiry list is empty'), findsNothing);
    expect(find.text('Remove'), findsOneWidget);
    expect(find.text('Discount & Tax'), findsOneWidget);
    expect(find.text('TOTAL BOXES'), findsOneWidget);
    expect(find.text('GRAND TOTAL'), findsOneWidget);

    // Increment box quantity with circular stepper
    await tester.tap(find.byTooltip('Increase boxes'));
    await tester.pumpAndSettle();
    expect(find.text('2 boxes'), findsOneWidget);
    expect(find.text('2 Boxes'), findsOneWidget);

    // Select 5% Trade Discount and 18% GST Slab
    final discountChip = find.text('5%').first;
    await tester.ensureVisible(discountChip);
    await tester.tap(discountChip);
    await tester.pumpAndSettle();
    expect(find.text('Discount (5%)'), findsOneWidget);

    final gstChip = find.text('18%');
    await tester.ensureVisible(gstChip);
    await tester.tap(gstChip);
    await tester.pumpAndSettle();
    expect(find.text('GST (18%)'), findsOneWidget);

    // Open Share Quote modal (verifies PDF creation + Copy actions)
    final shareBtn = find.text('Share Quote');
    await tester.ensureVisible(shareBtn);
    await tester.tap(shareBtn);
    await tester.pumpAndSettle();
    expect(find.text('Quote Export Preview'), findsOneWidget);
    expect(find.text('Share PDF'), findsOneWidget);
    expect(find.text('Preview / Print PDF'), findsOneWidget);
    await tester.tap(find.text('Copy Text'));
    await tester.pumpAndSettle();

    // Save as Draft -> verify Saved Quotes card & filter pills
    final draftBtn = find.text('Save as Draft');
    await tester.ensureVisible(draftBtn);
    await tester.tap(draftBtn);
    await tester.pumpAndSettle();

    expect(find.text('Saved Quotes (1)'), findsOneWidget);
    expect(find.text('Draft'), findsNWidgets(2)); // filter pill + Draft status pill
    expect(find.text('Load'), findsOneWidget);

    // Save Quote -> submits into saved quotes list with Approved badge
    final saveBtn = find.text('Save Quote');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('0 SKUs'), findsOneWidget);
    expect(find.text('Saved Quotes (2)'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
  });

  test('QuotePdfGenerator builds valid PDF document with discount and GST breakdown', () async {
    final tiles = LocalSeedTileCatalogRepository.seedTiles;
    final items = [
      InquiryItem(tile: tiles[0], boxes: 4),
      InquiryItem(tile: tiles[1], boxes: 2),
    ];

    expect(
      QuotePdfGenerator.buildFileName('QT-2026-041'),
      'JKtiles_QT-2026-041.pdf',
    );

    final bytes = await QuotePdfGenerator.generate(
      quoteCode: 'QT-2026-041',
      items: items,
      isDealer: true,
      contactName: 'Aarav Mehta',
      phone: '9876543210',
      site: 'Mercury Residency',
      notes: 'Ground floor unloading',
      discountPercent: 5,
      gstPercent: 18,
      statusLabel: 'Estimate',
      loadBundledAssets: false,
    );

    expect(bytes.length, greaterThan(500));
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');

    final sampleBytes = await QuotePdfGenerator.generate(
      quoteCode: 'SMP-2026-001',
      items: items,
      isDealer: false,
      contactName: 'Walk-in Client',
      phone: '',
      site: 'Kitchen (120.00 sq.ft)',
      loadBundledAssets: false,
      isSampleQuotation: true,
    );
    expect(sampleBytes.length, greaterThan(500));
    expect(ascii.decode(sampleBytes.sublist(0, 5)), '%PDF-');
    expect(sampleBytes.length, isNot(equals(bytes.length)));
  });

  test('SalesmanLedgerSummary computes chronological running balance and totals', () {
    final entries = [
      SalesmanLedgerEntry(
        id: '2',
        salesmanId: 'slm-1',
        entryType: LedgerEntryType.payment,
        referenceNo: 'RCP-001',
        customerName: 'Apex Builders',
        tileSummary: 'NEFT Payment',
        totalBoxes: 0,
        totalSqFt: 0,
        amountInr: 40000,
        paymentMode: 'NEFT',
        notes: '',
        createdByUid: 'u1',
        entryDate: DateTime(2026, 12, 5),
        createdAt: DateTime(2026, 12, 5),
      ),
      SalesmanLedgerEntry(
        id: '1',
        salesmanId: 'slm-1',
        entryType: LedgerEntryType.sale,
        referenceNo: 'INV-001',
        customerName: 'Apex Builders',
        tileSummary: 'Calacatta Gold',
        totalBoxes: 50,
        totalSqFt: 775.0,
        amountInr: 100000,
        paymentMode: 'Credit 15d',
        notes: '',
        createdByUid: 'u1',
        entryDate: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      ),
      SalesmanLedgerEntry(
        id: '3',
        salesmanId: 'slm-1',
        entryType: LedgerEntryType.returnCredit,
        referenceNo: 'CRN-001',
        customerName: 'Apex Builders',
        tileSummary: 'Damaged box return',
        totalBoxes: 5,
        totalSqFt: 77.5,
        amountInr: 10000,
        paymentMode: 'Credit Note',
        notes: '',
        createdByUid: 'u1',
        entryDate: DateTime(2026, 12, 6),
        createdAt: DateTime(2026, 12, 6),
      ),
    ];

    final (summary, rowsNewestFirst) = SalesmanLedgerSummary.compute(entries);
    expect(summary.totalSalesInr, 100000);
    expect(summary.totalPaymentsInr, 40000);
    expect(summary.totalReturnsInr, 10000);
    expect(summary.balanceDueInr, 50000);
    expect(summary.totalBoxes, 45);
    expect(summary.totalSqFt, closeTo(697.5, 0.01));

    // Newest first: return (bal 50k), payment (bal 60k), sale (bal 100k)
    expect(rowsNewestFirst.map((r) => r.entry.id).toList(), ['3', '2', '1']);
    expect(rowsNewestFirst.map((r) => r.runningBalanceInr).toList(), [
      50000,
      60000,
      100000,
    ]);
  });

  testWidgets(
    'Salesmen directory, open ledger view, filter, and live entry creation work on 390px phone',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: JKtilesApp(),
        ),
      );
      await tester.pumpAndSettle();

      // App name updated cleanly to JK Tiles Co.
      expect(find.text('JK Tiles Co.'), findsOneWidget);

      // Navigate to Salesmen tab
      await tester.tap(find.text('Salesmen'));
      await tester.pumpAndSettle();

      expect(find.text('LIVE TEAM OVERVIEW'), findsOneWidget);
      expect(find.text('Arjun Rao'), findsOneWidget);
      expect(find.text('Meera Kulkarni'), findsOneWidget);

      // Search filters salesmen live
      await tester.enterText(
        find.byType(TextField).first,
        'Vikram',
      );
      await tester.pumpAndSettle();
      expect(find.text('Vikram Nair'), findsOneWidget);
      expect(find.text('Arjun Rao'), findsNothing);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      // Filter by Active / All
      final inactiveChip = find.text('Inactive');
      await tester.ensureVisible(inactiveChip);
      await tester.tap(inactiveChip);
      await tester.pumpAndSettle();
      expect(find.text('Arjun Rao'), findsNothing);

      // Back to All and open Arjun Rao's live ledger
      final allChip = find.text('All (4)');
      await tester.ensureVisible(allChip);
      await tester.tap(allChip);
      await tester.pumpAndSettle();
      final arjunCard = find.text('Arjun Rao');
      await tester.ensureVisible(arjunCard);
      await tester.tap(arjunCard);
      await tester.pumpAndSettle();

      expect(find.text('ACCOUNT BALANCE'), findsOneWidget);
      expect(find.text('INV-2026-869'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('RCP-2026-412'), findsOneWidget);

      // Record a new live ledger sale entry
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 350));
      await tester.pumpAndSettle();
      final addEntryBtn = find.text('Add Entry');
      await tester.ensureVisible(addEntryBtn);
      await tester.tap(addEntryBtn);
      await tester.pumpAndSettle();
      expect(find.text('Add Ledger Entry'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Customer / Buyer / Site *'),
        'Babusapalya Project',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Amount (INR) *'),
        '25000',
      );
      final saveEntryBtn = find.text('Save Ledger Entry');
      await tester.ensureVisible(saveEntryBtn);
      await tester.tap(saveEntryBtn);
      await tester.pumpAndSettle();

      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -180));
      await tester.pumpAndSettle();
      expect(find.text('Babusapalya Project'), findsOneWidget);
    },
  );

  testWidgets(
    'Invite-only auth gate blocks unauthenticated users, forbids self-register/guest, and unlocks after team sign-in',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authGateEnabledProvider.overrideWithValue(true)],
          child: const JKtilesApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Entry gate lands on TeamLoginScreen with no public register or guest bypass
      expect(find.text('Salesmen & Team Portal'), findsOneWidget);
      expect(find.text('Team Sign In'), findsOneWidget);
      expect(find.text('Register'), findsNothing);
      expect(find.text('Create Account'), findsNothing);
      expect(find.text('Continue as Guest Customer'), findsNothing);
      expect(find.text('Calacatta Aurelia Gold'), findsNothing);

      // Sign in with an Admin-provisioned salesman account
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Team Email ID'),
        'arjun.rao@jktiles.example',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'Pass@1234',
      );
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      // App unlocks Catalog and Salesmen tabs; non-admin does not see Admin team editor
      expect(find.text('Calacatta Aurelia Gold'), findsOneWidget);
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      expect(find.text('Arjun Rao'), findsOneWidget);
      expect(find.text('Team & Salesman Logins'), findsNothing);
    },
  );

  testWidgets(
    'Admin can provision a new Salesman login without leaving Admin session on 390px viewport',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: JKtilesApp(),
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(JKtilesApp)),
      );
      container
          .read(authControllerProvider.notifier)
          .enterPreviewRole(UserRole.team, isAdmin: true);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();

      final manageTile = find.text('Team & Salesman Logins');
      await tester.ensureVisible(manageTile);
      await tester.tap(manageTile);
      await tester.pumpAndSettle();

      expect(find.text('ACCESS CONTROL'), findsOneWidget);
      expect(find.text('Arjun Rao'), findsOneWidget);

      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Create Team Login'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full Name *'),
        'Kiran Deshmukh',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email ID *'),
        'kiran@jktiles.example',
      );
      final submitBtn = find.widgetWithText(FilledButton, 'Create Account');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Account Created'), findsOneWidget);
      expect(find.text('Copy Details'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.text('Kiran Deshmukh'), findsOneWidget);
    },
  );

  test('PreviewAuthRepository.extractResetCode handles raw codes, &amp; corruption, and scanner wrappers', () {
    expect(PreviewAuthRepository.extractResetCode('RAW_CODE_99'), 'RAW_CODE_99');
    expect(
      PreviewAuthRepository.extractResetCode(
        'https://jktiles-app-2026.web.app/auth-action.html?mode=resetPassword&oobCode=CODE_WEB_1&apiKey=k',
      ),
      'CODE_WEB_1',
    );
    expect(
      PreviewAuthRepository.extractResetCode(
        'https://jktiles-app-2026.firebaseapp.com/__/auth/action?mode=resetPassword&amp;oobCode=CODE_AMP_2&amp;apiKey=k',
      ),
      'CODE_AMP_2',
    );
    expect(
      PreviewAuthRepository.extractResetCode(
        'https://scanner.example/redirect?url=https%3A%2F%2Fjktiles-app-2026.web.app%2Fauth-action.html%3Fmode%3DresetPassword%26oobCode%3DCODE_WRAP_3',
      ),
      'CODE_WRAP_3',
    );
  });

  testWidgets(
    'Password Recovery sheet supports sending reset email without Use Link / Code option',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authGateEnabledProvider.overrideWithValue(true)],
          child: const JKtilesApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Forgot Password?'));
      await tester.pumpAndSettle();
      expect(find.text('Password Recovery'), findsOneWidget);
      expect(find.text('Use Link / Code'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextField, 'Registered Team Email ID'),
        'arjun.rao@jktiles.example',
      );
      await tester.tap(find.text('Send Reset Link'));
      await tester.pumpAndSettle();
      expect(find.text('Reset Link Sent'), findsOneWidget);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Password Recovery'), findsNothing);
    },
  );

  testWidgets(
    'Deep link /__/auth/action opens ResetPasswordScreen directly without login',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authGateEnabledProvider.overrideWithValue(true)],
          child: const JKtilesApp(),
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(JKtilesApp)),
      );
      container
          .read(appRouterProvider)
          .go('/__/auth/action?mode=resetPassword&oobCode=DEEP_RESET_99');
      await tester.pumpAndSettle();

      expect(find.text('Set New Password'), findsOneWidget);
      expect(find.text('Verified account: arjun.rao@jktiles.example'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'New Password *'),
        'JkTiles2026',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm New Password *'),
        'JkTiles2026',
      );
      await tester.tap(find.text('Update Password'));
      await tester.pumpAndSettle();

      expect(find.text('Ready to Sign In'), findsOneWidget);
    },
  );
}
