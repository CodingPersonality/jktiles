import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/inquiry_item.dart';
import '../domain/quote_formatter.dart';
import 'inquiry_providers.dart';

/// Quote & Bulk Order Inquiry screen for customers and dealers.
class InquiryScreen extends ConsumerStatefulWidget {
  const InquiryScreen({super.key});

  @override
  ConsumerState<InquiryScreen> createState() => _InquiryScreenState();
}

class _InquiryScreenState extends ConsumerState<InquiryScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _formatSummary({
    required List<InquiryItem> items,
    required bool isDealer,
    required double total,
  }) {
    return QuoteFormatter.formatTextSummary(
      items: items,
      isDealer: isDealer,
      total: total,
      contactName: _nameController.text,
      phone: _phoneController.text,
      notes: _notesController.text,
    );
  }

  String _formatDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day/$month/${dt.year} $hour:$minute';
  }

  void _showSubmissionDetails(
    BuildContext context,
    InquirySubmission submission,
  ) {
    final isDealer = submission.role == UserRole.dealer;
    final total = submission.items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost(isDealer: isDealer),
    );
    final summaryText = QuoteFormatter.formatTextSummary(
      items: submission.items,
      isDealer: isDealer,
      total: total,
      contactName: submission.contactName,
      phone: submission.phone,
      notes: submission.notes,
    );
    final csvText = QuoteFormatter.formatCsv(
      items: submission.items,
      isDealer: isDealer,
    );
    _showQuotePreview(
      context,
      summaryText: summaryText,
      csvText: csvText,
    );
  }

  void _showQuotePreview(
    BuildContext context, {
    required String summaryText,
    required String csvText,
  }) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.gutterLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Quote Export Preview',
                style: Theme.of(sheetContext).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppConstants.gutterMd),
              TerraCard(
                tone: TerraCardTone.container,
                padding: const EdgeInsets.all(AppConstants.gutterMd),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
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
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: csvText));
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('CSV table copied for Excel/Sheets'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.table_chart_outlined, size: 18),
                      label: const Text('Copy CSV'),
                    ),
                  ),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: summaryText),
                        );
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Quote summary copied'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copy Text'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final items = ref.watch(inquiryItemsProvider);
    final totalBoxes = ref.watch(inquiryTotalBoxesProvider);
    final estimatedTotal = ref.watch(inquiryEstimatedTotalProvider);
    final user = ref.watch(authControllerProvider);
    final isDealer = user?.isDealer ?? false;
    final history = ref.watch(inquiryHistoryProvider);

    if (_nameController.text.isEmpty && user != null) {
      _nameController.text = user.name;
    }

    return AdaptiveScaffold(
      title: 'Quote & Inquiry List',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (items.isEmpty)
            TerraCard(
              tone: TerraCardTone.container,
              padding: const EdgeInsets.all(AppConstants.gutterXl),
              child: Column(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 44,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(height: AppConstants.gutterMd),
                  Text(
                    'Your inquiry list is empty',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  Text(
                    'Browse the catalog or calculate boxes for a room to build a quote list.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  FilledButton.icon(
                    onPressed: () => context.go(AppConstants.catalogRoute),
                    icon: const Icon(Icons.grid_view_rounded),
                    label: const Text('Browse Catalog'),
                  ),
                ],
              ),
            )
          else ...[
            TerraCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _InquiryItemTile(
                      item: items[i],
                      isDealer: isDealer,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppConstants.gutterLg),
            TerraCard(
              tone: TerraCardTone.container,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Total Boxes',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                      const SizedBox(width: AppConstants.gutterSm),
                      Text(
                        '$totalBoxes boxes',
                        style: TerraTypography.tabular(
                          theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          isDealer ? 'Est. Dealer Total' : 'Est. Total (MRP)',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                      const SizedBox(width: AppConstants.gutterSm),
                      Text(
                        TerraFormat.inr(estimatedTotal),
                        style: TerraTypography.tabular(
                          theme.textTheme.headlineMedium?.copyWith(
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  const Divider(height: 1),
                  const SizedBox(height: AppConstants.gutterLg),
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Your Name / Firm Name',
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone / WhatsApp Number',
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  TextField(
                    controller: _notesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Project City / Delivery Notes (optional)',
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            final text = _formatSummary(
                              items: items,
                              isDealer: isDealer,
                              total: estimatedTotal,
                            );
                            final csv = QuoteFormatter.formatCsv(
                              items: items,
                              isDealer: isDealer,
                            );
                            _showQuotePreview(
                              context,
                              summaryText: text,
                              csvText: csv,
                            );
                          },
                          icon: const Icon(Icons.ios_share_rounded, size: 18),
                          label: const Text('Export Quote'),
                        ),
                      ),
                      const SizedBox(width: AppConstants.gutterSm),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            if (_nameController.text.trim().isEmpty ||
                                _phoneController.text.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Please enter your name and phone number.',
                                  ),
                                ),
                              );
                              return;
                            }
                            try {
                              final saved = await ref
                                  .read(inquiryHistoryProvider.notifier)
                                  .submit(
                                    contactName: _nameController.text,
                                    phone: _phoneController.text,
                                    notes: _notesController.text,
                                  );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isFirebaseAvailable
                                          ? 'Inquiry submitted (${saved.id})'
                                          : 'Saved inquiry ${saved.id} (preview mode)',
                                    ),
                                  ),
                                );
                              }
                            } on AppException catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.message)),
                                );
                              }
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Could not submit inquiry. Please check connection and try again.',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.send_rounded, size: 18),
                          label: const Text('Submit Inquiry'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (history.isNotEmpty) ...[
            const SizedBox(height: AppConstants.sectionGap),
            Text(
              isFirebaseAvailable
                  ? 'Recent Cloud Inquiries'
                  : 'Recent Inquiries (Preview Session)',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: AppConstants.gutterMd),
            for (final submission in history) ...[
              TerraCard(
                padding: EdgeInsets.zero,
                onTap: () => _showSubmissionDetails(context, submission),
                child: ListTile(
                  leading: Icon(
                    submission.role == UserRole.dealer
                        ? Icons.storefront_rounded
                        : Icons.person_outline_rounded,
                    color: colorScheme.primary,
                  ),
                  title: Text(
                    '${submission.contactName} • ${submission.totalBoxes} boxes',
                  ),
                  subtitle: Text(
                    '${_formatDate(submission.createdAt)} • ${submission.phone}',
                    style: TerraTypography.tabular(theme.textTheme.bodySmall),
                  ),
                  trailing: TerraStatusPill(
                    label: submission.status,
                    tone: TerraPillTone.success,
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.gutterSm),
            ],
          ],
        ],
      ),
    );
  }
}

class _InquiryItemTile extends ConsumerWidget {
  const _InquiryItemTile({
    required this.item,
    required this.isDealer,
  });

  final InquiryItem item;
  final bool isDealer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifier = ref.read(inquiryItemsProvider.notifier);

    return Padding(
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Color(item.tile.primaryColorHex),
            child: Icon(
              Icons.grid_on_rounded,
              size: 18,
              color: Color(item.tile.veinColorHex),
            ),
          ),
          const SizedBox(width: AppConstants.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.tile.name,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${TerraFormat.sqFt(item.totalSqFt)} • '
                  '${TerraFormat.inr(item.estimatedCost(isDealer: isDealer))}',
                  style: TerraTypography.tabular(theme.textTheme.bodySmall),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Decrease boxes',
            icon: const Icon(Icons.remove_circle_outline_rounded),
            onPressed: () =>
                notifier.updateBoxes(item.tile.id, item.boxes - 1),
          ),
          Text(
            '${item.boxes}',
            style: TerraTypography.tabular(theme.textTheme.titleSmall),
          ),
          IconButton(
            tooltip: 'Increase boxes',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () =>
                notifier.updateBoxes(item.tile.id, item.boxes + 1),
          ),
        ],
      ),
    );
  }
}
