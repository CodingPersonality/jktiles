import '../../../core/utils/terra_format.dart';
import 'inquiry_item.dart';

/// Pure Dart formatters for sharing quotes as text or dealer CSV spreadsheets
/// following the Terra Atelier precision numbering standard.
class QuoteFormatter {
  const QuoteFormatter._();

  static String formatTextSummary({
    required List<InquiryItem> items,
    required bool isDealer,
    required double total,
    String contactName = '',
    String phone = '',
    String notes = '',
    int discountPercent = 0,
    int gstPercent = 0,
  }) {
    final buffer = StringBuffer()
      ..writeln('JK Tiles Co. Quote Summary (${isDealer ? 'Dealer' : 'Customer'})');
    if (contactName.trim().isNotEmpty) {
      buffer.writeln('Contact: ${contactName.trim()}');
    }
    if (phone.trim().isNotEmpty) {
      buffer.writeln('Phone: ${phone.trim()}');
    }
    buffer.writeln('---');
    final subtotal = items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost(isDealer: isDealer),
    );
    for (final item in items) {
      final rate = item.tile.priceForRole(isDealer: isDealer);
      final itemSubtotal = item.estimatedCost(isDealer: isDealer);
      buffer.writeln(
        '- ${item.tile.name} (${item.tile.sku}, '
        '${TerraFormat.dimensionsMm(item.tile.widthMm, item.tile.heightMm)}): '
        '${item.boxes} boxes (${TerraFormat.sqFt(item.totalSqFt)} @ '
        '${TerraFormat.inr(rate)}/sq.ft) = ${TerraFormat.inr(itemSubtotal)}',
      );
    }
    buffer.writeln('---');
    if (discountPercent > 0 || gstPercent > 0) {
      final discountAmt = subtotal * (discountPercent / 100.0);
      final afterDiscount = (subtotal - discountAmt).clamp(
        0.0,
        double.infinity,
      );
      final gstAmt = afterDiscount * (gstPercent / 100.0);
      buffer.writeln('Tiles Subtotal: ${TerraFormat.inr(subtotal)}');
      if (discountPercent > 0) {
        buffer.writeln(
          'Discount ($discountPercent%): -${TerraFormat.inr(discountAmt)}',
        );
      }
      if (gstPercent > 0) {
        buffer.writeln('GST ($gstPercent%): +${TerraFormat.inr(gstAmt)}');
      }
      buffer.writeln('Grand Total: ${TerraFormat.inr(total)}');
    } else {
      buffer.writeln('Estimated Total: ${TerraFormat.inr(total)}');
    }
    if (notes.trim().isNotEmpty) {
      buffer.writeln('Notes: ${notes.trim()}');
    }
    return buffer.toString();
  }

  static String formatCsv({
    required List<InquiryItem> items,
    required bool isDealer,
  }) {
    final buffer = StringBuffer()
      ..writeln(
        'SKU,Tile Name,Size,Finish,Boxes,SqFt Per Box,Total SqFt,Rate Per SqFt (INR),Estimated Subtotal (INR)',
      );
    for (final item in items) {
      final rate = item.tile.priceForRole(isDealer: isDealer);
      final subtotal = item.estimatedCost(isDealer: isDealer);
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
