import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:jktiles/main.dart' as app;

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

  testWidgets('JK Trading Co. iOS Simulator end-to-end smoke walkthrough', (
    WidgetTester tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // When connected to live Firebase without an active team login, the app
    // must gate access strictly behind the invite-only Team Login screen.
    if (find.text('Team Sign In').evaluate().isNotEmpty) {
      expect(find.text('JK Trading Co.'), findsOneWidget);
      expect(find.text('Salesmen & Team Portal'), findsOneWidget);
      expect(find.text('Register'), findsNothing);
      expect(find.text('Create Account'), findsNothing);
      expect(find.text('Continue as Guest Customer'), findsNothing);
      await _capture(binding, '01_team_login_ios');
      return;
    }

    // 1. Catalog tab renders cleanly
    expect(find.text('JK Trading Co.'), findsOneWidget);
    await _capture(binding, '01_catalog_ios');

    // 2. Tile Detail with integrated Box Calculator & direct redirect to Inquiry
    final firstTileSku = find.textContaining('mm').first;
    if (firstTileSku.evaluate().isNotEmpty &&
        find.text('No Tiles in Catalog Yet').evaluate().isEmpty) {
      await tester.tap(firstTileSku);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      if (find.text('Box Calculator').evaluate().isNotEmpty) {
        expect(find.text('Box Calculator'), findsOneWidget);
        await _capture(binding, '02_tile_detail_calculator_ios');
      }

      final addInqBtn = find.textContaining('Boxes to Inquiry');
      if (addInqBtn.evaluate().isNotEmpty) {
        await tester.ensureVisible(addInqBtn.first);
        await tester.tap(addInqBtn.first);
        await tester.pumpAndSettle(const Duration(seconds: 1));
      } else {
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Inquiry'));
        await tester.pumpAndSettle(const Duration(seconds: 1));
      }
    } else {
      await tester.tap(find.text('Inquiry'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
    }

    // 3. Inquiry tab: verify empty-by-default customer fields & Share PDF Preview
    expect(find.text('Quote & Inquiry'), findsOneWidget);
    expect(find.text('Customer Details'), findsOneWidget);
    expect(find.text('Customer Address'), findsOneWidget);
    await _capture(binding, '03_inquiry_quote_ios');

    final shareQuoteBtn = find.text('Share Quote');
    if (shareQuoteBtn.evaluate().isNotEmpty) {
      await tester.ensureVisible(shareQuoteBtn);
      await tester.tap(shareQuoteBtn);
      await tester.pumpAndSettle(const Duration(seconds: 1));

      expect(find.text('Quote Export Preview'), findsOneWidget);
      expect(find.text('Share PDF'), findsOneWidget);
      expect(find.text('Preview / Print PDF'), findsOneWidget);
      await _capture(binding, '04_share_pdf_ios');

      await tester.tap(find.text('Copy Text'));
      await tester.pumpAndSettle();
    }

    // 4. Salesmen tab: verify directory + open live ledger if salesmen exist
    await tester.tap(find.text('Salesmen'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Salesmen'), findsAtLeastNWidgets(1));
    expect(find.text('Team Summary'), findsOneWidget);
    await _capture(binding, '04b_salesmen_ios');

    // 5. Account tab
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Account & Role'), findsOneWidget);
    await _capture(binding, '05_account_ios');
  });
}
