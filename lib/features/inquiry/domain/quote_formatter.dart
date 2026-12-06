import 'inquiry_item.dart';

/// Pure Dart formatters for sharing quotes as text or dealer CSV spreadsheets.
class QuoteFormatter {
  const QuoteFormatter._();

  static String formatTextSummary({
    required List<InquiryItem> items,
    required bool isDealer,
    required double total,
    String contactName = '',
    String phone = '',
    String notes = '',
  }) {
    final buffer = StringBuffer()
      ..writeln('JKtiles Quote Summary (${isDealer ? 'Dealer' : 'Customer'})');
    if (contactName.trim().isNotEmpty) {
      buffer.writeln('Contact: ${contactName.trim()}');
    }
    if (phone.trim().isNotEmpty) {
      buffer.writeln('Phone: ${phone.trim()}');
    }
    buffer.writeln('---');
    for (final item in items) {
      final rate = item.tile.priceForRole(isDealer: isDealer);
      final subtotal = item.estimatedCost(isDealer: isDealer);
      buffer.writeln(
        '- ${item.tile.name} (${item.tile.sku}, ${item.tile.sizeLabel}): '
        '${item.boxes} boxes (${item.totalSqFt.toStringAsFixed(1)} sq.ft @ '
        '₹${rate.toStringAsFixed(0)}/sq.ft) = ₹${subtotal.toStringAsFixed(0)}',
      );
    }
    buffer.writeln('---');
    buffer.writeln('Estimated Total: ₹${total.toStringAsFixed(0)}');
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
          _csvEscape(item.tile.sizeLabel),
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
