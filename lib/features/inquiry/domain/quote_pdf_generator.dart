import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/terra_format.dart';
import '../../catalog/data/tile_media_service.dart';
import 'inquiry_item.dart';

/// Generates the JK Trading Co. architectural A4 Quotation PDF with dynamic
/// client details, 8-column materials table with product image, CGST/SGST split, and UPI QR.
class QuotePdfGenerator {
  const QuotePdfGenerator._();

  static const _companyName = 'JK Trading Co.';
  static const _companyAddress =
      'survey no-441, 10, Raghavendra Nagar, Ramamurthy Nagar, Bengaluru, Karnataka 560016';
  static const _companyPhone = '9620052112';
  static const _companyEmail = 'jk_tradingco@rediffmail.com';

  static const _bankAccountName = 'JK TRADING CO.';
  static const _bankName = 'HDFC Bank';
  static const _bankBranch = 'C C, Kalyan Nagar';
  static const _bankAccountNo = '50200003530723';
  static const _bankIfsc = 'HDFC0000353';
  static const _upiId = '9886066770-6@ybl';

  static const _outerCanvasBg = PdfColor.fromInt(0xFFF3ECE4);
  static const _headerBg = PdfColor.fromInt(0xFFFAF6F1);
  static const _lowCard = PdfColor.fromInt(0xFFFAF6F1);
  static const _whiteBg = PdfColor.fromInt(0xFFFFFFFF);
  static const _primary = PdfColor.fromInt(0xFF604630);
  static const _secondary = PdfColor.fromInt(0xFF6A5C50);
  static const _secondaryContainer = PdfColor.fromInt(0xFFF0DCCD);
  static const _onSecondaryContainer = PdfColor.fromInt(0xFF4F4237);
  static const _ink = PdfColor.fromInt(0xFF1E1B19);
  static const _muted = PdfColor.fromInt(0xFF4F453D);
  static const _border = PdfColor.fromInt(0xFFDDD3C8);
  static const _tableBorder = PdfColor.fromInt(0xFFB7ADA3);
  static const _warningContainer = PdfColor.fromInt(0xFFFAEBCD);
  static const _warningBorder = PdfColor.fromInt(0xFF8C5A1E);
  static const _warningInk = PdfColor.fromInt(0xFF59360B);

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const _phoneSvg =
      '<svg viewBox="0 0 24 24"><path fill="#604630" d="M6.62 10.79a15.05 15.05 0 0 0 6.59 6.59l2.2-2.2a1 1 0 0 1 1.01-.24c1.12.37 2.33.57 3.58.57a1 1 0 0 1 1 1V20a1 1 0 0 1-1 1C10.61 21 3 13.39 3 4a1 1 0 0 1 1-1h3.5a1 1 0 0 1 1 1c0 1.25.2 2.46.57 3.58a1 1 0 0 1-.25 1.01l-2.2 2.2z"/></svg>';
  static const _mailSvg =
      '<svg viewBox="0 0 24 24"><path fill="#604630" d="M20 4H4a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V6a2 2 0 0 0-2-2zm0 4-8 5-8-5V6l8 5 8-5v2z"/></svg>';
  static const _locationSvg =
      '<svg viewBox="0 0 24 24"><path fill="#604630" d="M12 2C8.13 2 5 5.13 5 9c0 5.25 7 13 7 13s7-7.75 7-13c0-3.87-3.13-7-7-7zm0 9.5a2.5 2.5 0 1 1 0-5 2.5 2.5 0 0 1 0 5z"/></svg>';
  static const _bankSvg =
      '<svg viewBox="0 0 24 24"><path fill="#604630" d="M4 10v7h3v-7H4zm6 0v7h3v-7h-3zM2 22h19v-3H2v3zm14-12v7h3v-7h-3zM11.5 1 2 6v2h19V6l-9.5-5z"/></svg>';
  static const _imagePlaceholderSvg =
      '<svg viewBox="0 0 24 24"><path fill="#81756C" d="M21 19V5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2zM8.5 13.5l2.5 3.01L14.5 12l4.5 6H5l3.5-4.5z"/></svg>';

  /// Safe filename for sharing via Android/iOS native share sheets.
  static String buildFileName(String quoteCode) {
    final safe = quoteCode.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return 'JK_Trading_Co_$safe.pdf';
  }

  /// Generates valid A4 Landscape PDF bytes matching the JK Trading Co. template.
  static Future<Uint8List> generate({
    required String quoteCode,
    required List<InquiryItem> items,
    required String contactName,
    required String phone,
    String site = '',
    String notes = '',
    int discountPercent = 0,
    int gstPercent = 0,
    String statusLabel = 'Estimate',
    DateTime? createdAt,
    bool loadBundledAssets = true,
    bool isSampleQuotation = false,
    String? disclaimerText,
    Map<String, Uint8List>? resolvedImages,
    bool resolveNetworkImages = true,
  }) async {
    pw.Font? displayFont;
    pw.Font? regularFont;
    pw.Font? boldFont;
    pw.Font? monoFont;

    if (loadBundledAssets) {
      displayFont =
          await _tryLoadFont('assets/fonts/PlayfairDisplay-SemiBold.ttf');
      regularFont = await _tryLoadFont('assets/fonts/Raleway-Regular.ttf');
      boldFont = await _tryLoadFont('assets/fonts/Raleway-SemiBold.ttf');
      monoFont = await _tryLoadFont('assets/fonts/SplineSansMono-Medium.ttf');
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
          .replaceAll('—', '-')
          .replaceAll('·', '-');
    }

    final date = createdAt ?? DateTime.now();
    final dateStr =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    final dayStr = _weekdays[date.weekday - 1];

    final grossTotal = items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );
    final gstBreakdown = GstInclusiveBreakdown.fromGrossTotal(grossTotal);
    final taxableAmount = gstBreakdown.taxableAmount;
    final grandTotal = gstBreakdown.grandTotal;
    final roundedGrandTotal = grandTotal.roundToDouble();
    final halfGstLabel = gstBreakdown.halfRateLabel;
    final halfGstAmt = gstBreakdown.cgst;

    final upiUri =
        'upi://pay?pa=${Uri.encodeComponent(_upiId)}'
        '&pn=${Uri.encodeComponent('J K TRADING CO')}'
        '&am=${roundedGrandTotal.toStringAsFixed(2)}'
        '&cu=INR'
        '&tn=${Uri.encodeComponent('JK Trading Co. Quote Payment')}';

    final displayCustomer = contactName.trim().isEmpty
        ? 'WALK-IN CUSTOMER'
        : contactName.trim().toUpperCase();
    final displayPhone =
        phone.trim().isEmpty ? 'Not provided' : phone.trim();
    final displayAddress = _resolveCustomerAddress(site: site, notes: notes);

    final resolvedItemImages = await _resolvePdfImages(
      items,
      providedImages: resolvedImages,
      resolveNetworkImages: resolveNetworkImages,
    );

    final itemChunks = <({int startIndex, List<InquiryItem> rows})>[];
    if (items.isEmpty) {
      itemChunks.add((startIndex: 0, rows: const []));
    } else {
      const firstPageMaxRows = 5;
      const nextPageMaxRows = 8;
      var cursor = 0;
      while (cursor < items.length) {
        final limit = cursor == 0 ? firstPageMaxRows : nextPageMaxRows;
        final end = (cursor + limit).clamp(0, items.length);
        itemChunks.add((startIndex: cursor, rows: items.sublist(cursor, end)));
        cursor = end;
      }
    }

    final effectiveStatus =
        isSampleQuotation && statusLabel == 'Estimate'
            ? 'Sample Quotation'
            : statusLabel;
    final effectiveDisclaimer = (disclaimerText?.trim().isNotEmpty == true)
        ? disclaimerText!.trim()
        : 'Disclaimer: This is a sample quotation, not a final quotation. Quantities and pricing are indicative estimates only.';

    final doc = pw.Document(
      title: isSampleQuotation
          ? 'Sample Quotation - $_companyName ($quoteCode)'
          : 'Quotation - $_companyName ($quoteCode)',
      author: _companyName,
    );

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.fromLTRB(16, 16, 16, 16),
          theme: pw.ThemeData.withFont(
            base: baseRegular,
            bold: baseBold,
          ),
          buildBackground: (context) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Container(
              color: _outerCanvasBg,
              padding: const pw.EdgeInsets.all(14),
              child: pw.Container(
                decoration: pw.BoxDecoration(
                  color: _whiteBg,
                  borderRadius: pw.BorderRadius.circular(10),
                  border: pw.Border.all(color: _border, width: 0.9),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 1),
                      child: pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Container(height: 5, color: _primary),
                          ),
                          pw.Expanded(
                            child: pw.Container(height: 5, color: _secondary),
                          ),
                          pw.Expanded(
                            child: pw.Container(height: 5, color: _primary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        header: (context) => context.pageNumber == 1
            ? _buildHeaderBand(
                headingFont: headingFont,
                baseRegular: baseRegular,
                baseBold: baseBold,
                dateStr: dateStr,
                dayStr: dayStr,
              )
            : pw.SizedBox(height: 12),
        footer: (context) => _buildFooterBand(
          quoteCode: quoteCode,
          statusLabel: effectiveStatus,
          pageNumber: context.pageNumber,
          pagesCount: context.pagesCount,
          baseRegular: baseRegular,
          cleanText: cleanText,
        ),
        build: (context) => [
          if (isSampleQuotation)
            pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: pw.BoxDecoration(
                      color: _warningContainer,
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: _warningBorder, width: 0.8),
                    ),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: pw.BoxDecoration(
                            color: _warningBorder,
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Text(
                            'SAMPLE QUOTATION',
                            style: pw.TextStyle(
                              font: baseBold,
                              fontSize: 7.5,
                              color: _whiteBg,
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 8),
                        pw.Expanded(
                          child: pw.Text(
                            cleanText(effectiveDisclaimer),
                            style: pw.TextStyle(
                              font: baseBold,
                              fontSize: 8.5,
                              color: _warningInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ),
          // Customer Name & Customer Address Strip
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 20),
            child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 15,
                      child: pw.Container(
                        constraints: const pw.BoxConstraints(minHeight: 54),
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: pw.BoxDecoration(
                          color: _lowCard,
                          borderRadius: pw.BorderRadius.circular(8),
                          border: pw.Border.all(color: _border),
                        ),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            pw.Expanded(
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                mainAxisSize: pw.MainAxisSize.min,
                                children: [
                                  pw.Text(
                                    'CUSTOMER NAME',
                                    style: pw.TextStyle(
                                      font: baseBold,
                                      fontSize: 7.5,
                                      color: _muted,
                                    ),
                                  ),
                                  pw.SizedBox(height: 3),
                                  pw.Text(
                                    displayCustomer,
                                    style: pw.TextStyle(
                                      font: baseBold,
                                      fontSize: 13,
                                      color: _ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            pw.SizedBox(width: 8),
                            // Note: Keep borderRadius <= height/2 in `pdf` package
                            // so Bezier corners never overshoot across the page.
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: pw.BoxDecoration(
                                color: _secondaryContainer,
                                borderRadius: pw.BorderRadius.circular(9),
                              ),
                              child: pw.Row(
                                mainAxisSize: pw.MainAxisSize.min,
                                children: [
                                  pw.SvgImage(
                                    svg: _phoneSvg,
                                    width: 10,
                                    height: 10,
                                  ),
                                  pw.SizedBox(width: 5),
                                  pw.Text(
                                    'Phone: $displayPhone',
                                    style: pw.TextStyle(
                                      font: baseBold,
                                      fontSize: 9.5,
                                      color: _onSecondaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Expanded(
                      flex: 10,
                      child: pw.Container(
                        constraints: const pw.BoxConstraints(minHeight: 54),
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: pw.BoxDecoration(
                          color: _lowCard,
                          borderRadius: pw.BorderRadius.circular(8),
                          border: pw.Border.all(color: _border),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            pw.Text(
                              'CUSTOMER ADDRESS:',
                              style: pw.TextStyle(
                                font: baseBold,
                                fontSize: 7.5,
                                color: _muted,
                              ),
                            ),
                            pw.SizedBox(height: 4),
                            pw.Row(
                              crossAxisAlignment: pw.CrossAxisAlignment.center,
                              children: [
                                pw.SvgImage(
                                  svg: _locationSvg,
                                  width: 11,
                                  height: 11,
                                ),
                                pw.SizedBox(width: 4),
                                pw.Expanded(
                                  child: pw.Text(
                                    displayAddress,
                                    style: pw.TextStyle(
                                      font: baseBold,
                                      fontSize: 10,
                                      color: _ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
          ),
          pw.SizedBox(height: 14),

          // Materials Section Title
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 20),
            child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Materials',
                      style: pw.TextStyle(
                        font: headingFont,
                        fontSize: 16,
                        color: _ink,
                      ),
                    ),
                    pw.Text(
                      '${items.length} ${items.length == 1 ? 'LINE ITEM' : 'LINE ITEMS'}',
                      style: pw.TextStyle(
                        font: baseBold,
                        fontSize: 8,
                        color: _muted,
                      ),
                    ),
                  ],
                ),
          ),
          pw.SizedBox(height: 6),

          // 7-Column Materials Schedule Table (chunked so rounded sheet borders work cleanly across 1 or more pages)
          for (var c = 0; c < itemChunks.length; c++) ...[
            if (c > 0) pw.SizedBox(height: 10),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 20),
              child: pw.Container(
                decoration: pw.BoxDecoration(
                  color: _whiteBg,
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: _tableBorder, width: 0.8),
                ),
                child: pw.Table(
                  border: pw.TableBorder(
                    horizontalInside:
                        pw.BorderSide(color: _border, width: 0.7),
                    verticalInside:
                        pw.BorderSide(color: _border, width: 0.6),
                  ),
                  columnWidths: const {
                    0: pw.FlexColumnWidth(0.55),
                    1: pw.FlexColumnWidth(0.85),
                    2: pw.FlexColumnWidth(2.35),
                    3: pw.FlexColumnWidth(1.15),
                    4: pw.FlexColumnWidth(1.05),
                    5: pw.FlexColumnWidth(1.30),
                    6: pw.FlexColumnWidth(0.95),
                    7: pw.FlexColumnWidth(1.25),
                  },
                  children: [
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(color: _primary),
                      children: [
                        _headerCell(
                          'S.No.',
                          baseBold,
                          align: pw.TextAlign.center,
                        ),
                        _headerCell(
                          'Image',
                          baseBold,
                          align: pw.TextAlign.center,
                        ),
                        _headerCell('Tile & SKU', baseBold),
                        _headerCell('Size', baseBold),
                        _headerCell(
                          'Rate (sq.ft)',
                          baseBold,
                          align: pw.TextAlign.right,
                        ),
                        _headerCell(
                          'Total Square Feet',
                          baseBold,
                          align: pw.TextAlign.right,
                        ),
                        _headerCell(
                          'Qty',
                          baseBold,
                          align: pw.TextAlign.right,
                        ),
                        _headerCell(
                          'Amount',
                          baseBold,
                          align: pw.TextAlign.right,
                        ),
                      ],
                    ),
                    for (var i = 0; i < itemChunks[c].rows.length; i++)
                      _buildMaterialRow(
                        serial: itemChunks[c].startIndex + i + 1,
                        item: itemChunks[c].rows[i],
                        rowImage:
                            resolvedItemImages[itemChunks[c].startIndex + i],
                        shaded: (itemChunks[c].startIndex + i).isOdd,
                        baseRegular: baseRegular,
                        baseBold: baseBold,
                        codeFont: codeFont,
                        money: money,
                        cleanText: cleanText,
                      ),
                  ],
                ),
              ),
            ),
          ],
          pw.SizedBox(height: 14),

          // Bottom Grid: Business Bank Account + UPI QR (Left) | Summary + Grand Total (Right)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 20),
            child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 135,
                      child: pw.Container(
                        height: 164,
                        padding: const pw.EdgeInsets.all(14),
                        decoration: pw.BoxDecoration(
                          color: _lowCard,
                          borderRadius: pw.BorderRadius.circular(8),
                          border: pw.Border.all(color: _border),
                        ),
                        child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            pw.Expanded(
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                mainAxisSize: pw.MainAxisSize.min,
                                children: [
                                  pw.Row(
                                    children: [
                                      pw.SvgImage(
                                        svg: _bankSvg,
                                        width: 12,
                                        height: 12,
                                      ),
                                      pw.SizedBox(width: 5),
                                      pw.Text(
                                        'BUSINESS BANK ACCOUNT DETAILS',
                                        style: pw.TextStyle(
                                          font: baseBold,
                                          fontSize: 8.5,
                                          color: _ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                  pw.SizedBox(height: 8),
                                  _bankRow(
                                    'Account Name',
                                    _bankAccountName,
                                    baseRegular,
                                    baseBold,
                                  ),
                                  _bankRow(
                                    'Bank Name',
                                    _bankName,
                                    baseRegular,
                                    baseBold,
                                  ),
                                  _bankRow(
                                    'Branch',
                                    _bankBranch,
                                    baseRegular,
                                    baseBold,
                                  ),
                                  _bankRow(
                                    'Account No.',
                                    _bankAccountNo,
                                    baseRegular,
                                    codeFont,
                                  ),
                                  _bankRow(
                                    'IFSC Code',
                                    _bankIfsc,
                                    baseRegular,
                                    codeFont,
                                  ),
                                  _bankRow(
                                    'UPI ID',
                                    _upiId,
                                    baseRegular,
                                    codeFont,
                                    valueColor: _primary,
                                    isLast: true,
                                  ),
                                ],
                              ),
                            ),
                            pw.SizedBox(width: 12),
                            pw.Container(
                              padding: const pw.EdgeInsets.all(8),
                              decoration: pw.BoxDecoration(
                                color: _whiteBg,
                                borderRadius: pw.BorderRadius.circular(8),
                                border: pw.Border.all(color: _border),
                              ),
                              child: pw.Column(
                                mainAxisSize: pw.MainAxisSize.min,
                                children: [
                                  pw.Container(
                                    padding: const pw.EdgeInsets.all(4),
                                    decoration: pw.BoxDecoration(
                                      color: _whiteBg,
                                      borderRadius: pw.BorderRadius.circular(5),
                                      border: pw.Border.all(
                                        color: _tableBorder,
                                        width: 0.7,
                                      ),
                                    ),
                                    child: pw.BarcodeWidget(
                                      barcode: pw.Barcode.qrCode(
                                        errorCorrectLevel:
                                            pw.BarcodeQRCorrectionLevel.medium,
                                      ),
                                      data: upiUri,
                                      width: 78,
                                      height: 78,
                                      drawText: false,
                                    ),
                                  ),
                                  pw.SizedBox(height: 5),
                                  pw.Text(
                                    'SCAN & PAY (UPI)',
                                    style: pw.TextStyle(
                                      font: baseBold,
                                      fontSize: 7,
                                      color: _primary,
                                    ),
                                  ),
                                  pw.SizedBox(height: 2),
                                  pw.Text(
                                    money(roundedGrandTotal, decimals: 0),
                                    style: pw.TextStyle(
                                      font: baseBold,
                                      fontSize: 11,
                                      color: _ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Expanded(
                      flex: 100,
                      child: pw.Container(
                        height: 164,
                        decoration: pw.BoxDecoration(
                          color: _whiteBg,
                          borderRadius: pw.BorderRadius.circular(8),
                          border: pw.Border.all(color: _border),
                        ),
                        child: pw.Column(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                          children: [
                            pw.Padding(
                              padding: const pw.EdgeInsets.fromLTRB(
                                14,
                                14,
                                14,
                                14,
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                                children: [
                                  _summaryRow(
                                    'Taxable Value (Excl. GST)',
                                    money(taxableAmount),
                                    baseRegular,
                                    baseBold,
                                  ),
                                  pw.SizedBox(height: 6),
                                  pw.Text(
                                    'GST (${gstBreakdown.gstPercent}% Included)',
                                    style: pw.TextStyle(
                                      font: baseRegular,
                                      fontSize: 9.5,
                                      color: _muted,
                                    ),
                                  ),
                                  pw.SizedBox(height: 4),
                                  _summaryRow(
                                    'CGST ($halfGstLabel%)',
                                    '+${money(halfGstAmt)}',
                                    baseRegular,
                                    baseRegular,
                                    indent: 10,
                                    labelColor: _muted,
                                    valueColor: _muted,
                                    fontSize: 8.5,
                                  ),
                                  pw.SizedBox(height: 3),
                                  _summaryRow(
                                    'SGST ($halfGstLabel%)',
                                    '+${money(halfGstAmt)}',
                                    baseRegular,
                                    baseRegular,
                                    indent: 10,
                                    labelColor: _muted,
                                    valueColor: _muted,
                                    fontSize: 8.5,
                                  ),
                                ],
                              ),
                            ),
                            pw.Container(
                              color: _primary,
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: pw.Row(
                                mainAxisAlignment:
                                    pw.MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: pw.CrossAxisAlignment.center,
                                children: [
                                  pw.Text(
                                    'GRAND TOTAL',
                                    style: pw.TextStyle(
                                      font: baseBold,
                                      fontSize: 9,
                                      color: _whiteBg,
                                    ),
                                  ),
                                  pw.Text(
                                    money(roundedGrandTotal, decimals: 0),
                                    style: pw.TextStyle(
                                      font: baseBold,
                                      fontSize: 22,
                                      color: _whiteBg,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static String _resolveCustomerAddress({
    required String site,
    required String notes,
  }) {
    if (site.trim().isNotEmpty) {
      return site.trim();
    }
    for (final line in notes.split('\n')) {
      final trimmed = line.trim();
      final lower = trimmed.toLowerCase();
      if (lower.startsWith('site:') || lower.startsWith('address:')) {
        final colonIdx = trimmed.indexOf(':');
        final value = trimmed.substring(colonIdx + 1).trim();
        if (value.isNotEmpty) return value;
      }
    }
    return 'Showroom Inquiry';
  }

  static pw.Widget _buildHeaderBand({
    required pw.Font headingFont,
    required pw.Font baseRegular,
    required pw.Font baseBold,
    required String dateStr,
    required String dayStr,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.fromLTRB(0, 4, 0, 14),
      decoration: const pw.BoxDecoration(
        color: _headerBg,
        border: pw.Border(bottom: pw.BorderSide(color: _border, width: 0.8)),
      ),
      padding: const pw.EdgeInsets.fromLTRB(20, 12, 20, 14),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Center(
            // Note: Keep borderRadius <= height/2 in `pdf` package so Bezier corners never bleed.
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 4,
              ),
              decoration: pw.BoxDecoration(
                color: _primary,
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                'QUOTATION',
                style: pw.TextStyle(
                  font: headingFont,
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 2.5,
                  color: _whiteBg,
                ),
              ),
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                pw.Text(
                  _companyName,
                  style: pw.TextStyle(
                    font: headingFont,
                    fontSize: 25,
                    color: _ink,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  _companyAddress,
                  style: pw.TextStyle(
                    font: baseRegular,
                    fontSize: 9.5,
                    color: _muted,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    pw.Row(
                      mainAxisSize: pw.MainAxisSize.min,
                      children: [
                        pw.SvgImage(
                          svg: _phoneSvg,
                          width: 10,
                          height: 10,
                        ),
                        pw.SizedBox(width: 4),
                        pw.Text(
                          'Phone: $_companyPhone',
                          style: pw.TextStyle(
                            font: baseBold,
                            fontSize: 9.5,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                    pw.Row(
                      mainAxisSize: pw.MainAxisSize.min,
                      children: [
                        pw.SvgImage(
                          svg: _mailSvg,
                          width: 10,
                          height: 10,
                        ),
                        pw.SizedBox(width: 4),
                        pw.Text(
                          'Email: $_companyEmail',
                          style: pw.TextStyle(
                            font: baseBold,
                            fontSize: 9.5,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 14),
          // Date & Day Metadata Card
          pw.Container(
            width: 178,
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            decoration: pw.BoxDecoration(
              color: _whiteBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _border),
            ),
            child: pw.Column(
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'DATE',
                      style: pw.TextStyle(
                        font: baseBold,
                        fontSize: 7.5,
                        color: _muted,
                      ),
                    ),
                    pw.Text(
                      dateStr,
                      style: pw.TextStyle(
                        font: baseBold,
                        fontSize: 10.5,
                        color: _ink,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 5),
                pw.Divider(color: _border, height: 1),
                pw.SizedBox(height: 5),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'DAY',
                      style: pw.TextStyle(
                        font: baseBold,
                        fontSize: 7.5,
                        color: _muted,
                      ),
                    ),
                    pw.Text(
                      dayStr,
                      style: pw.TextStyle(
                        font: baseBold,
                        fontSize: 10.5,
                        color: _ink,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooterBand({
    required String quoteCode,
    required String statusLabel,
    required int pageNumber,
    required int pagesCount,
    required pw.Font baseRegular,
    required String Function(String) cleanText,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.fromLTRB(20, 10, 20, 6),
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(
            cleanText('Page $pageNumber of $pagesCount'),
            style: pw.TextStyle(font: baseRegular, fontSize: 8.5, color: _muted),
          ),
        ],
      ),
    );
  }

  static pw.Widget _headerCell(
    String text,
    pw.Font boldFont, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          font: boldFont,
          fontSize: 8.5,
          color: _whiteBg,
        ),
      ),
    );
  }

  static pw.TableRow _buildMaterialRow({
    required int serial,
    required InquiryItem item,
    required pw.MemoryImage? rowImage,
    required bool shaded,
    required pw.Font baseRegular,
    required pw.Font baseBold,
    required pw.Font codeFont,
    required String Function(double, {int decimals}) money,
    required String Function(String) cleanText,
  }) {
    final rate = item.effectiveRatePerSqFt;
    final subtotal = item.estimatedCost;

    return pw.TableRow(
      decoration: pw.BoxDecoration(color: shaded ? _lowCard : _whiteBg),
      verticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: pw.Text(
            '$serial',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(font: baseBold, fontSize: 9.5, color: _ink),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: pw.Center(
            child: pw.Container(
              width: 34,
              height: 34,
              decoration: pw.BoxDecoration(
                color: _lowCard,
                borderRadius: pw.BorderRadius.circular(4),
                border: pw.Border.all(color: _border, width: 0.7),
              ),
              child: rowImage != null
                  ? pw.ClipRRect(
                      horizontalRadius: 3.5,
                      verticalRadius: 3.5,
                      child: pw.Image(rowImage, fit: pw.BoxFit.cover),
                    )
                  : pw.Center(
                      child: pw.SvgImage(
                        svg: _imagePlaceholderSvg,
                        width: 14,
                        height: 14,
                      ),
                    ),
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                item.tile.name,
                style: pw.TextStyle(font: baseBold, fontSize: 10, color: _ink),
              ),
              pw.SizedBox(height: 3),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 2,
                ),
                decoration: pw.BoxDecoration(
                  color: _lowCard,
                  borderRadius: pw.BorderRadius.circular(3),
                ),
                child: pw.Text(
                  item.tile.sku,
                  style: pw.TextStyle(
                    font: codeFont,
                    fontSize: 7.5,
                    color: _muted,
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: pw.Text(
            cleanText(
              TerraFormat.dimensionsMm(item.tile.widthMm, item.tile.heightMm),
            ),
            style: pw.TextStyle(font: baseRegular, fontSize: 9, color: _ink),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: pw.Text(
            money(rate),
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(font: baseRegular, fontSize: 9, color: _ink),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: pw.Text(
            TerraFormat.sqFt(item.totalSqFt),
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(font: baseBold, fontSize: 9.5, color: _ink),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: pw.Text(
            '${item.boxes} ${item.boxes == 1 ? 'box' : 'boxes'}',
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(font: baseBold, fontSize: 9.5, color: _ink),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: pw.Text(
            money(subtotal),
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(font: baseBold, fontSize: 10, color: _ink),
          ),
        ),
      ],
    );
  }

  static pw.Widget _bankRow(
    String label,
    String value,
    pw.Font regularFont,
    pw.Font valueFont, {
    PdfColor? valueColor,
    bool isLast = false,
  }) {
    return pw.Padding(
      padding: pw.EdgeInsets.only(bottom: isLast ? 0 : 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(
            width: 78,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                font: regularFont,
                fontSize: 8.5,
                color: _muted,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                font: valueFont,
                fontSize: 8.5,
                color: valueColor ?? _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _summaryRow(
    String label,
    String value,
    pw.Font regularFont,
    pw.Font valueFont, {
    double indent = 0,
    PdfColor? labelColor,
    PdfColor? valueColor,
    double fontSize = 9.5,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Padding(
          padding: pw.EdgeInsets.only(left: indent),
          child: pw.Text(
            label,
            style: pw.TextStyle(
              font: regularFont,
              fontSize: fontSize,
              color: labelColor ?? _muted,
            ),
          ),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            font: valueFont,
            fontSize: fontSize,
            color: valueColor ?? _ink,
          ),
        ),
      ],
    );
  }

  static Future<Map<int, pw.MemoryImage?>> _resolvePdfImages(
    List<InquiryItem> items, {
    Map<String, Uint8List>? providedImages,
    bool resolveNetworkImages = true,
  }) async {
    final decodedCache = <String, pw.MemoryImage?>{};
    final resolved = <int, pw.MemoryImage?>{};

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final source = item.tile.imageUrls.isNotEmpty
          ? item.tile.imageUrls.first.trim()
          : '';
      final cacheKey = source.isNotEmpty ? source : item.tile.id;

      if (cacheKey.isNotEmpty && decodedCache.containsKey(cacheKey)) {
        resolved[i] = decodedCache[cacheKey];
        continue;
      }

      Uint8List? rawBytes = providedImages?[item.tile.id];
      if (rawBytes == null && source.isNotEmpty) {
        rawBytes = providedImages?[source];
      }

      if (rawBytes == null && source.isNotEmpty) {
        rawBytes = await TileMediaService.resolveMediaBytes(source);
        if (rawBytes == null &&
            resolveNetworkImages &&
            (source.startsWith('https://') || source.startsWith('http://'))) {
          try {
            final uri = Uri.tryParse(source);
            if (uri != null) {
              final resp = await http
                  .get(uri)
                  .timeout(const Duration(seconds: 4));
              if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
                rawBytes = resp.bodyBytes;
              }
            }
          } catch (_) {
            // Gracefully use placeholder frame when offline or unreachable.
          }
        }
      }

      pw.MemoryImage? memImg;
      if (rawBytes != null && rawBytes.isNotEmpty) {
        try {
          // Probe decode before PDF assembly so corrupt or unsupported (e.g. WebP)
          // bytes never abort `doc.save()` and instead fall back to the empty frame.
          PdfImage.file(PdfDocument(), bytes: rawBytes);
          memImg = pw.MemoryImage(rawBytes);
        } catch (_) {
          memImg = null;
        }
      }
      if (cacheKey.isNotEmpty) {
        decodedCache[cacheKey] = memImg;
      }
      resolved[i] = memImg;
    }
    return resolved;
  }

  static Future<pw.Font?> _tryLoadFont(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return pw.Font.ttf(data);
    } catch (_) {
      return null;
    }
  }
}
