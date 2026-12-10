import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/navigation_back.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../catalog/presentation/widgets/tile_swatch_preview.dart';
import '../domain/inquiry_item.dart';
import '../domain/quote_formatter.dart';
import 'inquiry_providers.dart';
import 'quote_export_sheet.dart';

/// Clean Inquiry & Quote builder with empty-by-default Customer Details,
/// inline customizable rates, History navigation, and PDF/CSV export.
class InquiryScreen extends ConsumerStatefulWidget {
  const InquiryScreen({super.key});

  @override
  ConsumerState<InquiryScreen> createState() => _InquiryScreenState();
}

class _InquiryScreenState extends ConsumerState<InquiryScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  bool _isSubmitting = false;
  AppShellNavigationController? _shellController;

  @override
  void initState() {
    super.initState();
    final customer = ref.read(inquiryCustomerProvider);
    _nameController.text = customer.name;
    _phoneController.text = customer.phone;
    _addressController.text = customer.address;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextShell = AppShellControllerScope.maybeOf(context);
    if (!identical(_shellController, nextShell)) {
      _shellController?.setBranchBackHandler(1, null);
      _shellController = nextShell;
      _shellController?.setBranchBackHandler(1, _handleBranchStepBack);
    }
  }

  @override
  void dispose() {
    _shellController?.setBranchBackHandler(1, null);
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _clearControllers() {
    _nameController.clear();
    _phoneController.clear();
    _addressController.clear();
  }

  bool _handleBranchStepBack() {
    if (!mounted) return false;
    final editingQuote = ref.read(editingInquiryProvider);
    if (editingQuote != null) {
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      ref.read(inquiryHistoryProvider.notifier).cancelEditing();
      _clearControllers();
      context.push(AppConstants.inquiryHistoryRoute);
      return true;
    }
    final returnRoute = ref.read(inquiryReturnRouteProvider);
    if (returnRoute != null && returnRoute.isNotEmpty) {
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      ref.read(inquiryReturnRouteProvider.notifier).clear();
      _shellController?.goBranchDirect(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.push(returnRoute);
        }
      });
      return true;
    }
    return false;
  }

  void _handleAppBarBack() {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    if (_handleBranchStepBack()) {
      return;
    }
    if (context.canPop()) {
      context.pop();
      return;
    }
    if (_shellController != null && _shellController!.stepBackTab()) {
      return;
    }
    context.go(AppConstants.catalogRoute);
  }

  String _combinedAddressNotes(String address) {
    final trimmed = address.trim();
    return trimmed.isEmpty ? '' : 'Address: $trimmed';
  }

  Future<void> _handleSaveQuote(BuildContext context) async {
    if (_isSubmitting) return;

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();

    if (name.isEmpty || phone.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Please enter customer name and phone number.'),
          ),
        );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final editingQuote = ref.read(editingInquiryProvider);
      if (editingQuote != null) {
        final updated = await ref
            .read(inquiryHistoryProvider.notifier)
            .saveEditedQuote(
              original: editingQuote,
              contactName: name,
              phone: phone,
              notes: _combinedAddressNotes(address),
            );
        ref.read(inquiryCustomerProvider.notifier).clear();
        _nameController.clear();
        _phoneController.clear();
        _addressController.clear();
        if (context.mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Updated quote (${updated.displayQuoteNumber})'),
              ),
            );
          context.push(AppConstants.inquiryHistoryRoute);
        }
        return;
      }

      final saved = await ref.read(inquiryHistoryProvider.notifier).submit(
            contactName: name,
            phone: phone,
            notes: _combinedAddressNotes(address),
          );
      ref.read(inquiryCustomerProvider.notifier).clear();
      _nameController.clear();
      _phoneController.clear();
      _addressController.clear();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                saved.isPendingSync
                    ? 'Offline: Saved with temporary ID ${saved.displayQuoteNumber}. It will update automatically when online.'
                    : 'Quote saved (${saved.displayQuoteNumber})',
              ),
            ),
          );
      }
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Could not save quote. Please check connection and try again.',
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final items = ref.watch(inquiryItemsProvider);
    final totalBoxes = ref.watch(inquiryTotalBoxesProvider);
    final totalAmount = ref.watch(inquiryEstimatedTotalProvider);
    final historyCount = ref.watch(inquiryHistoryProvider).length;
    final editingQuote = ref.watch(editingInquiryProvider);

    ref.listen<InquiryCustomerState>(inquiryCustomerProvider, (prev, next) {
      if (_nameController.text != next.name) {
        _nameController.text = next.name;
      }
      if (_phoneController.text != next.phone) {
        _phoneController.text = next.phone;
      }
      if (_addressController.text != next.address) {
        _addressController.text = next.address;
      }
    });

    final totalSqFt = items.fold<double>(0.0, (s, item) => s + item.totalSqFt);
    final customerNotifier = ref.read(inquiryCustomerProvider.notifier);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        leading: TerraBackButton(
          onPressedOverride: _handleAppBarBack,
        ),
        title: const Text('Quote & Inquiry'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppConstants.gutterSm),
            child: TextButton.icon(
              onPressed: () => context.push(AppConstants.inquiryHistoryRoute),
              icon: const Icon(Icons.history_rounded, size: 18),
              label: Text(
                historyCount > 0 ? 'History ($historyCount)' : 'History',
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppConstants.gutterXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (editingQuote != null) ...[
                    TerraCard(
                      tone: TerraCardTone.container,
                      padding: const EdgeInsets.all(AppConstants.gutterMd),
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_note_rounded,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: AppConstants.gutterSm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Editing ${editingQuote.displayQuoteNumber}',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  'Make your changes below and tap Update Quote.',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              ref
                                  .read(inquiryHistoryProvider.notifier)
                                  .cancelEditing();
                              _nameController.clear();
                              _phoneController.clear();
                              _addressController.clear();
                            },
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppConstants.gutterMd),
                  ],
                  _CustomerDetailsCard(
                    nameController: _nameController,
                    phoneController: _phoneController,
                    addressController: _addressController,
                    onNameChanged: customerNotifier.setName,
                    onPhoneChanged: customerNotifier.setPhone,
                    onAddressChanged: customerNotifier.setAddress,
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  _LineItemsHeader(
                    itemCount: items.length,
                    onAddTile: () {
                      ref.read(inquiryReturnRouteProvider.notifier).clear();
                      context.go(AppConstants.catalogRoute);
                    },
                  ),
                  const SizedBox(height: AppConstants.gutterMd),
                  if (items.isEmpty)
                    const _EmptyInquiryCard()
                  else ...[
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: AppConstants.gutterMd),
                      _LineItemCard(
                        key: ValueKey(items[i].tile.id),
                        item: items[i],
                      ),
                    ],
                    const SizedBox(height: AppConstants.gutterLg),
                    _GrandTotalSummaryCard(
                      totalBoxes: totalBoxes,
                      totalSqFt: totalSqFt,
                      grandTotal: totalAmount,
                      isSubmitting: _isSubmitting,
                      isEditingQuote: editingQuote != null,
                      onShareQuote: () {
                        final address = _addressController.text.trim();
                        final notes = _combinedAddressNotes(address);
                        final text = QuoteFormatter.formatTextSummary(
                          items: items,
                          total: totalAmount,
                          contactName: _nameController.text.trim(),
                          phone: _phoneController.text.trim(),
                          notes: notes,
                          quoteNumber: editingQuote?.displayQuoteNumber ?? '',
                        );
                        final csv = QuoteFormatter.formatCsv(items: items);
                        final now = DateTime.now();
                        showQuoteExportSheet(
                          context,
                          quoteCode:
                              editingQuote?.displayQuoteNumber ??
                              'QT-${now.year}-EST',
                          items: items,
                          contactName: _nameController.text.trim(),
                          phone: _phoneController.text.trim(),
                          address: address,
                          notes: notes,
                          statusLabel: editingQuote != null
                              ? 'Quotation'
                              : 'Estimate',
                          createdAt: editingQuote?.createdAt ?? now,
                          summaryText: text,
                          csvText: csv,
                        );
                      },
                      onSaveQuote: () => _handleSaveQuote(context),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomerDetailsCard extends StatelessWidget {
  const _CustomerDetailsCard({
    required this.nameController,
    required this.phoneController,
    required this.addressController,
    required this.onNameChanged,
    required this.onPhoneChanged,
    required this.onAddressChanged,
  });

  final TextEditingController nameController;
  final TextEditingController phoneController;
  final TextEditingController addressController;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<String> onPhoneChanged;
  final ValueChanged<String> onAddressChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Customer Details',
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: AppConstants.gutterMd),
          _LabeledInputField(
            label: 'Customer Name',
            controller: nameController,
            hintText: 'Enter customer name',
            textInputAction: TextInputAction.next,
            onChanged: onNameChanged,
          ),
          const SizedBox(height: AppConstants.gutterSm),
          _LabeledInputField(
            label: 'Phone Number',
            controller: phoneController,
            hintText: 'Enter phone number',
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            isBoldNumeric: true,
            onChanged: onPhoneChanged,
          ),
          const SizedBox(height: AppConstants.gutterSm),
          _LabeledInputField(
            label: 'Customer Address',
            controller: addressController,
            hintText: 'Enter customer address',
            textInputAction: TextInputAction.done,
            onChanged: onAddressChanged,
          ),
        ],
      ),
    );
  }
}

class _LabeledInputField extends StatelessWidget {
  const _LabeledInputField({
    required this.label,
    required this.controller,
    required this.onChanged,
    this.hintText,
    this.keyboardType,
    this.textInputAction,
    this.isBoldNumeric = false,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? hintText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool isBoldNumeric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onChanged: onChanged,
          style: isBoldNumeric
              ? TerraTypography.tabular(
                  theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                )
              : theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurface,
                ),
          decoration: InputDecoration(
            hintText: hintText,
            filled: true,
            fillColor: colorScheme.surfaceContainerLow,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppConstants.gutterMd,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
              borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
            ),
          ),
        ),
      ],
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

    return Row(
      children: [
        Expanded(
          child: Text(
            'Line Items ($itemCount)',
            style: theme.textTheme.headlineMedium,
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
  const _EmptyInquiryCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterXl),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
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
            'Tap + Add Tile above to browse Catalog and calculate boxes.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _LineItemCard extends ConsumerStatefulWidget {
  const _LineItemCard({
    super.key,
    required this.item,
  });

  final InquiryItem item;

  @override
  ConsumerState<_LineItemCard> createState() => _LineItemCardState();
}

class _LineItemCardState extends ConsumerState<_LineItemCard> {
  late final TextEditingController _rateController;

  @override
  void initState() {
    super.initState();
    final rate = widget.item.effectiveRatePerSqFt;
    _rateController = TextEditingController(
      text: rate > 0 ? _fmtNum(rate) : '',
    );
  }

  @override
  void didUpdateWidget(covariant _LineItemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextRate = widget.item.effectiveRatePerSqFt;
    if (oldWidget.item.effectiveRatePerSqFt != nextRate &&
        _parse(_rateController.text) != nextRate) {
      _rateController.text = nextRate > 0 ? _fmtNum(nextRate) : '';
    }
  }

  @override
  void dispose() {
    _rateController.dispose();
    super.dispose();
  }

  String _fmtNum(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return double.parse(v.toStringAsFixed(2)).toString();
  }

  double _parse(String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null || parsed.isNaN || parsed < 0) return 0.0;
    return parsed;
  }

  Future<void> _showEditLineItemDialog(BuildContext context) async {
    final item = widget.item;
    final notifier = ref.read(inquiryItemsProvider.notifier);
    final result = await showDialog<(double, double)>(
      context: context,
      builder: (_) => _EditLineItemDialog(item: item),
    );
    if (result != null && mounted) {
      notifier.updateSqFt(
        item.tile.id,
        result.$1,
        ratePerSqFt: result.$2,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final notifier = ref.read(inquiryItemsProvider.notifier);
    final item = widget.item;
    final rate = item.effectiveRatePerSqFt;
    final subtotal = item.estimatedCost;
    final pcsCount = item.boxes * item.tile.tilesPerBox;
    final roomTag = item.tile.rooms.isNotEmpty
        ? '${item.tile.rooms.first.label} · ${item.tile.category.label}'
        : item.tile.category.label;

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(
                    AppConstants.radiusDefault,
                  ),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: TileSwatchPreview(
                    tile: item.tile,
                    height: 56,
                    borderRadius: AppConstants.radiusSm,
                    showBadges: false,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.gutterMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.tile.name,
                            style: theme.textTheme.titleMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppConstants.gutterSm),
                        Tooltip(
                          message: 'Edit',
                          child: Material(
                            color: colorScheme.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(
                              AppConstants.radiusSm,
                            ),
                            child: InkWell(
                              onTap: () => _showEditLineItemDialog(context),
                              borderRadius: BorderRadius.circular(
                                AppConstants.radiusSm,
                              ),
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    AppConstants.radiusSm,
                                  ),
                                  border: Border.all(
                                    color: colorScheme.primary.withValues(
                                      alpha: 0.22,
                                    ),
                                  ),
                                ),
                                child: Icon(
                                  Icons.edit_outlined,
                                  size: 17,
                                  color: colorScheme.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppConstants.gutterSm),
                        Tooltip(
                          message: 'Remove',
                          child: Material(
                            color: colorScheme.errorContainer.withValues(
                              alpha: 0.55,
                            ),
                            borderRadius: BorderRadius.circular(
                              AppConstants.radiusSm,
                            ),
                            child: InkWell(
                              onTap: () => notifier.removeTile(item.tile.id),
                              borderRadius: BorderRadius.circular(
                                AppConstants.radiusSm,
                              ),
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    AppConstants.radiusSm,
                                  ),
                                  border: Border.all(
                                    color: colorScheme.error.withValues(
                                      alpha: 0.22,
                                    ),
                                  ),
                                ),
                                child: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 17,
                                  color: colorScheme.error,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rate > 0
                          ? '${item.tile.sku} · ${TerraFormat.inr(rate)}/sq.ft'
                          : item.tile.sku,
                      style: TerraTypography.monoSm(
                        context,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppConstants.gutterSm,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(
                          AppConstants.radiusSm,
                        ),
                      ),
                      child: Text(
                        roomTag,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Custom Rate (₹/sq.ft)',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              SizedBox(
                width: 112,
                child: TextField(
                  controller: _rateController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                  style: TerraTypography.tabular(
                    theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: colorScheme.surfaceContainerLow,
                    hintText: 'Rate',
                    prefixText: '₹ ',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (raw) =>
                      notifier.updateRate(item.tile.id, _parse(raw)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Divider(height: 1, color: colorScheme.outlineVariant),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              _CircleStepperButton(
                tooltip: 'Decrease boxes',
                icon: Icons.remove_rounded,
                onPressed: () =>
                    notifier.updateBoxes(item.tile.id, item.boxes - 1),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppConstants.gutterSm,
                ),
                child: Text(
                  '${item.boxes} ${item.boxes == 1 ? 'box' : 'boxes'}',
                  style: TerraTypography.tabular(
                    theme.textTheme.titleSmall,
                  ),
                ),
              ),
              _CircleStepperButton(
                tooltip: 'Increase boxes',
                icon: Icons.add_rounded,
                onPressed: () =>
                    notifier.updateBoxes(item.tile.id, item.boxes + 1),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      TerraFormat.inr(subtotal),
                      textAlign: TextAlign.right,
                      style: TerraTypography.tabular(
                        theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    Text(
                      '${TerraFormat.sqFt(item.totalSqFt)} ($pcsCount pcs)',
                      textAlign: TextAlign.right,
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
        ],
      ),
    );
  }
}

class _CircleStepperButton extends StatelessWidget {
  const _CircleStepperButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colorScheme.surfaceContainerLowest,
        shape: CircleBorder(
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              icon,
              size: 16,
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _GrandTotalSummaryCard extends StatelessWidget {
  const _GrandTotalSummaryCard({
    required this.totalBoxes,
    required this.totalSqFt,
    required this.grandTotal,
    required this.isSubmitting,
    required this.isEditingQuote,
    required this.onShareQuote,
    required this.onSaveQuote,
  });

  final int totalBoxes;
  final double totalSqFt;
  final double grandTotal;
  final bool isSubmitting;
  final bool isEditingQuote;
  final VoidCallback onShareQuote;
  final VoidCallback onSaveQuote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final gstBreakdown = GstInclusiveBreakdown.fromGrossTotal(grandTotal);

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
                        theme.textTheme.headlineLarge?.copyWith(
                          color: colorScheme.onSurface,
                        ),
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
                      'GRAND TOTAL',
                      textAlign: TextAlign.right,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        TerraFormat.inr(grandTotal, decimals: 0),
                        textAlign: TextAlign.right,
                        style: TerraTypography.tabular(
                          theme.textTheme.headlineLarge?.copyWith(
                            fontFamily: TerraTypography.bodyFont,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Divider(height: 1, color: colorScheme.outlineVariant),
          const SizedBox(height: AppConstants.gutterMd),
          _SummaryDetailRow(
            label: 'Total Coverage',
            value: TerraFormat.sqFt(totalSqFt),
            emphasizeValue: true,
          ),
          const SizedBox(height: AppConstants.gutterSm),
          _SummaryDetailRow(
            label: 'Taxable Amount (Excl. GST)',
            value: TerraFormat.inr(gstBreakdown.taxableAmount),
            emphasizeValue: true,
          ),
          const SizedBox(height: AppConstants.gutterSm),
          Text(
            'GST (${gstBreakdown.gstPercent}% Included)',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          _SummaryDetailRow(
            label: 'CGST (${gstBreakdown.halfRateLabel}%)',
            value: '+${TerraFormat.inr(gstBreakdown.cgst)}',
            indent: 12,
          ),
          const SizedBox(height: 2),
          _SummaryDetailRow(
            label: 'SGST (${gstBreakdown.halfRateLabel}%)',
            value: '+${TerraFormat.inr(gstBreakdown.sgst)}',
            indent: 12,
          ),
          const SizedBox(height: AppConstants.gutterLg),
          LayoutBuilder(
            builder: (context, constraints) {
              final shareBtn = OutlinedButton.icon(
                onPressed: onShareQuote,
                style: OutlinedButton.styleFrom(
                  backgroundColor: colorScheme.surfaceContainerLowest,
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                icon: const Icon(Icons.share_outlined, size: 18),
                label: const Text('Share Quote'),
              );
              final saveBtn = FilledButton.icon(
                onPressed: isSubmitting ? null : onSaveQuote,
                icon: isSubmitting
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.onPrimary,
                        ),
                      )
                    : Icon(
                        isEditingQuote
                            ? Icons.save_as_outlined
                            : Icons.bookmark_added_outlined,
                        size: 18,
                      ),
                label: Text(
                  isSubmitting
                      ? 'Saving...'
                      : (isEditingQuote ? 'Update Quote' : 'Save Quote'),
                ),
              );

              if (constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    saveBtn,
                    const SizedBox(height: AppConstants.gutterSm),
                    shareBtn,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: shareBtn),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(child: saveBtn),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SummaryDetailRow extends StatelessWidget {
  const _SummaryDetailRow({
    required this.label,
    required this.value,
    this.indent = 0,
    this.emphasizeValue = false,
  });

  final String label;
  final String value;
  final double indent;
  final bool emphasizeValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Row(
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
                fontWeight: emphasizeValue ? FontWeight.w600 : FontWeight.w500,
                color: emphasizeValue
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditLineItemDialog extends StatefulWidget {
  const _EditLineItemDialog({required this.item});

  final InquiryItem item;

  @override
  State<_EditLineItemDialog> createState() => _EditLineItemDialogState();
}

class _EditLineItemDialogState extends State<_EditLineItemDialog> {
  late final TextEditingController _sqFtController;
  late final TextEditingController _rateController;
  String? _sqFtError;

  String _fmtNum(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return double.parse(v.toStringAsFixed(2)).toString();
  }

  double _parse(String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null || parsed.isNaN || parsed < 0) return 0.0;
    return parsed;
  }

  @override
  void initState() {
    super.initState();
    _sqFtController = TextEditingController(
      text: _fmtNum(widget.item.totalSqFt),
    );
    final initialRate = widget.item.effectiveRatePerSqFt;
    _rateController = TextEditingController(
      text: initialRate > 0 ? _fmtNum(initialRate) : '',
    );
  }

  @override
  void dispose() {
    _sqFtController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tile = widget.item.tile;
    final sqFtVal = _parse(_sqFtController.text);
    final rateVal = _parse(_rateController.text);
    final estBoxes = sqFtVal > 0 && tile.coverageSqFtPerBox > 0
        ? (sqFtVal / tile.coverageSqFtPerBox).ceil().clamp(1, 100000)
        : 0;
    final estSubtotal = sqFtVal * rateVal;

    return AlertDialog(
      title: Text(
        'Edit ${tile.name}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${tile.sku} · ${TerraFormat.sqFt(tile.coverageSqFtPerBox)}/box',
              style: TerraTypography.monoSm(
                context,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppConstants.gutterMd),
            TextField(
              controller: _sqFtController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              style: TerraTypography.tabular(
                theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              decoration: InputDecoration(
                labelText: 'Square Feet (sq.ft)',
                suffixText: 'sq.ft',
                errorText: _sqFtError,
              ),
              onChanged: (_) => setState(() => _sqFtError = null),
            ),
            const SizedBox(height: AppConstants.gutterMd),
            TextField(
              controller: _rateController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              style: TerraTypography.tabular(
                theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              decoration: const InputDecoration(
                labelText: 'Rate (₹/sq.ft, Incl. GST)',
                prefixText: '₹ ',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppConstants.gutterMd),
            Container(
              padding: const EdgeInsets.all(AppConstants.gutterSm),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(
                  AppConstants.radiusDefault,
                ),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$estBoxes ${estBoxes == 1 ? 'box' : 'boxes'}',
                    style: TerraTypography.tabular(
                      theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    TerraFormat.inr(estSubtotal),
                    style: TerraTypography.tabular(
                      theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final nextSqFt = _parse(_sqFtController.text);
            if (nextSqFt <= 0) {
              setState(
                () => _sqFtError = 'Enter square feet greater than 0',
              );
              return;
            }
            Navigator.of(context).pop((nextSqFt, _parse(_rateController.text)));
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
