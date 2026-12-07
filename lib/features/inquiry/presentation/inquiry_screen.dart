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
import '../../catalog/domain/tile_product.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../../catalog/presentation/widgets/tile_swatch_preview.dart';
import '../domain/inquiry_item.dart';
import '../domain/quote_formatter.dart';
import 'inquiry_providers.dart';

/// Quote Pro — Smart Estimate screen for customers and authorized dealers.
class InquiryScreen extends ConsumerStatefulWidget {
  const InquiryScreen({super.key});

  @override
  ConsumerState<InquiryScreen> createState() => _InquiryScreenState();
}

class _InquiryScreenState extends ConsumerState<InquiryScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _siteController = TextEditingController();
  final _notesController = TextEditingController();

  bool _isEditingClient = true;
  bool _isSubmitting = false;
  bool _didPrefillUser = false;

  @override
  void initState() {
    super.initState();
    for (final controller in [
      _nameController,
      _phoneController,
      _siteController,
      _notesController,
    ]) {
      controller.addListener(_onClientFieldChanged);
    }
  }

  void _onClientFieldChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _nameController,
      _phoneController,
      _siteController,
      _notesController,
    ]) {
      controller
        ..removeListener(_onClientFieldChanged)
        ..dispose();
    }
    super.dispose();
  }

  String _combinedNotes() {
    final site = _siteController.text.trim();
    final notes = _notesController.text.trim();
    return [
      if (site.isNotEmpty) 'Site: $site',
      if (notes.isNotEmpty) notes,
    ].join('\n');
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
      notes: _combinedNotes(),
    );
  }

  String _formatDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day/$month/${dt.year} $hour:$minute';
  }

  Future<void> _openCatalogPicker(BuildContext context) async {
    final tiles = ref.read(catalogTilesProvider).value ?? const <TileProduct>[];
    if (tiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No catalog tiles available yet.')),
      );
      return;
    }

    final isDealer = ref.read(authControllerProvider)?.isDealer ?? false;
    final chosen = await showModalBottomSheet<TileProduct>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => _CatalogTilePickerSheet(
        tiles: tiles,
        isDealer: isDealer,
      ),
    );

    if (chosen != null) {
      ref.read(inquiryItemsProvider.notifier).addTile(chosen);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('${chosen.name} added to quote')),
          );
      }
    }
  }

  Future<void> _handleSubmit(BuildContext context) async {
    if (_isSubmitting) return;

    if (_nameController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty) {
      setState(() => _isEditingClient = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your name and phone number.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final saved = await ref.read(inquiryHistoryProvider.notifier).submit(
            contactName: _nameController.text,
            phone: _phoneController.text,
            notes: _combinedNotes(),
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
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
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
      useRootNavigator: true,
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
                      onPressed: () => _copyQuoteAndClose(
                        sheetContext,
                        context,
                        text: csvText,
                        message: 'CSV table copied for Excel/Sheets',
                      ),
                      icon: const Icon(Icons.table_chart_outlined, size: 18),
                      label: const Text('Copy CSV'),
                    ),
                  ),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _copyQuoteAndClose(
                        sheetContext,
                        context,
                        text: summaryText,
                        message: 'Quote summary copied',
                      ),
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

  Future<void> _copyQuoteAndClose(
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

    if (!_didPrefillUser &&
        _nameController.text.isEmpty &&
        user != null &&
        user.name.isNotEmpty) {
      _didPrefillUser = true;
      final defaultName = user.name;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _nameController.text.isEmpty) {
          _nameController.text = defaultName;
        }
      });
    }

    final totalSqFt = items.fold<double>(0.0, (s, item) => s + item.totalSqFt);
    final skuLabel = items.length == 1 ? '1 SKU' : '${items.length} SKUs';

    return AdaptiveScaffold(
      title: 'Quote & Inquiry List',
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: AppConstants.gutterMd),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.gutterMd,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(AppConstants.radiusFull),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 14,
                  color: colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 4),
                Text(
                  skuLabel,
                  style: TerraTypography.tabular(
                    theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CustomerDetailsCard(
            nameController: _nameController,
            phoneController: _phoneController,
            siteController: _siteController,
            notesController: _notesController,
            isEditing: _isEditingClient,
            onToggleEdit: () {
              setState(() => _isEditingClient = !_isEditingClient);
            },
          ),
          const SizedBox(height: AppConstants.gutterLg),
          _LineItemsHeader(
            itemCount: items.length,
            onAddTile: () => _openCatalogPicker(context),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          if (items.isEmpty)
            _EmptyInquiryCard(
              onAddTile: () => _openCatalogPicker(context),
              onBrowseCatalog: () => context.go(AppConstants.catalogRoute),
            )
          else ...[
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(height: AppConstants.gutterMd),
              _LineItemCard(
                item: items[i],
                isDealer: isDealer,
              ),
            ],
            const SizedBox(height: AppConstants.gutterLg),
            _EstimateSummaryCard(
              totalBoxes: totalBoxes,
              totalSqFt: totalSqFt,
              skuCount: items.length,
              estimatedTotal: estimatedTotal,
              isDealer: isDealer,
              isSubmitting: _isSubmitting,
              onExport: () {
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
              onSubmit: () => _handleSubmit(context),
            ),
          ],
          if (history.isNotEmpty) ...[
            const SizedBox(height: AppConstants.sectionGap),
            Text(
              'HISTORY',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.primary,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              isFirebaseAvailable
                  ? 'Recent Cloud Inquiries'
                  : 'Recent Inquiries (Preview Session)',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: AppConstants.gutterMd),
            for (final submission in history) ...[
              _RecentInquiryCard(
                submission: submission,
                formattedDate: _formatDate(submission.createdAt),
                onTap: () => _showSubmissionDetails(context, submission),
              ),
              const SizedBox(height: AppConstants.gutterSm),
            ],
          ],
        ],
      ),
    );
  }
}

class _CustomerDetailsCard extends StatelessWidget {
  const _CustomerDetailsCard({
    required this.nameController,
    required this.phoneController,
    required this.siteController,
    required this.notesController,
    required this.isEditing,
    required this.onToggleEdit,
  });

  final TextEditingController nameController;
  final TextEditingController phoneController;
  final TextEditingController siteController;
  final TextEditingController notesController;
  final bool isEditing;
  final VoidCallback onToggleEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final name = nameController.text.trim();
    final phone = phoneController.text.trim();
    final site = siteController.text.trim();
    final notes = notesController.text.trim();

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CLIENT',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.primary,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Customer Details',
                      style: theme.textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Material(
                color: colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                  onTap: onToggleEdit,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 40),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppConstants.gutterMd,
                        vertical: AppConstants.gutterXs,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isEditing
                                ? Icons.check_rounded
                                : Icons.edit_outlined,
                            size: 16,
                            color: colorScheme.onSurface,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isEditing ? 'Done' : 'Edit',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          AnimatedSize(
            duration: AppMotion.surfaceEnterDuration,
            curve: AppMotion.surfaceEnterCurve,
            alignment: Alignment.topCenter,
            child: !isEditing
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppConstants.gutterMd),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(
                        AppConstants.radiusDefault,
                      ),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name.isEmpty ? 'Customer not set' : name,
                                style: theme.textTheme.titleMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppConstants.gutterSm),
                            Text(
                              phone.isEmpty ? 'No phone' : phone,
                              style: TerraTypography.tabular(
                                theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: phone.isEmpty
                                      ? colorScheme.onSurfaceVariant
                                      : colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          site.isEmpty
                              ? 'Site: Tap Edit to add site'
                              : 'Site: $site',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (notes.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Notes: $notes',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: nameController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Customer / Dealer Name',
                          hintText: 'Your Name / Firm Name',
                        ),
                      ),
                      const SizedBox(height: AppConstants.gutterSm),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final phoneField = TextField(
                            controller: phoneController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            style: TerraTypography.tabular(
                              theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Phone / WhatsApp',
                            ),
                          );
                          final siteField = TextField(
                            controller: siteController,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Site / Project',
                              hintText: 'Optional',
                            ),
                          );

                          if (constraints.maxWidth < 300) {
                            return Column(
                              children: [
                                phoneField,
                                const SizedBox(height: AppConstants.gutterSm),
                                siteField,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: phoneField),
                              const SizedBox(width: AppConstants.gutterSm),
                              Expanded(child: siteField),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: AppConstants.gutterSm),
                      TextField(
                        controller: notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Delivery Notes (optional)',
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _LineItemsHeader extends StatelessWidget {
  const _LineItemsHeader({
    required this.itemCount,
    required this.onAddTile,
  });

  final int itemCount;
  final VoidCallback onAddTile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MATERIAL',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.primary,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Line Items ($itemCount)',
                style: theme.textTheme.headlineMedium,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppConstants.gutterSm),
        FilledButton.icon(
          onPressed: onAddTile,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.gutterLg,
              vertical: AppConstants.gutterSm,
            ),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
          label: const Text('Add Tile'),
        ),
      ],
    );
  }
}

class _EmptyInquiryCard extends StatelessWidget {
  const _EmptyInquiryCard({
    required this.onAddTile,
    required this.onBrowseCatalog,
  });

  final VoidCallback onAddTile;
  final VoidCallback onBrowseCatalog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TerraCard(
      tone: TerraCardTone.container,
      padding: const EdgeInsets.all(AppConstants.gutterXl),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppConstants.radiusMd),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Icon(
              Icons.receipt_long_outlined,
              size: 28,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Text(
            'Your inquiry list is empty',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppConstants.gutterSm),
          Text(
            'Tap Add Tile above or calculate boxes for a room to build a quote list.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.gutterLg),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppConstants.gutterSm,
            runSpacing: AppConstants.gutterSm,
            children: [
              FilledButton.icon(
                onPressed: onAddTile,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: const Text('Add Tile'),
              ),
              OutlinedButton.icon(
                onPressed: onBrowseCatalog,
                icon: const Icon(Icons.grid_view_rounded, size: 18),
                label: const Text('Browse Catalog'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LineItemCard extends ConsumerWidget {
  const _LineItemCard({
    required this.item,
    required this.isDealer,
  });

  final InquiryItem item;
  final bool isDealer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final notifier = ref.read(inquiryItemsProvider.notifier);
    final rate = item.tile.priceForRole(isDealer: isDealer);
    final subtotal = item.estimatedCost(isDealer: isDealer);

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: TileSwatchPreview(
                  tile: item.tile,
                  height: 64,
                  borderRadius: AppConstants.radiusDefault,
                  showBadges: false,
                ),
              ),
              const SizedBox(width: AppConstants.gutterMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: AppConstants.gutterXs,
                            runSpacing: AppConstants.gutterXs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              TerraMonoBadge(text: item.tile.sku),
                              TerraStatusPill(
                                label: item.tile.inStock ? 'In Stock' : 'Order',
                                tone: item.tile.inStock
                                    ? TerraPillTone.success
                                    : TerraPillTone.warning,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove tile',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          onPressed: () => notifier.removeTile(item.tile.id),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.tile.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${TerraFormat.dimensionsMm(item.tile.widthMm, item.tile.heightMm)} '
                      '· ${item.tile.finish.label} '
                      '· ${TerraFormat.sqFt(item.tile.coverageSqFtPerBox)}/box '
                      '· ${TerraFormat.inr(rate)}/sq.ft',
                      style: TerraTypography.tabular(
                        theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          const Divider(height: 1),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      TerraFormat.sqFt(item.totalSqFt),
                      style: TerraTypography.tabular(
                        theme.textTheme.titleSmall,
                      ),
                    ),
                    Text(
                      '${TerraFormat.inr(subtotal)} (${isDealer ? 'Dealer' : 'MRP'})',
                      style: TerraTypography.tabular(
                        theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Container(
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Decrease boxes',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      icon: const Icon(Icons.remove_rounded, size: 18),
                      onPressed: () =>
                          notifier.updateBoxes(item.tile.id, item.boxes - 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '${item.boxes} ${item.boxes == 1 ? 'box' : 'boxes'}',
                        style: TerraTypography.tabular(
                          theme.textTheme.titleSmall,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Increase boxes',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      onPressed: () =>
                          notifier.updateBoxes(item.tile.id, item.boxes + 1),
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
}

class _EstimateSummaryCard extends StatelessWidget {
  const _EstimateSummaryCard({
    required this.totalBoxes,
    required this.totalSqFt,
    required this.skuCount,
    required this.estimatedTotal,
    required this.isDealer,
    required this.isSubmitting,
    required this.onExport,
    required this.onSubmit,
  });

  final int totalBoxes;
  final double totalSqFt;
  final int skuCount;
  final double estimatedTotal;
  final bool isDealer;
  final bool isSubmitting;
  final VoidCallback onExport;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TerraCard(
      tone: TerraCardTone.container,
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOTAL BOXES',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$totalBoxes ${totalBoxes == 1 ? 'Box' : 'Boxes'}',
                      style: TerraTypography.tabular(
                        theme.textTheme.headlineMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      isDealer ? 'EST. DEALER TOTAL' : 'EST. PROJECT TOTAL',
                      textAlign: TextAlign.right,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      TerraFormat.inr(estimatedTotal),
                      textAlign: TextAlign.right,
                      style: TerraTypography.tabular(
                        theme.textTheme.headlineMedium?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          const Divider(height: 1),
          const SizedBox(height: AppConstants.gutterMd),
          _SummaryMetricRow(
            label: 'Combined Coverage',
            value:
                '${TerraFormat.sqFt(totalSqFt)} ($skuCount ${skuCount == 1 ? 'SKU' : 'SKUs'})',
          ),
          const SizedBox(height: AppConstants.gutterXs),
          _SummaryMetricRow(
            label: 'Pricing Tier',
            value: isDealer ? 'Authorized Dealer' : 'Retail MRP',
          ),
          const SizedBox(height: AppConstants.gutterLg),
          LayoutBuilder(
            builder: (context, constraints) {
              final exportBtn = OutlinedButton.icon(
                onPressed: onExport,
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: const Text('Export Quote'),
              );
              final submitBtn = FilledButton.icon(
                onPressed: isSubmitting ? null : onSubmit,
                icon: isSubmitting
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.onPrimary,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
                label: Text(isSubmitting ? 'Submitting...' : 'Submit Inquiry'),
              );

              if (constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    exportBtn,
                    const SizedBox(height: AppConstants.gutterSm),
                    submitBtn,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: exportBtn),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(child: submitBtn),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SummaryMetricRow extends StatelessWidget {
  const _SummaryMetricRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: AppConstants.gutterSm),
        Text(
          value,
          textAlign: TextAlign.right,
          style: TerraTypography.tabular(
            theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _RecentInquiryCard extends StatelessWidget {
  const _RecentInquiryCard({
    required this.submission,
    required this.formattedDate,
    required this.onTap,
  });

  final InquirySubmission submission;
  final String formattedDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterMd),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppConstants.radiusFull),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Icon(
              submission.role == UserRole.dealer
                  ? Icons.storefront_rounded
                  : Icons.person_outline_rounded,
              size: 20,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppConstants.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${submission.contactName} • ${submission.totalBoxes} boxes',
                  style: theme.textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '$formattedDate • ${submission.phone}',
                  style: TerraTypography.tabular(
                    theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppConstants.gutterSm),
          TerraStatusPill(
            label: submission.status,
            tone: TerraPillTone.success,
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _CatalogTilePickerSheet extends StatefulWidget {
  const _CatalogTilePickerSheet({
    required this.tiles,
    required this.isDealer,
  });

  final List<TileProduct> tiles;
  final bool isDealer;

  @override
  State<_CatalogTilePickerSheet> createState() =>
      _CatalogTilePickerSheetState();
}

class _CatalogTilePickerSheetState extends State<_CatalogTilePickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final lower = _query.trim().toLowerCase();
    final filtered = lower.isEmpty
        ? widget.tiles
        : widget.tiles
              .where(
                (t) =>
                    t.name.toLowerCase().contains(lower) ||
                    t.sku.toLowerCase().contains(lower) ||
                    t.colorName.toLowerCase().contains(lower),
              )
              .toList();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.gutterLg,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add Tile to Quote',
                      style: theme.textTheme.headlineMedium,
                    ),
                  ),
                  Text(
                    'Scroll for all ${filtered.length}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppConstants.gutterSm),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.gutterLg,
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  hintText: 'Search tile name, SKU, or color...',
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                ),
              ),
            ),
            const SizedBox(height: AppConstants.gutterSm),
            Flexible(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppConstants.gutterXl),
                      child: Text(
                        'No matching tiles found.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(AppConstants.gutterLg),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final tile = filtered[index];
                        final rate = tile.priceForRole(isDealer: widget.isDealer);
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: SizedBox(
                            width: 48,
                            height: 48,
                            child: TileSwatchPreview(
                              tile: tile,
                              height: 48,
                              borderRadius: AppConstants.radiusSm,
                              showBadges: false,
                            ),
                          ),
                          title: Text(
                            tile.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${tile.sku} · ${TerraFormat.sqFt(tile.coverageSqFtPerBox)}/box · ${TerraFormat.inr(rate)}/sq.ft',
                            style: TerraTypography.tabular(
                              theme.textTheme.bodySmall,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: TerraStatusPill(
                            label: tile.inStock ? 'In Stock' : 'Order',
                            tone: tile.inStock
                                ? TerraPillTone.success
                                : TerraPillTone.warning,
                          ),
                          onTap: () => Navigator.of(context).pop(tile),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
