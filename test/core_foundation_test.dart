import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
import 'package:jktiles/features/catalog/data/tile_media_service.dart';
import 'package:jktiles/features/catalog/domain/tile_product.dart';
import 'package:jktiles/features/catalog/presentation/admin_tile_form_screen.dart';
import 'package:jktiles/features/catalog/presentation/catalog_providers.dart';
import 'package:jktiles/features/inquiry/data/inquiry_repository.dart';
import 'package:jktiles/features/inquiry/domain/inquiry_item.dart';
import 'package:jktiles/features/inquiry/domain/quote_formatter.dart';
import 'package:jktiles/features/inquiry/domain/quote_pdf_generator.dart';
import 'package:jktiles/features/salesmen/domain/salesman_models.dart';
import 'package:jktiles/shared/widgets/error_view.dart';
import 'package:jktiles/shared/widgets/terra_feedback.dart';

import 'test_fixtures.dart';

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
    final tiles = TestFixtures.tiles;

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

  test('QuoteFormatter generates text summary and valid CSV output with custom rate', () {
    final tile = TestFixtures.tiles.first;
    final items = [InquiryItem(tile: tile, boxes: 4, customRatePerSqFt: 110)];

    final text = QuoteFormatter.formatTextSummary(
      items: items,
      total: 4 * tile.coverageSqFtPerBox * 110,
      contactName: 'Apex Studio',
    );
    expect(text, contains('JK Trading Co. Quote Summary'));
    expect(text, isNot(contains('(Dealer)')));
    expect(text, contains(tile.sku));
    expect(text, contains('110.00/sq.ft'));
    expect(text, contains('4 boxes'));
    expect(text, contains('Taxable Amount (Excl. 18% GST)'));
    expect(text, contains('CGST (9%)'));
    expect(text, contains('SGST (9%)'));

    final csv = QuoteFormatter.formatCsv(items: items);
    expect(csv, contains('SKU,Tile Name,Size,Finish,Boxes'));
    expect(csv, contains(tile.sku));
    expect(csv, contains('110.00'));
  });

  testWidgets('Catalog shows clean minimal cards and integrates Calculator in Tile Detail', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: TestFixtures.providerOverrides(),
        child: const JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Minimal Catalog card: no Calculate, + Inquire, Compare, MRP, or badges on cards
    expect(find.byTooltip('Compare tile'), findsNothing);
    expect(find.text('Calculate'), findsNothing);
    expect(find.text('+ Inquire'), findsNothing);
    expect(find.text('Customer MRP'), findsNothing);
    expect(find.text('Dealer Rates'), findsNothing);
    expect(find.text('Calculator'), findsNothing);
    // Only the top "In Stock" FilterChip exists; zero stock badges on cards/images
    expect(find.text('In Stock'), findsOneWidget);
    expect(find.text('Calacatta Aurelia Gold'), findsOneWidget);
    expect(find.text('JK-CAL-1200'), findsOneWidget);
    expect(find.textContaining('Glossy · 600 × 1200 mm'), findsNWidgets(2));

    // Favorite toggle + filter work
    await tester.tap(find.byTooltip('Save favorite').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();

    expect(find.text('Calacatta Aurelia Gold'), findsOneWidget);
    expect(find.text('Nero Marquina Royale'), findsNothing);

    // Tapping card opens Tile Detail with stock status, integrated Box Calculator & Add to Inquiry
    await tester.tap(find.text('Calacatta Aurelia Gold'));
    await tester.pumpAndSettle();
    expect(find.text('In Stock'), findsOneWidget);
    expect(find.text('Box Calculator'), findsOneWidget);
    expect(find.text('Share Sample Quotation'), findsOneWidget);
  });

  testWidgets('Admin Catalog Editor blocks non-admin and adds tile for admin', (
    WidgetTester tester,
  ) async {
    final container = ProviderContainer(
      overrides: TestFixtures.providerOverrides(),
    );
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
        .enterPreviewRole(UserRole.team, isAdmin: true);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Admin Catalog Editor'), findsOneWidget);
    await tester.tap(find.byTooltip('Admin Catalog Editor'));
    await tester.pumpAndSettle();

    expect(find.text('Admin Catalog Editor'), findsOneWidget);
    await tester.tap(find.text('Add Tile'));
    await tester.pumpAndSettle();

    expect(find.text('Add New Tile'), findsOneWidget);
    expect(find.text('Ivory Gold'), findsNothing);
    expect(find.text('Terracotta'), findsNothing);
    expect(find.text('Customizable Options & Specs'), findsNothing);
    expect(find.text('Brand / Collection'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tile Name *'),
      'Royal Carrara Test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'SKU Code *'),
      'JK-ROY-999',
    );
    final stockField = find.widgetWithText(TextFormField, 'Stock Boxes (Optional)');
    await tester.ensureVisible(stockField);
    await tester.enterText(stockField, '12');

    final saveBtn = find.widgetWithText(FilledButton, 'Save Tile');
    final formScroller = find.descendant(
      of: find.byType(AdminTileFormScreen),
      matching: find.byType(SingleChildScrollView),
    );
    await tester.drag(formScroller, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.drag(formScroller, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Royal Carrara Test'), findsOneWidget);
    expect(find.text('12 boxes'), findsOneWidget);
    expect(find.byTooltip('Clone tile'), findsNothing);

    // Optional Default Rate left empty hides Standard Rate on Product Detail and keeps Share only in header
    await tester.pageBack();
    await tester.pumpAndSettle();
    final newTileFinder = find.text('Royal Carrara Test');
    await tester.ensureVisible(newTileFinder);
    await tester.tap(newTileFinder);
    await tester.pumpAndSettle();
    expect(find.text('Standard Rate'), findsNothing);
    expect(find.text('Per Box Estimate'), findsNothing);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Low Stock · 12 boxes'), findsOneWidget);
    expect(find.text('No product photo'), findsOneWidget);
    expect(find.text('Color Tone'), findsNothing);
    expect(find.text('Available Options'), findsNothing);
    expect(find.byTooltip('Share tile specs'), findsOneWidget);
    expect(find.text('Share Product Details (WhatsApp)'), findsNothing);
  });

  test('TileProduct live stock status, custom labels, and WhatsApp share caption format accurately', () {
    const tile = TileProduct(
      id: 't-custom',
      name: 'Nero Sugar Slab',
      sku: 'JK-SUG-800',
      category: TileCategory.floor,
      rooms: [TileRoom.livingRoom],
      sizeLabel: '800 × 1600 mm',
      widthMm: 800,
      heightMm: 1600,
      tilesPerBox: 2,
      coverageSqFtPerBox: 27.55,
      finish: TileFinish.matte,
      colorName: 'Graphite',
      ratePerSqFt: 112,
      inStock: true,
      primaryColorHex: 0xFF222222,
      veinColorHex: 0xFFD4AF37,
      description: 'Rectified Italian sugar finish.',
      stockBoxes: 14,
      brand: 'Atelier Elite',
      thicknessMm: 9,
      customCategory: 'Parking',
      customFinish: 'Sugar',
      customOptions: [
        TileCustomOption(label: 'Edge', values: ['Rectified']),
      ],
    );

    expect(tile.effectiveCategoryLabel, 'Parking');
    expect(tile.effectiveFinishLabel, 'Sugar');
    expect(tile.isLowStock, isTrue);
    expect(tile.stockStatusLabel, 'Low Stock · 14 boxes');

    final caption = TileMediaService.formatShareCaption(tile);
    expect(caption, contains('> *Nero Sugar Slab*  `JK-SUG-800`'));
    expect(caption, contains('━━━━━━━━━━━━━━━━━━━━'));
    expect(caption, contains('*Size:* *800 × 1600 mm (9 mm)*'));
    expect(caption, contains('*Category:* *Parking*'));
    expect(caption, contains('*Finish:* Sugar'));
    expect(caption, contains('*Brand:* Atelier Elite'));
    expect(caption, contains('*Availability:* Low Stock · 14 boxes'));
    expect(caption, contains('*Edge:* Rectified'));
    expect(caption, contains('\n\n'));
  });

  test('TileMediaService.resolveMediaBytes and prepareShareFiles handle multiple product images', () async {
    final sample1 = base64Encode(utf8.encode('JK_TILE_PHOTO_1'));
    final sample2 = base64Encode(utf8.encode('JK_TILE_PHOTO_2'));
    final resolved = await TileMediaService.resolveMediaBytes(
      'data:image/jpeg;base64,$sample1',
    );
    expect(resolved, isNotNull);
    expect(utf8.decode(resolved!), 'JK_TILE_PHOTO_1');

    final tmp = await Directory.systemTemp.createTemp('jk_share_test_');
    addTearDown(() async {
      if (await tmp.exists()) {
        await tmp.delete(recursive: true);
      }
    });
    final multiTile = TestFixtures.tiles.first.copyWith(
      imageUrls: [
        'data:image/jpeg;base64,$sample1',
        'data:image/png;base64,$sample2',
      ],
    );
    final files = await TileMediaService.prepareShareFiles(
      multiTile,
      outputDir: tmp,
    );
    expect(files.length, 2);
    expect(files[0].path, endsWith('_1.jpg'));
    expect(files[1].path, endsWith('_2.png'));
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

  testWidgets('390px mobile-first viewport renders Catalog, Detail Calculator, Inquiry, and Account without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: TestFixtures.providerOverrides(),
        child: const JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Showroom Collection'), findsOneWidget);

    await tester.tap(find.text('Calacatta Aurelia Gold'));
    await tester.pumpAndSettle();
    expect(find.text('Box Calculator'), findsOneWidget);
    expect(find.text('TOTAL BOXES'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Dark Atelier Appearance'), findsOneWidget);
  });

  test('TileCalculatorService.calculateForTile applies custom rate override accurately', () {
    final tile = TestFixtures.tiles.first; // 15.5 sq.ft/box
    final result = TileCalculatorService.calculateForTile(
      areaSqFt: 200,
      tile: tile,
      customRatePerSqFt: 100,
    );
    // 200 / 15.5 = ceil(12.903) = 13 boxes -> 201.5 sq.ft supplied @ ₹100 = ₹20,150
    expect(result.boxesNeeded, 13);
    expect(result.actualCoveredSqFt, closeTo(201.5, 0.01));
    expect(result.estimatedPrice, closeTo(20150.0, 0.01));
  });

  testWidgets('Tile Detail integrates Box Calculator, custom rate, Add to Inquiry, and Sample Quotation at 390px', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: TestFixtures.providerOverrides(),
        child: const JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap product card directly from Catalog
    await tester.tap(find.text('Calacatta Aurelia Gold'));
    await tester.pumpAndSettle();

    expect(find.text('Box Calculator'), findsOneWidget);
    expect(find.text('Customer MRP'), findsNothing);
    expect(find.text('Dealer Rate'), findsNothing);

    // Enter custom area (200 sq.ft) and custom rate (100 ₹/sq.ft) directly on Tile Detail
    final areaField = find.widgetWithText(TextField, '120');
    await tester.ensureVisible(areaField);
    await tester.enterText(areaField, '200');
    await tester.pumpAndSettle();

    final rateField = find.widgetWithText(TextField, '145');
    await tester.ensureVisible(rateField);
    // Clearing rate and tapping Add must show required validation and block adding
    await tester.enterText(rateField, '');
    await tester.pumpAndSettle();
    final blockedAddBtn = find.text('Add 13 Boxes to Inquiry');
    await tester.ensureVisible(blockedAddBtn);
    await tester.tap(blockedAddBtn);
    await tester.pumpAndSettle();
    expect(find.text('Enter rate/sq.ft'), findsOneWidget);
    expect(find.text('Quote & Inquiry'), findsNothing);

    final emptyRateField = find.widgetWithText(TextField, 'Required');
    await tester.ensureVisible(emptyRateField);
    await tester.enterText(emptyRateField, '100');
    await tester.pumpAndSettle();

    // 200 / 15.5 = 13 boxes -> 201.5 * 100 = ₹20,150
    expect(find.text('13'), findsOneWidget);
    expect(find.text('₹20,150'), findsOneWidget);
    expect(find.text('Add 13 Boxes to Inquiry'), findsOneWidget);

    // Dismiss rate-required SnackBar and scroll cleanly above bottom bar before tapping Share Sample Quotation
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    final detailScroller = find.byType(SingleChildScrollView).first;
    await tester.drag(detailScroller, const Offset(0, -180));
    await tester.pumpAndSettle();
    final shareSampleBtn = find.text('Share Sample Quotation');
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

    // Dismiss SnackBar, then tap Add 13 Boxes to Inquiry -> directly redirects to Inquiry page
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    final addInqBtn = find.text('Add 13 Boxes to Inquiry');
    await tester.ensureVisible(addInqBtn);
    await tester.tap(addInqBtn);
    await tester.pumpAndSettle();

    expect(find.text('Quote & Inquiry'), findsOneWidget);
    expect(find.text('Line Items (1)'), findsOneWidget);
    expect(find.text('13 boxes'), findsOneWidget);
    expect(find.widgetWithText(TextField, '100'), findsOneWidget);
  });

  testWidgets('Inquiry supports empty customer fields, Customer Address, Add Tile redirect, custom rate, and Inquiry History on 390px mobile', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: TestFixtures.providerOverrides(),
        child: const JKtilesApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Inquiry'));
    await tester.pumpAndSettle();

    expect(find.text('Quote & Inquiry'), findsOneWidget);
    expect(find.text('Customer Details'), findsOneWidget);
    expect(find.text('Customer Name'), findsOneWidget);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.text('Customer Address'), findsOneWidget);
    expect(find.text('Site / Project'), findsNothing);
    expect(find.text('Discount & Tax'), findsNothing);
    expect(find.text('Line Items (0)'), findsOneWidget);
    expect(find.text('Your inquiry list is empty'), findsOneWidget);

    // Ensure customer text fields start completely empty (no prefilled admin/salesman name)
    final nameField = find.widgetWithText(TextField, 'Enter customer name');
    final phoneField = find.widgetWithText(TextField, 'Enter phone number');
    final addressField = find.widgetWithText(TextField, 'Enter customer address');
    expect(tester.widget<TextField>(nameField).controller?.text, isEmpty);
    expect(tester.widget<TextField>(phoneField).controller?.text, isEmpty);
    expect(tester.widget<TextField>(addressField).controller?.text, isEmpty);

    // Enter customer details
    await tester.enterText(nameField, 'Aarav Mehta');
    await tester.enterText(phoneField, '9876543210');
    await tester.enterText(addressField, '14 MG Road, Bengaluru');

    // Tapping Add Tile redirects straight to Catalog page
    await tester.tap(find.widgetWithText(FilledButton, 'Add Tile').first);
    await tester.pumpAndSettle();
    expect(find.text('Showroom Collection'), findsOneWidget);

    // Pick tile from Catalog -> Add to Inquiry redirects back to Inquiry
    await tester.tap(find.text('Calacatta Aurelia Gold').first);
    await tester.pumpAndSettle();
    final addFromDetailBtn = find.text('Add 8 Boxes to Inquiry');
    await tester.ensureVisible(addFromDetailBtn);
    await tester.tap(addFromDetailBtn);
    await tester.pumpAndSettle();

    expect(find.text('Quote & Inquiry'), findsOneWidget);
    expect(find.text('Line Items (1)'), findsOneWidget);
    expect(find.text('8 boxes'), findsOneWidget);
    expect(find.text('Discount & Tax'), findsNothing);
    expect(find.text('TOTAL BOXES'), findsOneWidget);
    expect(find.text('GRAND TOTAL'), findsOneWidget);

    // Let arrival confirmation SnackBar auto-dismiss so bottom buttons are unobstructed
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // Customize rate right on the quote line item (145 -> 100)
    final customRateField = find.widgetWithText(TextField, '145');
    await tester.ensureVisible(customRateField);
    await tester.enterText(customRateField, '100');
    await tester.pumpAndSettle();
    expect(find.text('₹12,400.00'), findsOneWidget);

    // Decrement box quantity with circular stepper (8 -> 7)
    await tester.tap(find.byTooltip('Decrease boxes'));
    await tester.pumpAndSettle();
    expect(find.text('7 boxes'), findsOneWidget);
    expect(find.text('7 Boxes'), findsOneWidget);

    // 18% GST inclusive breakdown after Total Coverage
    expect(find.text('Total Coverage'), findsOneWidget);
    expect(find.text('Taxable Amount (Excl. GST)'), findsOneWidget);
    expect(find.text('GST (18% Included)'), findsOneWidget);
    expect(find.text('CGST (9%)'), findsOneWidget);
    expect(find.text('SGST (9%)'), findsOneWidget);

    // Edit icon button on line item lets user customize sq.ft at the end
    final editItemBtn = find.byTooltip('Edit').last;
    await tester.ensureVisible(editItemBtn);
    await tester.pumpAndSettle();
    await tester.tap(editItemBtn);
    await tester.pumpAndSettle();
    final editSqFtField = find.widgetWithText(TextField, 'Square Feet (sq.ft)');
    expect(editSqFtField, findsOneWidget);
    await tester.enterText(editSqFtField, '200');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
    await tester.pumpAndSettle();
    expect(find.text('₹20,000.00'), findsOneWidget);
    expect(find.textContaining('200.00 sq.ft'), findsWidgets);

    // Open Share Quote modal (verifies PDF creation + Copy actions)
    final shareBtn = find.text('Share Quote');
    await tester.ensureVisible(shareBtn);
    await tester.tap(shareBtn);
    await tester.pumpAndSettle();
    expect(find.text('Quote Export Preview'), findsOneWidget);
    expect(find.text('Share PDF'), findsOneWidget);
    expect(find.text('Preview / Print PDF'), findsOneWidget);
    final copyTextBtn = find.text('Copy Text');
    await tester.ensureVisible(copyTextBtn);
    await tester.tap(copyTextBtn);
    await tester.pumpAndSettle();

    // Save Quote -> clears Inquiry and stores in Inquiry History
    final saveBtn = find.text('Save Quote');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Line Items (0)'), findsOneWidget);
    expect(find.text('Saved Quotes (1)'), findsNothing);
    expect(find.text('History (1)'), findsOneWidget);

    // Open Inquiry History page via top-right History button
    await tester.tap(find.text('History (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Inquiry History'), findsOneWidget);
    expect(find.text('Saved Quotes (1)'), findsOneWidget);
    expect(find.text('QT-${DateTime.now().year}-01 · Aarav Mehta'), findsOneWidget);
    expect(find.text('14 MG Road, Bengaluru'), findsOneWidget);
    expect(find.text('Approved'), findsNothing);
    expect(find.text('Load'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Add to Transaction'), findsOneWidget);

    // Tap Edit -> modify Customer Name -> tap Update Quote -> keeps same sequential ID QT-2026-01
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Editing QT-${DateTime.now().year}-01'), findsOneWidget);
    expect(find.text('Update Quote'), findsOneWidget);
    final editCustomerField = find.widgetWithText(TextField, 'Enter customer name');
    await tester.enterText(editCustomerField, 'Aarav Mehta Updated');
    await tester.pumpAndSettle();
    final updateQuoteBtn = find.text('Update Quote');
    await tester.ensureVisible(updateQuoteBtn);
    await tester.tap(updateQuoteBtn);
    await tester.pumpAndSettle();

    expect(find.text('QT-${DateTime.now().year}-01 · Aarav Mehta Updated'), findsOneWidget);

    // Tap Add to Transaction -> confirm single combined Sale & Paid entry -> appears in Salesman ledger
    final addTxBtn = find.text('Add to Transaction');
    await tester.ensureVisible(addTxBtn);
    await tester.tap(addTxBtn);
    await tester.pumpAndSettle();
    final confirmTxBtn = find.text('Confirm & Clear Transaction');
    expect(confirmTxBtn, findsOneWidget);
    await tester.ensureVisible(confirmTxBtn);
    await tester.tap(confirmTxBtn);
    await tester.pumpAndSettle();

    expect(find.text('Cleared · Arjun Rao'), findsOneWidget);
    expect(find.text('View (PDF)'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    final viewRecordBtn = find.text('Added to Arjun Rao · View Record');
    expect(viewRecordBtn, findsOneWidget);
    await tester.ensureVisible(viewRecordBtn);
    await tester.tap(viewRecordBtn);
    await tester.pumpAndSettle();
    expect(find.text('PERSONAL REPORTS'), findsOneWidget);
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -550),
    );
    await tester.pumpAndSettle();
    expect(find.text('Aarav Mehta Updated'), findsOneWidget);
    expect(find.text('Sale & Paid'), findsOneWidget);
  });

  test('Sequential Quote IDs increment globally across salesmen and sync offline temp IDs', () async {
    final repo = LocalInquiryRepository();
    final tile = TestFixtures.tiles.first;
    final items = [InquiryItem(tile: tile, boxes: 4)];

    InquirySubmission makeSubmission({
      required String id,
      required String name,
      required UserRole role,
      required DateTime createdAt,
    }) => InquirySubmission(
      id: id,
      contactName: name,
      phone: '9876543210',
      role: role,
      items: items,
      notes: 'Address: Bengaluru',
      createdAt: createdAt,
    );

    // Salesman 1 creates 2 online quotes -> QT-2026-01, QT-2026-02
    final q1 = await repo.submitInquiry(
      makeSubmission(
        id: 'a1',
        name: 'Aarav',
        role: UserRole.salesman,
        createdAt: DateTime(2026, 12, 10, 9, 0),
      ),
    );
    final q2 = await repo.submitInquiry(
      makeSubmission(
        id: 'a2',
        name: 'Bhavya',
        role: UserRole.salesman,
        createdAt: DateTime(2026, 12, 10, 9, 5),
      ),
    );
    expect(q1.displayQuoteNumber, 'QT-2026-01');
    expect(q1.isPendingSync, isFalse);
    expect(q2.displayQuoteNumber, 'QT-2026-02');

    // Device goes offline -> gets temporary code QT-2026-TMP-01
    repo.isOffline = true;
    final offline1 = await repo.submitInquiry(
      makeSubmission(
        id: 'a3',
        name: 'Charan',
        role: UserRole.salesman,
        createdAt: DateTime(2026, 12, 10, 9, 10),
      ),
    );
    expect(offline1.displayQuoteNumber, 'QT-2026-TMP-01');
    expect(offline1.isPendingSync, isTrue);

    // Another salesman creates quote online while offline device is disconnected -> QT-2026-03
    repo.isOffline = false;
    final q3 = await repo.submitInquiry(
      makeSubmission(
        id: 'a4',
        name: 'Deepak',
        role: UserRole.salesman,
        createdAt: DateTime(2026, 12, 10, 9, 15),
      ),
    );
    expect(q3.displayQuoteNumber, 'QT-2026-03');

    // Offline device reconnects and syncs -> temporary quote becomes QT-2026-04
    final syncedCount = await repo.syncPendingQuotes();
    expect(syncedCount, 1);
    final history = await repo.fetchHistory();
    final charanQuote = history.firstWhere((e) => e.contactName == 'Charan');
    expect(charanQuote.displayQuoteNumber, 'QT-2026-04');
    expect(charanQuote.isPendingSync, isFalse);
  });

  test('QuotePdfGenerator builds valid PDF document with custom rate, discount, and GST', () async {
    final tiles = TestFixtures.tiles;
    final items = [
      InquiryItem(tile: tiles[0], boxes: 4, customRatePerSqFt: 125),
      InquiryItem(tile: tiles[1], boxes: 2),
    ];

    expect(
      QuotePdfGenerator.buildFileName('QT-2026-041'),
      'JK_Trading_Co_QT-2026-041.pdf',
    );

    final tinyPng = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );
    final invalidImgBytes = Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 0x00]);
    final bytes = await QuotePdfGenerator.generate(
      quoteCode: 'QT-2026-041',
      items: items,
      contactName: 'Aarav Mehta',
      phone: '9876543210',
      site: '',
      notes: 'Address: 14 MG Road, Bengaluru',
      discountPercent: 5,
      gstPercent: 18,
      statusLabel: 'Estimate',
      loadBundledAssets: false,
      resolvedImages: {
        tiles[0].id: tinyPng,
        tiles[1].id: invalidImgBytes,
      },
      resolveNetworkImages: false,
    );

    expect(bytes.length, greaterThan(500));
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');

    final sampleBytes = await QuotePdfGenerator.generate(
      quoteCode: 'SMP-2026-001',
      items: items,
      contactName: 'Walk-in Client',
      phone: '',
      site: '120.00 sq.ft',
      loadBundledAssets: false,
      isSampleQuotation: true,
    );
    expect(sampleBytes.length, greaterThan(500));
    expect(ascii.decode(sampleBytes.sublist(0, 5)), '%PDF-');
    expect(sampleBytes.length, isNot(equals(bytes.length)));

    // Multi-page PDF renders page 1 header cleanly and subsequent pages without header error
    final multiPageItems = List.generate(
      18,
      (i) => InquiryItem(
        tile: tiles[i % tiles.length],
        boxes: i + 1,
        customSqFt: (i + 1) * 15.0,
      ),
    );
    final multiBytes = await QuotePdfGenerator.generate(
      quoteCode: 'QT-2026-MULTI',
      items: multiPageItems,
      contactName: 'Multi Page Builder',
      phone: '9988776655',
      site: 'Bengaluru',
      loadBundledAssets: false,
    );
    expect(multiBytes.length, greaterThan(bytes.length));
    expect(ascii.decode(multiBytes.sublist(0, 5)), '%PDF-');
  });

  test('GstInclusiveBreakdown excludes 18% GST and splits CGST 9% and SGST 9%', () {
    final breakdown = GstInclusiveBreakdown.fromGrossTotal(11800.0);
    expect(breakdown.taxableAmount, closeTo(10000.0, 0.01));
    expect(breakdown.totalGst, closeTo(1800.0, 0.01));
    expect(breakdown.cgst, closeTo(900.0, 0.01));
    expect(breakdown.sgst, closeTo(900.0, 0.01));
    expect(breakdown.grandTotal, closeTo(11800.0, 0.01));
    expect(breakdown.halfRateLabel, '9');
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

    // Personal Weekly / Monthly / Yearly breakdown relative to Dec 10, 2026
    final periodEntries = [
      ...entries, // Dec 1, Dec 5, Dec 6 (same month, prior week)
      SalesmanLedgerEntry(
        id: '4',
        salesmanId: 'slm-1',
        entryType: LedgerEntryType.sale,
        referenceNo: 'INV-WK-1',
        customerName: 'This Week Builder',
        tileSummary: 'Carrara',
        totalBoxes: 10,
        totalSqFt: 155,
        amountInr: 22000,
        paymentMode: 'UPI',
        notes: '',
        createdByUid: 'u1',
        entryDate: DateTime(2026, 12, 9),
        createdAt: DateTime(2026, 12, 9),
      ),
      SalesmanLedgerEntry(
        id: '5',
        salesmanId: 'slm-1',
        entryType: LedgerEntryType.sale,
        referenceNo: 'INV-YR-1',
        customerName: 'Early Year Builder',
        tileSummary: 'Onyx',
        totalBoxes: 20,
        totalSqFt: 310,
        amountInr: 50000,
        paymentMode: 'NEFT',
        notes: '',
        createdByUid: 'u1',
        entryDate: DateTime(2026, 3, 15),
        createdAt: DateTime(2026, 3, 15),
      ),
    ];
    final reports = SalesmanLedgerSummary.computePeriodReports(
      periodEntries,
      now: DateTime(2026, 12, 10),
    );
    expect(reports.weekly.totalSalesInr, 22000);
    expect(reports.weekly.totalBoxes, 10);
    expect(reports.monthly.totalSalesInr, 122000);
    expect(reports.monthly.totalPaymentsInr, 40000);
    expect(reports.yearly.totalSalesInr, 172000);
    expect(reports.yearly.totalBoxes, 75);

    final customRangeReport = SalesmanLedgerSummary.computeCustomRangeReport(
      periodEntries,
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 6),
    );
    expect(customRangeReport.totalSalesInr, 100000);
    expect(customRangeReport.totalPaymentsInr, 40000);
    expect(customRangeReport.totalReturnsInr, 10000);
    expect(customRangeReport.totalBoxes, 45);
    expect(customRangeReport.rangeLabel, '01 Dec – 06 Dec 2026');

    // Combined Sale & Paid entry updates both Sales and Collected with zero balance due
    final (combinedSummary, combinedRows) = SalesmanLedgerSummary.compute([
      SalesmanLedgerEntry(
        id: 'tx-comb-1',
        salesmanId: 'slm-1',
        entryType: LedgerEntryType.clearedSale,
        referenceNo: 'QT-2026-09',
        customerName: 'Cleared Customer',
        tileSummary: 'Calacatta Gold',
        totalBoxes: 12,
        totalSqFt: 186,
        amountInr: 25000,
        paymentMode: 'UPI · Paid & Cleared',
        notes: 'Cleared',
        createdByUid: 'u1',
        entryDate: DateTime(2026, 12, 10),
        createdAt: DateTime(2026, 12, 10),
      ),
    ]);
    expect(combinedSummary.entryCount, 1);
    expect(combinedSummary.totalSalesInr, 25000);
    expect(combinedSummary.totalPaymentsInr, 25000);
    expect(combinedSummary.balanceDueInr, 0);
    expect(combinedSummary.totalBoxes, 12);
    expect(combinedRows.single.runningBalanceInr, 0);
  });

  testWidgets(
    'Salesmen directory, open ledger view, filter, and live entry creation work on 390px phone',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: TestFixtures.providerOverrides(),
          child: const JKtilesApp(),
        ),
      );
      await tester.pumpAndSettle();

      // App name updated cleanly to JK Trading Co.
      expect(find.text('JK Trading Co.'), findsOneWidget);

      // Navigate to Salesmen tab
      await tester.tap(find.text('Salesmen'));
      await tester.pumpAndSettle();

      expect(find.text('Team Summary'), findsOneWidget);
      expect(find.text('Arjun Rao'), findsOneWidget);
      expect(find.text('Vikram Nair'), findsOneWidget);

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
      final allChip = find.text('All (2)');
      await tester.ensureVisible(allChip);
      await tester.tap(allChip);
      await tester.pumpAndSettle();
      final arjunCard = find.text('Arjun Rao');
      await tester.ensureVisible(arjunCard);
      await tester.tap(arjunCard);
      await tester.pumpAndSettle();

      expect(find.text('ACCOUNT BALANCE'), findsOneWidget);
      expect(find.text('PERSONAL REPORTS'), findsOneWidget);
      expect(find.text('Weekly · Monthly · Yearly Overview'), findsNothing);
      expect(find.text('Weekly'), findsOneWidget);
      expect(find.text('Monthly'), findsOneWidget);
      expect(find.text('Yearly'), findsOneWidget);
      expect(find.text('Customize Date'), findsOneWidget);
      expect(find.text('Select Date'), findsNothing);

      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Customize Date'));
      await tester.pumpAndSettle();
      expect(find.text('Customize Date (From X to Y)'), findsOneWidget);
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      final customScroll = find.byType(CustomScrollView).last;
      await tester.drag(customScroll, const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(find.text('RCP-2026-109'), findsOneWidget);
      await tester.drag(customScroll, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('INV-2026-412'), findsOneWidget);

      // Record a new live ledger sale entry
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

      await tester.ensureVisible(find.text('Babusapalya Project'));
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
          overrides: TestFixtures.providerOverrides(authGateEnabled: true),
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
        'arjun.rao@jktiles.co',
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
        ProviderScope(
          overrides: TestFixtures.providerOverrides(),
          child: const JKtilesApp(),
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
          overrides: TestFixtures.providerOverrides(authGateEnabled: true),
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
        'arjun.rao@jktiles.co',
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
          overrides: TestFixtures.providerOverrides(authGateEnabled: true),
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
      expect(find.text('Verified account: arjun.rao@jktiles.co'), findsOneWidget);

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

  testWidgets(
    'Back button steps safely back from Quote Edit to Inquiry History, Tile Detail, and across tabs without exiting app',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: TestFixtures.providerOverrides(),
          child: const JKtilesApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Tile Detail -> Add Boxes to Inquiry -> Back returns to Tile Detail -> Back returns to Catalog.
      await tester.tap(find.text('Calacatta Aurelia Gold').first);
      await tester.pumpAndSettle();
      expect(find.text('Share Sample Quotation'), findsOneWidget);

      final addFromDetailBtn = find.text('Add 8 Boxes to Inquiry');
      await tester.ensureVisible(addFromDetailBtn);
      await tester.tap(addFromDetailBtn);
      await tester.pumpAndSettle();
      expect(find.text('Quote & Inquiry'), findsOneWidget);

      // Wait for SnackBar auto-dismiss cleanly
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // Step back 1 step from Inquiry -> lands back on Tile Detail
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Share Sample Quotation'), findsOneWidget);

      // Step back 1 step from Tile Detail -> lands back on Catalog
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Showroom Collection'), findsOneWidget);

      // 2. Non-home tab history: Catalog -> Salesmen -> Account -> system Back -> Salesmen -> AppBar Back -> Catalog
      await tester.tap(find.text('Salesmen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Live Salesmen Ledgers'), findsOneWidget);

      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      expect(find.text('Account & Role'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.textContaining('Live Salesmen Ledgers'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Showroom Collection'), findsOneWidget);

      // 3. Save a quote, open Inquiry History, tap Edit, then step back WITHOUT tapping Update Quote.
      await tester.tap(find.text('Inquiry'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter customer name'),
        'Rohan Kapoor',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter phone number'),
        '9876501234',
      );
      final saveQuoteBtn = find.text('Save Quote');
      await tester.ensureVisible(saveQuoteBtn);
      await tester.tap(saveQuoteBtn);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('History').first);
      await tester.pumpAndSettle();
      expect(find.text('Inquiry History'), findsOneWidget);
      expect(find.textContaining('Rohan Kapoor'), findsWidgets);

      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();
      expect(find.text('Quote & Inquiry'), findsOneWidget);
      expect(find.text('Update Quote'), findsOneWidget);
      expect(find.textContaining('Editing '), findsOneWidget);

      // Simulate Android system Back while editing -> must cancel editing & return to Inquiry History!
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Inquiry History'), findsOneWidget);

      // Tap Edit again, then tap AppBar Back -> must also return cleanly to Inquiry History!
      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();
      expect(find.text('Update Quote'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Inquiry History'), findsOneWidget);

      // Step back from Inquiry History -> Inquiry -> Catalog without closing the app
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Quote & Inquiry'), findsOneWidget);
      expect(find.text('Update Quote'), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Showroom Collection'), findsOneWidget);
    },
  );

  testWidgets(
    'TerraSnack enforces <=3s standard and <=4s important popups with action buttons',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => TerraSnack.show(
                      context,
                      'Standard notice',
                      duration: const Duration(seconds: 9),
                    ),
                    child: const Text('Show Standard'),
                  ),
                  TextButton(
                    onPressed: () => TerraSnack.important(
                      context,
                      'Important notice',
                      duration: const Duration(seconds: 12),
                    ),
                    child: const Text('Show Important'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Standard'));
      await tester.pump();
      final stdSnack = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(stdSnack.duration.inSeconds, lessThanOrEqualTo(3));
      expect(stdSnack.action, isNull);

      await tester.tap(find.text('Show Important'));
      await tester.pump();
      final impSnack = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(impSnack.duration.inSeconds, lessThanOrEqualTo(4));
      expect(impSnack.action?.label, 'OK');
    },
  );

  testWidgets(
    'Admin adds custom Recommended Room on Tile Form and views it on Tile Detail',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const adminUser = AppUser(
        id: 'admin-1',
        name: 'Kunal Admin',
        email: 'admin@jktiles.co',
        role: UserRole.team,
        isAdmin: true,
        companyName: 'JK Trading Co.',
        isActive: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: TestFixtures.providerOverrides(
            authGateEnabled: false,
            initialUser: adminUser,
          ),
          child: const JKtilesApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      final openCatalogBtn = find.text('Admin Catalog Editor');
      await tester.ensureVisible(openCatalogBtn);
      await tester.tap(openCatalogBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add Tile'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Tile Name *'),
        'Mandir Pearl Onyx',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'SKU Code *'),
        'JK-MPO-600',
      );

      final otherRoomChip = find.text('Other / Custom');
      await tester.ensureVisible(otherRoomChip);
      await tester.tap(otherRoomChip);
      await tester.pumpAndSettle();

      final customRoomField = find.widgetWithText(TextField, 'Custom Room Name');
      await tester.ensureVisible(customRoomField);
      await tester.enterText(customRoomField, 'Pooja Room');
      await tester.tap(find.widgetWithText(FilledButton, 'Add').last);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(InputChip, 'Pooja Room'), findsOneWidget);

      final saveBtn = find.text('Save Tile');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Pop back to Catalog and open newly created tile
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catalog'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mandir Pearl Onyx'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Chip, 'Pooja Room'), findsOneWidget);
    },
  );

  testWidgets(
    'Admin Add to Transaction credits Admin record instead of Nitesh/Arjun, and Admin can edit ledger entries',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const adminUser = AppUser(
        id: 'admin-owner-1',
        name: 'JK Owner',
        email: 'owner@jktiles.co',
        role: UserRole.team,
        isAdmin: true,
        companyName: 'JK Trading Co.',
        isActive: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: TestFixtures.providerOverrides(
            authGateEnabled: false,
            initialUser: adminUser,
          ),
          child: const JKtilesApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Admin calculates & adds tile to Inquiry, saves quote
      await tester.tap(find.text('Calacatta Aurelia Gold').first);
      await tester.pumpAndSettle();
      final addBtn = find.text('Add 8 Boxes to Inquiry');
      await tester.ensureVisible(addBtn);
      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Enter customer name'),
        'Admin Direct Buyer',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter phone number'),
        '9988776655',
      );
      final saveQuoteBtn = find.text('Save Quote');
      await tester.ensureVisible(saveQuoteBtn);
      await tester.tap(saveQuoteBtn);
      await tester.pumpAndSettle();

      // Dismiss saved quote SnackBar via its Open button to jump straight to Inquiry History
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final addTxBtn = find.text('Add to Transaction').first;
      await tester.ensureVisible(addTxBtn);
      await tester.tap(addTxBtn);
      await tester.pumpAndSettle();

      // Must default to Admin's own record (JK Owner (Admin)), NOT first salesman (Arjun Rao)
      expect(find.textContaining('JK Owner (Admin)'), findsOneWidget);

      await tester.tap(find.text('Confirm & Clear Transaction'));
      await tester.pumpAndSettle();
      expect(find.text('Cleared · JK Owner (Admin)'), findsOneWidget);

      // Jump to Admin's ledger via SnackBar Open button & verify entry is there + Admin can Edit it
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.drag(
        find.byType(CustomScrollView).last,
        const Offset(0, -550),
      );
      await tester.pumpAndSettle();
      expect(find.text('Admin Direct Buyer'), findsOneWidget);
      final editEntryBtn = find.byTooltip('Edit entry').first;
      await tester.ensureVisible(editEntryBtn);
      await tester.tap(editEntryBtn);
      await tester.pumpAndSettle();

      expect(find.text('Edit Ledger Entry'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Customer / Buyer / Site *'),
        'Admin Direct Buyer Edited',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Amount (INR) *'),
        '25000',
      );
      final saveChangesBtn = find.text('Save Changes');
      await tester.ensureVisible(saveChangesBtn);
      await tester.tap(saveChangesBtn);
      await tester.pumpAndSettle();

      expect(find.text('Admin Direct Buyer Edited'), findsOneWidget);
      expect(find.textContaining('25,000'), findsWidgets);
    },
  );
}
