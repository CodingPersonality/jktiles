import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/terra_format.dart';
import '../presentation/inquiry_providers.dart';
import 'inquiry_item.dart';

/// Generates a branded Terra Atelier A4 PDF quotation for Android & iOS sharing.
class QuotePdfGenerator {
  const QuotePdfGenerator._();

  static const _creamBg = PdfColor.fromInt(0xFFF7F3EE);
  static const _lowCard = PdfColor.fromInt(0xFFFAF6F1);
  static const _containerBg = PdfColor.fromInt(0xFFF2ECE5);
  static const _whiteBg = PdfColor.fromInt(0xFFFFFFFF);
  static const _primary = PdfColor.fromInt(0xFF604630);
  static const _secondaryBg = PdfColor.fromInt(0xFFF0DCCD);
  static const _onSecondary = PdfColor.fromInt(0xFF4F4237);
  static const _ink = PdfColor.fromInt(0xFF1E1B19);
  static const _muted = PdfColor.fromInt(0xFF4F453D);
  static const _border = PdfColor.fromInt(0xFFDDD3C8);
  static const _success = PdfColor.fromInt(0xFF2E6A44);

  /// Safe filename for sharing via Android/iOS native share sheets.
  static String buildFileName(String quoteCode) {
    final safe = quoteCode.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return 'JKtiles_$safe.pdf';
  }

  /// Generates valid A4 PDF bytes using bundled Terra Atelier fonts when available.
  static Future<Uint8List> generate({
    required String quoteCode,
    required List<InquiryItem> items,
    required bool isDealer,
    required String contactName,
    required String phone,
    String site = '',
    String notes = '',
    int discountPercent = 0,
    int gstPercent = 0,
    String statusLabel = 'Estimate',
    DateTime? createdAt,
    bool loadBundledAssets = true,
  }) async {
    pw.Font? displayFont;
    pw.Font? regularFont;
    pw.Font? boldFont;
    pw.Font? monoFont;
    pw.ImageProvider? logoImage;

    if (loadBundledAssets) {
      displayFont = await _tryLoadFont('assets/fonts/PlayfairDisplay-SemiBold.ttf');
      regularFont = await _tryLoadFont('assets/fonts/Raleway-Regular.ttf');
      boldFont = await _tryLoadFont('assets/fonts/Raleway-SemiBold.ttf');
      monoFont = await _tryLoadFont('assets/fonts/SplineSansMono-Medium.ttf');
      logoImage = await _tryLoadImage('assets/images/jktiles_logo.jpg');
    }

    final hasUnicodeRupee = regularFont != null && boldFont != null;
    final baseRegular = regularFont ?? pw.Font.helvetica();
    final baseBold = boldFont ?? pw.Font.helveticaBold();
    final headingFont = displayFont ?? baseBold;
    final codeFont = monoFont ?? baseRegular;

    String money(double value, {int decimals = 2}) {
      final formatted = TerraFormat.inr(value, decimals: decimals);
      return hasUnicodeRupee ? formatted : formatted.replaceAll('₹', 'Rs.');
    }

    String cleanText(String input) {
      if (hasUnicodeRupee) return input;
      return input
          .replaceAll('₹', 'Rs.')
          .replaceAll('×', 'x')
          .replaceAll('·', '-')
          .replaceAll('²', '^2');
    }

    final date = createdAt ?? DateTime.now();
    final dateStr =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

    final totalBoxes = items.fold<int>(0, (sum, item) => sum + item.boxes);
    final totalSqFt = items.fold<double>(
      0.0,
      (sum, item) => sum + item.totalSqFt,
    );
    final totalSqM = totalSqFt / AppConstants.sqMetersToSqFeet;
    final subtotal = items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost(isDealer: isDealer),
    );
    final taxState = InquiryTaxDiscountState(
      discountPercent: discountPercent,
      gstPercent: gstPercent,
    );
    final discountAmt = taxState.discountAmount(subtotal);
    final gstAmt = taxState.gstAmount(subtotal);
    final grandTotal = taxState.grandTotal(subtotal);

    final doc = pw.Document(
      title: 'JK Tiles & Ceramics Quote $quoteCode',
      author: 'JK Tiles & Ceramics',
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        theme: pw.ThemeData.withFont(
          base: baseRegular,
          bold: baseBold,
        ),
        header: (context) => pw.Container(
          padding: const pw.EdgeInsets.all(14),
          margin: const pw.EdgeInsets.only(bottom: 14),
          decoration: pw.BoxDecoration(
            color: _creamBg,
            borderRadius: pw.BorderRadius.circular(10),
            border: pw.Border.all(color: _border),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logoImage != null) ...[
                pw.ClipRRect(
                  horizontalRadius: 6,
                  verticalRadius: 6,
                  child: pw.Image(logoImage, width: 38, height: 38),
                ),
                pw.SizedBox(width: 10),
              ] else
                pw.Container(
                  width: 38,
                  height: 38,
                  margin: const pw.EdgeInsets.only(right: 10),
                  decoration: pw.BoxDecoration(
                    color: _primary,
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  alignment: pw.Alignment.center,
                  child: pw.Text(
                    'JK',
                    style: pw.TextStyle(
                      font: headingFont,
                      color: _whiteBg,
                      fontSize: 15,
                    ),
                  ),
                ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'JK Tiles & Ceramics',
                      style: pw.TextStyle(
                        font: headingFont,
                        fontSize: 18,
                        color: _ink,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      cleanText('Quote Pro · Formal Material Estimate'),
                      style: pw.TextStyle(fontSize: 9.5, color: _muted),
                    ),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: pw.BoxDecoration(
                      color: _secondaryBg,
                      borderRadius: pw.BorderRadius.circular(999),
                    ),
                    child: pw.Text(
                      statusLabel.toUpperCase(),
                      style: pw.TextStyle(
                        font: baseBold,
                        fontSize: 8.5,
                        color: _onSecondary,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Ref: $quoteCode',
                    style: pw.TextStyle(
                      font: codeFont,
                      fontSize: 9,
                      color: _ink,
                    ),
                  ),
                  pw.Text(
                    'Date: $dateStr',
                    style: pw.TextStyle(fontSize: 8.5, color: _muted),
                  ),
                ],
              ),
            ],
          ),
        ),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 10),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _border)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                cleanText(
                  'JK Tiles & Ceramics · Subject to batch & stock confirmation.',
                ),
                style: pw.TextStyle(fontSize: 8, color: _muted),
              ),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ],
          ),
        ),
        build: (context) => [
          // Client Details Panel
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _lowCard,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _border),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'PREPARED FOR',
                        style: pw.TextStyle(
                          font: baseBold,
                          fontSize: 8,
                          color: _primary,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        contactName.trim().isEmpty
                            ? 'Walk-in Customer'
                            : contactName.trim(),
                        style: pw.TextStyle(
                          font: baseBold,
                          fontSize: 12,
                          color: _ink,
                        ),
                      ),
                      if (phone.trim().isNotEmpty)
                        pw.Text(
                          'Phone: ${phone.trim()}',
                          style: pw.TextStyle(fontSize: 9.5, color: _muted),
                        ),
                      if (site.trim().isNotEmpty)
                        pw.Text(
                          'Site / Project: ${site.trim()}',
                          style: pw.TextStyle(fontSize: 9.5, color: _muted),
                        ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'PRICING TIER',
                      style: pw.TextStyle(
                        font: baseBold,
                        fontSize: 8,
                        color: _primary,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      isDealer ? 'Authorized Dealer Rate' : 'Retail MRP',
                      style: pw.TextStyle(
                        font: baseBold,
                        fontSize: 10,
                        color: _ink,
                      ),
                    ),
                    pw.Text(
                      '${items.length} ${items.length == 1 ? 'SKU' : 'SKUs'} | $totalBoxes Boxes',
                      style: pw.TextStyle(fontSize: 9.5, color: _muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // Material Line Items Table
          pw.Text(
            'Material Schedule',
            style: pw.TextStyle(font: headingFont, fontSize: 14, color: _ink),
          ),
          pw.SizedBox(height: 6),
          pw.Table(
            border: pw.TableBorder.all(color: _border, width: 0.7),
            columnWidths: const {
              0: pw.FlexColumnWidth(3.2),
              1: pw.FlexColumnWidth(1.6),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(1.4),
              4: pw.FlexColumnWidth(1.7),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _primary),
                children: [
                  _tableHeaderCell('Tile & SKU', baseBold),
                  _tableHeaderCell('Spec', baseBold),
                  _tableHeaderCell('Rate', baseBold, alignRight: true),
                  _tableHeaderCell('Qty', baseBold, alignRight: true),
                  _tableHeaderCell('Amount', baseBold, alignRight: true),
                ],
              ),
              for (var i = 0; i < items.length; i++)
                _buildItemRow(
                  item: items[i],
                  isDealer: isDealer,
                  shaded: i.isOdd,
                  baseRegular: baseRegular,
                  baseBold: baseBold,
                  codeFont: codeFont,
                  money: money,
                  cleanText: cleanText,
                ),
            ],
          ),
          pw.SizedBox(height: 14),

          // Estimate Totals Summary Card
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _containerBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _border),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'TOTAL BOXES',
                          style: pw.TextStyle(fontSize: 8, color: _muted),
                        ),
                        pw.Text(
                          '$totalBoxes ${totalBoxes == 1 ? 'Box' : 'Boxes'}',
                          style: pw.TextStyle(
                            font: headingFont,
                            fontSize: 18,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'GRAND TOTAL',
                          style: pw.TextStyle(fontSize: 8, color: _muted),
                        ),
                        pw.Text(
                          money(grandTotal, decimals: 0),
                          style: pw.TextStyle(
                            font: baseBold,
                            fontSize: 19,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Divider(color: _border, height: 1),
                pw.SizedBox(height: 8),
                _summaryRow(
                  'Total Coverage',
                  cleanText(
                    '${TerraFormat.sqFt(totalSqFt)} · ${totalSqM.toStringAsFixed(2)} m²',
                  ),
                  baseRegular,
                  baseBold,
                ),
                pw.SizedBox(height: 4),
                _summaryRow(
                  'Tiles Subtotal',
                  money(subtotal),
                  baseRegular,
                  baseBold,
                ),
                pw.SizedBox(height: 4),
                _summaryRow(
                  'Trade Discount ($discountPercent%)',
                  '-${money(discountAmt)}',
                  baseRegular,
                  baseBold,
                  valueColor: _success,
                ),
                pw.SizedBox(height: 4),
                _summaryRow(
                  'GST ($gstPercent%)',
                  '+${money(gstAmt)}',
                  baseRegular,
                  baseBold,
                ),
              ],
            ),
          ),

          if (notes.trim().isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _whiteBg,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: _border),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'DELIVERY & PROJECT NOTES',
                    style: pw.TextStyle(
                      font: baseBold,
                      fontSize: 8,
                      color: _primary,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    cleanText(notes.trim()),
                    style: pw.TextStyle(fontSize: 9.5, color: _ink),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _tableHeaderCell(
    String text,
    pw.Font boldFont, {
    bool alignRight = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      child: pw.Text(
        text,
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          font: boldFont,
          fontSize: 9,
          color: _whiteBg,
        ),
      ),
    );
  }

  static pw.TableRow _buildItemRow({
    required InquiryItem item,
    required bool isDealer,
    required bool shaded,
    required pw.Font baseRegular,
    required pw.Font baseBold,
    required pw.Font codeFont,
    required String Function(double, {int decimals}) money,
    required String Function(String) cleanText,
  }) {
    final rate = item.tile.priceForRole(isDealer: isDealer);
    final subtotal = item.estimatedCost(isDealer: isDealer);
    final pcs = item.boxes * item.tile.tilesPerBox;

    return pw.TableRow(
      decoration: pw.BoxDecoration(color: shaded ? _lowCard : _whiteBg),
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                item.tile.name,
                style: pw.TextStyle(font: baseBold, fontSize: 9.5, color: _ink),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                item.tile.sku,
                style: pw.TextStyle(font: codeFont, fontSize: 8, color: _muted),
              ),
            ],
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                cleanText(
                  TerraFormat.dimensionsMm(
                    item.tile.widthMm,
                    item.tile.heightMm,
                  ),
                ),
                style: pw.TextStyle(fontSize: 8.5, color: _ink),
              ),
              pw.Text(
                '${item.tile.finish.label} | ${item.tile.coverageSqFtPerBox.toStringAsFixed(2)} sq.ft/bx',
                style: pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ],
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Text(
            '${money(rate)}\n/sq.ft',
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(font: baseRegular, fontSize: 8.5, color: _ink),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                '${item.boxes} ${item.boxes == 1 ? 'box' : 'boxes'}',
                style: pw.TextStyle(font: baseBold, fontSize: 9, color: _ink),
              ),
              pw.Text(
                '$pcs pcs',
                style: pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ],
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                money(subtotal),
                style: pw.TextStyle(font: baseBold, fontSize: 9.5, color: _ink),
              ),
              pw.Text(
                TerraFormat.sqFt(item.totalSqFt),
                style: pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _summaryRow(
    String label,
    String value,
    pw.Font regularFont,
    pw.Font boldFont, {
    PdfColor? valueColor,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(font: regularFont, fontSize: 9.5, color: _muted),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            font: boldFont,
            fontSize: 9.5,
            color: valueColor ?? _ink,
          ),
        ),
      ],
    );
  }

  static Future<pw.Font?> _tryLoadFont(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return pw.Font.ttf(data);
    } catch (_) {
      return null;
    }
  }

  static Future<pw.ImageProvider?> _tryLoadImage(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }
}
