import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:jktiles/main.dart' as app;
import 'package:material_ui/material_ui.dart';

Future<void> _capture(
  IntegrationTestWidgetsFlutterBinding binding,
  String name,
) async {
  try {
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }
    await binding.takeScreenshot(name);
  } catch (_) {
    // Keep functional assertions running even if a headless runner skips screenshots.
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('JKtiles iOS Simulator end-to-end smoke walkthrough', (
    WidgetTester tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // When connected to live Firebase without an active team login, the app
    // must gate access strictly behind the invite-only Team Login screen.
    if (find.text('Team Sign In').evaluate().isNotEmpty) {
      expect(find.text('JK Tiles Co.'), findsOneWidget);
      expect(find.text('Salesmen & Team Portal'), findsOneWidget);
      expect(find.text('Register'), findsNothing);
      expect(find.text('Create Account'), findsNothing);
      expect(find.text('Continue as Guest Customer'), findsNothing);
      await _capture(binding, '01_team_login_ios');
      return;
    }

    // 1. Catalog tab renders cleanly
    expect(find.text('JK Tiles Co.'), findsOneWidget);
    await _capture(binding, '01_catalog_ios');

    // 2. Calculator tab: verify initial state + Add Room flow
    await tester.tap(find.text('Calculator'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Tile & Box Calculator'), findsOneWidget);
    expect(find.text('Random Room'), findsOneWidget);

    final addRoomBtn = find.text('Add Room');
    await tester.ensureVisible(addRoomBtn);
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Room Type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kitchen Tiles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Room').last);
    await tester.pumpAndSettle();
    expect(find.text('Kitchen'), findsOneWidget);
    await _capture(binding, '02_calculator_ios');

    // 3. Inquiry tab: add tile, toggle discount/GST, open PDF Share Preview
    await tester.tap(find.text('Inquiry'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('JK Tiles Co.'), findsOneWidget);
    expect(find.text('Customer Details'), findsOneWidget);

    await tester.tap(find.text('Add Tile').first);
    await tester.pumpAndSettle();
    expect(find.text('Add Tile to Quote'), findsOneWidget);

    // Select first catalog tile shown in the picker
    final firstTileCard = find.text('Calacatta Aurelia Gold');
    if (firstTileCard.evaluate().isNotEmpty) {
      await tester.tap(firstTileCard.first);
    } else {
      await tester.tap(find.byType(ListTile).first);
    }
    await tester.pumpAndSettle();

    expect(find.text('Discount & Tax'), findsOneWidget);
    final discountChip = find.text('5%').first;
    await tester.ensureVisible(discountChip);
    await tester.tap(discountChip);
    await tester.pumpAndSettle();

    final gstChip = find.text('18%');
    await tester.ensureVisible(gstChip);
    await tester.tap(gstChip);
    await tester.pumpAndSettle();
    await _capture(binding, '03_inquiry_quote_ios');

    final shareQuoteBtn = find.text('Share Quote');
    await tester.ensureVisible(shareQuoteBtn);
    await tester.tap(shareQuoteBtn);
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Quote Export Preview'), findsOneWidget);
    expect(find.text('Share PDF'), findsOneWidget);
    expect(find.text('Preview / Print PDF'), findsOneWidget);
    await _capture(binding, '04_share_pdf_ios');

    await tester.tap(find.text('Copy Text'));
    await tester.pumpAndSettle();

    // 4. Salesmen tab: verify directory + open live ledger
    await tester.tap(find.text('Salesmen'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Salesmen'), findsAtLeastNWidgets(1));
    expect(find.text('LIVE TEAM OVERVIEW'), findsOneWidget);
    await _capture(binding, '04b_salesmen_ios');
    final arjunCard = find.text('Arjun Rao');
    if (arjunCard.evaluate().isNotEmpty) {
      await tester.tap(arjunCard.first);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('ACCOUNT BALANCE'), findsOneWidget);
      await _capture(binding, '04c_salesman_ledger_ios');
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    // 5. Account tab
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Account & Role'), findsOneWidget);
    await _capture(binding, '05_account_ios');
  });
}
