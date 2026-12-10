import '../../../core/utils/terra_format.dart';
import 'inquiry_item.dart';

/// Pure Dart formatters for sharing quotes as text or CSV spreadsheets
/// following the Terra Atelier precision numbering standard.
class QuoteFormatter {
  const QuoteFormatter._();

  static String formatTextSummary({
    required List<InquiryItem> items,
    required double total,
    String contactName = '',
    String phone = '',
    String notes = '',
    String quoteNumber = '',
    int discountPercent = 0,
    int gstPercent = 0,
  }) {
    final buffer = StringBuffer()..writeln('JK Trading Co. Quote Summary');
    if (quoteNumber.trim().isNotEmpty) {
      buffer.writeln('Quote ID: ${quoteNumber.trim()}');
    }
    if (contactName.trim().isNotEmpty) {
      buffer.writeln('Contact: ${contactName.trim()}');
    }
    if (phone.trim().isNotEmpty) {
      buffer.writeln('Phone: ${phone.trim()}');
    }
    buffer.writeln('---');
    for (final item in items) {
      final rate = item.effectiveRatePerSqFt;
      final itemSubtotal = item.estimatedCost;
      buffer.writeln(
        '- ${item.tile.name} (${item.tile.sku}, '
        '${TerraFormat.dimensionsMm(item.tile.widthMm, item.tile.heightMm)}): '
        '${item.boxes} boxes (${TerraFormat.sqFt(item.totalSqFt)} @ '
        '${TerraFormat.inr(rate)}/sq.ft) = ${TerraFormat.inr(itemSubtotal)}',
      );
    }
    buffer.writeln('---');
    final grossTotal = items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );
    final gst = GstInclusiveBreakdown.fromGrossTotal(grossTotal);
    buffer.writeln(
      'Taxable Amount (Excl. 18% GST): ${TerraFormat.inr(gst.taxableAmount)}',
    );
    buffer.writeln(
      'CGST (${gst.halfRateLabel}%): +${TerraFormat.inr(gst.cgst)}',
    );
    buffer.writeln(
      'SGST (${gst.halfRateLabel}%): +${TerraFormat.inr(gst.sgst)}',
    );
    buffer.writeln('Grand Total (Incl. GST): ${TerraFormat.inr(total)}');
    if (notes.trim().isNotEmpty) {
      buffer.writeln('Notes: ${notes.trim()}');
    }
    return buffer.toString();
  }

  static String formatCsv({
    required List<InquiryItem> items,
  }) {
    final buffer = StringBuffer()
      ..writeln(
        'SKU,Tile Name,Size,Finish,Boxes,SqFt Per Box,Total SqFt,Rate Per SqFt (INR),Estimated Subtotal (INR)',
      );
    for (final item in items) {
      final rate = item.effectiveRatePerSqFt;
      final subtotal = item.estimatedCost;
      buffer.writeln(
        [
          _csvEscape(item.tile.sku),
          _csvEscape(item.tile.name),
          _csvEscape(
            TerraFormat.dimensionsMm(item.tile.widthMm, item.tile.heightMm),
          ),
          _csvEscape(item.tile.finish.label),
          item.boxes,
          item.tile.coverageSqFtPerBox.toStringAsFixed(2),
          item.totalSqFt.toStringAsFixed(2),
          rate.toStringAsFixed(2),
          subtotal.toStringAsFixed(2),
        ].join(','),
      );
    }
    return buffer.toString();
  }

  static String _csvEscape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
