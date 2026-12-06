import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/inquiry_item.dart';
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
    final buffer = StringBuffer()
      ..writeln('JKtiles Inquiry (${isDealer ? 'Dealer' : 'Customer'})');
    for (final item in items) {
      buffer.writeln(
        '- ${item.tile.name} (${item.tile.sku}): ${item.boxes} boxes '
        '(${item.totalSqFt.toStringAsFixed(1)} sq.ft)',
      );
    }
    buffer.writeln('Estimated Total: ₹${total.toStringAsFixed(0)}');
    if (_notesController.text.trim().isNotEmpty) {
      buffer.writeln('Notes: ${_notesController.text.trim()}');
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.spaceLg),
                child: Column(
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 48,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    Text(
                      'Your inquiry list is empty',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppConstants.spaceSm),
                    Text(
                      'Browse the catalog or calculate boxes for a room to build a quote list.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    FilledButton.icon(
                      onPressed: () => context.go(AppConstants.catalogRoute),
                      icon: const Icon(Icons.grid_view_rounded),
                      label: const Text('Browse Catalog'),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Card(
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
            const SizedBox(height: AppConstants.spaceMd),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.colorScheme.primary),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.spaceMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total Boxes', style: theme.textTheme.bodyLarge),
                        Text(
                          '$totalBoxes boxes',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isDealer ? 'Est. Dealer Total' : 'Est. Total (MRP)',
                          style: theme.textTheme.bodyLarge,
                        ),
                        Text(
                          '₹${estimatedTotal.toStringAsFixed(0)}',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Your Name / Firm Name',
                      ),
                    ),
                    const SizedBox(height: AppConstants.spaceSm),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone / WhatsApp Number',
                      ),
                    ),
                    const SizedBox(height: AppConstants.spaceSm),
                    TextField(
                      controller: _notesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Project City / Delivery Notes (optional)',
                      ),
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final text = _formatSummary(
                                items: items,
                                isDealer: isDealer,
                                total: estimatedTotal,
                              );
                              await Clipboard.setData(
                                ClipboardData(text: text),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Inquiry summary copied'),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: const Text('Copy Summary'),
                          ),
                        ),
                        const SizedBox(width: AppConstants.spaceSm),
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
            ),
          ],
          if (history.isNotEmpty) ...[
            const SizedBox(height: AppConstants.spaceLg),
            Text(
              'Recent Inquiries (Preview Session)',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppConstants.spaceSm),
            for (final submission in history)
              Card(
                child: ListTile(
                  leading: Icon(
                    submission.role == UserRole.dealer
                        ? Icons.storefront_rounded
                        : Icons.person_outline_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text('${submission.contactName} • ${submission.totalBoxes} boxes'),
                  subtitle: Text('${submission.id} • ${submission.phone}'),
                ),
              ),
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
      padding: const EdgeInsets.all(AppConstants.spaceMd),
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
          const SizedBox(width: AppConstants.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.tile.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${item.totalSqFt.toStringAsFixed(1)} sq.ft • '
                  '₹${item.estimatedCost(isDealer: isDealer).toStringAsFixed(0)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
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
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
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
