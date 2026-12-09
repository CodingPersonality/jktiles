import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/terra_components.dart';
import '../domain/inquiry_item.dart';
import '../domain/quote_pdf_generator.dart';

/// Shared Quote Export Preview modal sheet used by Inquiry and Inquiry History.
void showQuoteExportSheet(
  BuildContext context, {
  required String quoteCode,
  required List<InquiryItem> items,
  required String contactName,
  required String phone,
  required String address,
  required String notes,
  required String statusLabel,
  required DateTime createdAt,
  required String summaryText,
  required String csvText,
}) {
  final fileName = QuotePdfGenerator.buildFileName(quoteCode);
  final pdfFuture = QuotePdfGenerator.generate(
    quoteCode: quoteCode,
    items: items,
    contactName: contactName,
    phone: phone,
    site: address,
    notes: notes,
    statusLabel: statusLabel,
    createdAt: createdAt,
  );

  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.gutterLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Quote Export Preview',
                    style: Theme.of(sheetContext).textTheme.headlineMedium,
                  ),
                ),
                const SizedBox(width: AppConstants.gutterSm),
                TerraMonoBadge(text: fileName),
              ],
            ),
            const SizedBox(height: AppConstants.gutterMd),
            TerraCard(
              tone: TerraCardTone.container,
              padding: const EdgeInsets.all(AppConstants.gutterMd),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: SingleChildScrollView(
                  child: SelectableText(
                    summaryText,
                    style: TerraTypography.monoSm(
                      sheetContext,
                      color: Theme.of(sheetContext).colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppConstants.gutterLg),
            FutureBuilder<Uint8List>(
              future: pdfFuture,
              builder: (builderContext, snapshot) {
                final pdfBytes = snapshot.data;
                final ready = pdfBytes != null && !snapshot.hasError;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: !ready
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              Navigator.of(sheetContext).pop();
                              try {
                                await Printing.sharePdf(
                                  bytes: pdfBytes,
                                  filename: fileName,
                                );
                              } catch (_) {
                                messenger
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Could not open PDF share sheet on this device.',
                                      ),
                                    ),
                                  );
                              }
                            },
                      icon: !ready &&
                              snapshot.connectionState == ConnectionState.waiting
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Theme.of(sheetContext)
                                    .colorScheme
                                    .onPrimary,
                              ),
                            )
                          : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: Text(
                        snapshot.hasError
                            ? 'PDF Generation Failed'
                            : ready
                                ? 'Share PDF'
                                : 'Preparing PDF...',
                      ),
                    ),
                    const SizedBox(height: AppConstants.gutterSm),
                    OutlinedButton.icon(
                      onPressed: !ready
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              Navigator.of(sheetContext).pop();
                              try {
                                await Printing.layoutPdf(
                                  name: fileName,
                                  onLayout: (_) async => pdfBytes,
                                );
                              } catch (_) {
                                messenger
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Could not open PDF print preview on this device.',
                                      ),
                                    ),
                                  );
                              }
                            },
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: const Text('Preview / Print PDF'),
                    ),
                    const SizedBox(height: AppConstants.gutterSm),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _copyAndClose(
                              sheetContext,
                              context,
                              text: summaryText,
                              message: 'Quote summary copied to clipboard',
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: const Text('Copy Text'),
                          ),
                        ),
                        const SizedBox(width: AppConstants.gutterSm),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _copyAndClose(
                              sheetContext,
                              context,
                              text: csvText,
                              message: 'Quote CSV copied for Excel/Sheets',
                            ),
                            icon: const Icon(
                              Icons.table_chart_outlined,
                              size: 18,
                            ),
                            label: const Text('CSV'),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _copyAndClose(
  BuildContext sheetContext,
  BuildContext hostContext, {
  required String text,
  required String message,
}) async {
  final messenger = ScaffoldMessenger.of(hostContext);
  Navigator.of(sheetContext).pop();
  try {
    await Clipboard.setData(ClipboardData(text: text));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  } catch (_) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Could not access clipboard.')),
      );
  }
}
