import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../catalog/domain/tile_product.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../domain/inquiry_item.dart';
import '../domain/quote_formatter.dart';
import '../domain/quote_pdf_generator.dart';
import 'inquiry_providers.dart';
import 'quote_export_sheet.dart';

/// Clean history screen listing saved quotations with direct View (PDF) & Share.
class InquiryHistoryScreen extends ConsumerStatefulWidget {
  const InquiryHistoryScreen({super.key});

  @override
  ConsumerState<InquiryHistoryScreen> createState() =>
      _InquiryHistoryScreenState();
}

class _InquiryHistoryScreenState extends ConsumerState<InquiryHistoryScreen>
    with WidgetsBindingObserver {
  bool _isSyncingNow = false;
  String? _openingPdfId;

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_syncAndRefresh);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncAndRefresh();
    }
  }

  Future<void> _syncAndRefresh() async {
    if (_isSyncingNow) return;
    setState(() => _isSyncingNow = true);
    try {
      await ref.read(inquiryHistoryProvider.notifier).refresh();
    } finally {
      if (mounted) {
        setState(() => _isSyncingNow = false);
      }
    }
  }

  String _formatShortDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = _months[dt.month - 1];
    return '$day $month';
  }

  String _extractAddress(String notes) {
    for (final line in notes.split('\n')) {
      final trimmed = line.trim();
      final lower = trimmed.toLowerCase();
      if (lower.startsWith('address:')) {
        return trimmed.substring('address:'.length).trim();
      }
      if (lower.startsWith('site:')) {
        return trimmed.substring('site:'.length).trim();
      }
    }
    return '';
  }

  List<InquiryItem> _enrichItemsWithCatalogImages(List<InquiryItem> items) {
    final catalogTiles =
        ref.read(catalogTilesProvider).value ?? const <TileProduct>[];
    if (catalogTiles.isEmpty) return items;

    final byId = {for (final t in catalogTiles) t.id: t};
    final bySku = {for (final t in catalogTiles) t.sku.toLowerCase(): t};

    return items.map((item) {
      if (item.tile.imageUrls.isNotEmpty) return item;
      final matched =
          byId[item.tile.id] ?? bySku[item.tile.sku.toLowerCase()];
      if (matched == null || matched.imageUrls.isEmpty) return item;
      return InquiryItem(
        tile: item.tile.copyWith(imageUrls: matched.imageUrls),
        boxes: item.boxes,
        customRatePerSqFt: item.customRatePerSqFt,
        customSqFt: item.customSqFt,
      );
    }).toList(growable: false);
  }

  Future<void> _viewSubmissionPdf(
    BuildContext context,
    InquirySubmission entry,
  ) async {
    if (_openingPdfId != null) return;
    setState(() => _openingPdfId = entry.id);
    final code = entry.displayQuoteNumber;
    final address = _extractAddress(entry.notes);
    final fileName = QuotePdfGenerator.buildFileName(code);
    final enrichedItems = _enrichItemsWithCatalogImages(entry.items);

    try {
      final pdfBytes = await QuotePdfGenerator.generate(
        quoteCode: code,
        items: enrichedItems,
        contactName: entry.contactName,
        phone: entry.phone,
        site: address,
        notes: entry.notes,
        statusLabel: entry.isPendingSync ? 'Pending Sync' : 'Quotation',
        createdAt: entry.createdAt,
      );
      if (!context.mounted) return;
      await Printing.layoutPdf(
        name: fileName,
        onLayout: (_) async => pdfBytes,
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Could not open PDF viewer on this device.'),
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _openingPdfId = null);
      }
    }
  }

  void _shareSubmission(BuildContext context, InquirySubmission entry) {
    final code = entry.displayQuoteNumber;
    final address = _extractAddress(entry.notes);
    final enrichedItems = _enrichItemsWithCatalogImages(entry.items);
    final total = enrichedItems.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );
    final summaryText = QuoteFormatter.formatTextSummary(
      items: enrichedItems,
      total: total,
      contactName: entry.contactName,
      phone: entry.phone,
      notes: entry.notes,
      quoteNumber: code,
    );
    final csvText = QuoteFormatter.formatCsv(items: enrichedItems);

    showQuoteExportSheet(
      context,
      quoteCode: code,
      items: enrichedItems,
      contactName: entry.contactName,
      phone: entry.phone,
      address: address,
      notes: entry.notes,
      statusLabel: entry.isPendingSync ? 'Pending Sync' : 'Quotation',
      createdAt: entry.createdAt,
      summaryText: summaryText,
      csvText: csvText,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final history = [...ref.watch(inquiryHistoryProvider)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final pendingCount = history.where((e) => e.isPendingSync).length;

    return AdaptiveScaffold(
      title: 'Inquiry History',
      actions: [
        if (pendingCount > 0)
          Padding(
            padding: const EdgeInsets.only(right: AppConstants.gutterSm),
            child: TextButton.icon(
              onPressed: _isSyncingNow ? null : _syncAndRefresh,
              icon: _isSyncingNow
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded, size: 18),
              label: Text(_isSyncingNow ? 'Syncing' : 'Sync ($pendingCount)'),
            ),
          ),
      ],
      body: history.isEmpty
          ? TerraCard(
              tone: TerraCardTone.lowest,
              padding: const EdgeInsets.all(AppConstants.gutterXl),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(
                        AppConstants.radiusMd,
                      ),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: Icon(
                      Icons.history_rounded,
                      size: 28,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterMd),
                  Text(
                    'No saved quotes yet',
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  Text(
                    'Quotes you save on the Inquiry page will appear here.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  FilledButton(
                    onPressed: () => context.go(AppConstants.inquiryRoute),
                    child: const Text('Back to Inquiry'),
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (pendingCount > 0) ...[
                  TerraCard(
                    tone: TerraCardTone.container,
                    padding: const EdgeInsets.all(AppConstants.gutterMd),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          size: 20,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: AppConstants.gutterSm),
                        Expanded(
                          child: Text(
                            '$pendingCount offline ${pendingCount == 1 ? 'quote' : 'quotes'} waiting for sequential ID sync.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        TextButton(
                          onPressed: _isSyncingNow ? null : _syncAndRefresh,
                          child: const Text('Sync Now'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterMd),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Saved Quotes (${history.length})',
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: _isSyncingNow ? null : _syncAndRefresh,
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: AppConstants.gutterMd),
                for (var i = 0; i < history.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppConstants.gutterMd),
                  _HistoryQuoteCard(
                    code: history[i].displayQuoteNumber,
                    entry: history[i],
                    formattedDate: _formatShortDate(history[i].createdAt),
                    address: _extractAddress(history[i].notes),
                    isOpeningPdf: _openingPdfId == history[i].id,
                    onViewPdf: () => _viewSubmissionPdf(context, history[i]),
                    onShare: () => _shareSubmission(context, history[i]),
                  ),
                ],
              ],
            ),
    );
  }
}

class _HistoryQuoteCard extends StatelessWidget {
  const _HistoryQuoteCard({
    required this.code,
    required this.entry,
    required this.formattedDate,
    required this.address,
    required this.isOpeningPdf,
    required this.onViewPdf,
    required this.onShare,
  });

  final String code;
  final InquirySubmission entry;
  final String formattedDate;
  final String address;
  final bool isOpeningPdf;
  final VoidCallback onViewPdf;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = entry.items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$code · ${entry.contactName}',
                      style: TerraTypography.tabular(
                        theme.textTheme.titleMedium,
                      ),
                    ),
                    if (entry.isPendingSync) ...[
                      const SizedBox(height: 4),
                      const TerraStatusPill(
                        label: 'Offline · Temp ID',
                        tone: TerraPillTone.warning,
                        icon: Icons.schedule_rounded,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Text(
                TerraFormat.inr(total, decimals: 0),
                style: TerraTypography.tabular(
                  theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$formattedDate · ${entry.totalBoxes} ${entry.totalBoxes == 1 ? 'box' : 'boxes'} · '
            '${entry.items.length} ${entry.items.length == 1 ? 'SKU' : 'SKUs'}',
            style: TerraTypography.tabular(
              theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (address.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              address,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isOpeningPdf ? null : onViewPdf,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: isOpeningPdf
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator.adaptive(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined, size: 17),
                  label: Text(isOpeningPdf ? 'Opening...' : 'View (PDF)'),
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: onShare,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.share_outlined, size: 17),
                  label: const Text('Share'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
