import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/inquiry_item.dart';
import '../domain/quote_formatter.dart';
import 'inquiry_providers.dart';
import 'quote_export_sheet.dart';

/// Dedicated screen displaying all saved quotes with Load, Share PDF, and Delete.
class InquiryHistoryScreen extends ConsumerWidget {
  const InquiryHistoryScreen({super.key});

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

  String _formatShortDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = _months[dt.month - 1];
    return '$day $month';
  }

  String _submissionCode(InquirySubmission submission) {
    final year = submission.createdAt.year;
    final digits = submission.id.replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
    final tail = digits.length >= 3
        ? digits.substring(digits.length - 3).toUpperCase()
        : digits.toUpperCase().padLeft(3, '0');
    return 'QT-$year-$tail';
  }

  String _extractAddress(String notes) {
    for (final line in notes.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.startsWith('Address:')) {
        return trimmed.substring('Address:'.length).trim();
      }
      if (trimmed.startsWith('Site:')) {
        return trimmed.substring('Site:'.length).trim();
      }
    }
    return '';
  }

  void _loadSubmission(
    BuildContext context,
    WidgetRef ref,
    InquirySubmission entry,
  ) {
    ref.read(inquiryItemsProvider.notifier).replaceAll(entry.items);
    ref.read(inquiryCustomerProvider.notifier).setAll(
          name: entry.contactName,
          phone: entry.phone,
          address: _extractAddress(entry.notes),
        );
    final code = _submissionCode(entry);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Loaded $code into Inquiry')),
      );
    context.go(AppConstants.inquiryRoute);
  }

  void _shareSubmission(BuildContext context, InquirySubmission entry) {
    final code = _submissionCode(entry);
    final address = _extractAddress(entry.notes);
    final total = entry.items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );
    final summaryText = QuoteFormatter.formatTextSummary(
      items: entry.items,
      total: total,
      contactName: entry.contactName,
      phone: entry.phone,
      notes: entry.notes,
    );
    final csvText = QuoteFormatter.formatCsv(items: entry.items);
    final status = entry.status == 'Submitted' ? 'Approved' : entry.status;

    showQuoteExportSheet(
      context,
      quoteCode: code,
      items: entry.items,
      contactName: entry.contactName,
      phone: entry.phone,
      address: address,
      notes: entry.notes,
      statusLabel: status,
      createdAt: entry.createdAt,
      summaryText: summaryText,
      csvText: csvText,
    );
  }

  void _deleteSubmission(
    BuildContext context,
    WidgetRef ref,
    InquirySubmission entry,
  ) {
    final code = _submissionCode(entry);
    if (!isFirebaseAvailable) {
      ref.read(inquiryHistoryProvider.notifier).removePreviewEntry(entry.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Removed $code')));
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Submitted cloud quotes are archived permanently.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final history = [...ref.watch(inquiryHistoryProvider)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return AdaptiveScaffold(
      title: 'Inquiry History',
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
                Text(
                  'Saved Quotes (${history.length})',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: AppConstants.gutterMd),
                for (var i = 0; i < history.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppConstants.gutterMd),
                  _HistoryQuoteCard(
                    code: _submissionCode(history[i]),
                    entry: history[i],
                    formattedDate: _formatShortDate(history[i].createdAt),
                    address: _extractAddress(history[i].notes),
                    onLoad: () => _loadSubmission(context, ref, history[i]),
                    onShare: () => _shareSubmission(context, history[i]),
                    onDelete: () =>
                        _deleteSubmission(context, ref, history[i]),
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
    required this.onLoad,
    required this.onShare,
    required this.onDelete,
  });

  final String code;
  final InquirySubmission entry;
  final String formattedDate;
  final String address;
  final VoidCallback onLoad;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = entry.items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );
    final status = entry.status == 'Submitted' ? 'Approved' : entry.status;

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
                child: Wrap(
                  spacing: AppConstants.gutterSm,
                  runSpacing: AppConstants.gutterXs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '$code · ${entry.contactName}',
                      style: theme.textTheme.titleMedium,
                    ),
                    TerraStatusPill(
                      label: status,
                      tone: TerraPillTone.success,
                    ),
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
              _ActionPill(label: 'Load', onTap: onLoad),
              const SizedBox(width: AppConstants.gutterSm),
              _ActionPill(label: 'Share', onTap: onShare),
              const Spacer(),
              InkWell(
                onTap: onDelete,
                borderRadius: BorderRadius.circular(AppConstants.radiusSm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.gutterSm,
                    vertical: 6,
                  ),
                  child: Text(
                    'Delete',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.error,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surfaceContainerLow,
      shape: StadiumBorder(
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.gutterLg,
              vertical: 6,
            ),
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
