import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../catalog/domain/tile_product.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../../catalog/presentation/widgets/tile_swatch_preview.dart';
import '../domain/inquiry_item.dart';
import '../domain/quote_formatter.dart';
import '../domain/quote_pdf_generator.dart';
import 'inquiry_providers.dart';

/// Unified record for saved submitted/preview inquiries.
class _SavedQuoteEntry {
  const _SavedQuoteEntry({
    required this.id,
    required this.code,
    required this.contactName,
    required this.phone,
    required this.site,
    required this.notes,
    required this.role,
    required this.items,
    required this.discountPercent,
    required this.gstPercent,
    required this.createdAt,
    required this.statusLabel,
  });

  final String id;
  final String code;
  final String contactName;
  final String phone;
  final String site;
  final String notes;
  final UserRole role;
  final List<InquiryItem> items;
  final int discountPercent;
  final int gstPercent;
  final DateTime createdAt;
  final String statusLabel;

  int get totalBoxes => items.fold(0, (sum, item) => sum + item.boxes);

  double totalAmount() {
    final subtotal = items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );
    return InquiryTaxDiscountState(
      discountPercent: discountPercent,
      gstPercent: gstPercent,
    ).grandTotal(subtotal);
  }
}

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

  bool _isSubmitting = false;
  bool _didPrefillUser = false;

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

  String _combinedNotes({required InquiryTaxDiscountState taxState}) {
    final site = _siteController.text.trim();
    final notes = _notesController.text.trim();
    final taxNote =
        (taxState.discountPercent > 0 || taxState.gstPercent > 0)
            ? 'Discount ${taxState.discountPercent}%, GST ${taxState.gstPercent}%'
            : '';
    return [
      if (site.isNotEmpty) 'Site: $site',
      if (taxNote.isNotEmpty) taxNote,
      if (notes.isNotEmpty) notes,
    ].join('\n');
  }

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

  Future<void> _openCatalogPicker(BuildContext context) async {
    final tiles = ref.read(catalogTilesProvider).value ?? const <TileProduct>[];
    if (tiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No catalog tiles available yet.')),
      );
      return;
    }

    final chosen = await showModalBottomSheet<TileProduct>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => _CatalogTilePickerSheet(tiles: tiles),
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

  Future<void> _handleSaveQuote(BuildContext context) async {
    if (_isSubmitting) return;

    if (_nameController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Please enter customer name and phone number.'),
          ),
        );
      return;
    }

    final taxState = ref.read(inquiryTaxDiscountProvider);
    setState(() => _isSubmitting = true);
    try {
      final saved = await ref.read(inquiryHistoryProvider.notifier).submit(
            contactName: _nameController.text,
            phone: _phoneController.text,
            notes: _combinedNotes(taxState: taxState),
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                isFirebaseAvailable
                    ? 'Quote saved & submitted (${saved.id})'
                    : 'Quote saved (${_submissionCode(saved)})',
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

  void _loadSavedEntry(_SavedQuoteEntry entry) {
    ref.read(inquiryItemsProvider.notifier).replaceAll(entry.items);
    ref.read(inquiryTaxDiscountProvider.notifier)
      ..setDiscount(entry.discountPercent)
      ..setGst(entry.gstPercent);
    _nameController.text = entry.contactName;
    if (entry.phone.isNotEmpty) {
      _phoneController.text = entry.phone;
    }
    _siteController.text = entry.site;
    _notesController.text = entry.notes;
    setState(() {});

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Loaded ${entry.code} into active quote')),
      );
  }

  void _shareSavedEntry(BuildContext context, _SavedQuoteEntry entry) {
    final total = entry.totalAmount();
    final noteLines = [
      if (entry.site.trim().isNotEmpty) 'Site: ${entry.site.trim()}',
      if (entry.notes.trim().isNotEmpty) entry.notes.trim(),
    ].join('\n');

    final summaryText = QuoteFormatter.formatTextSummary(
      items: entry.items,
      total: total,
      contactName: entry.contactName,
      phone: entry.phone,
      notes: noteLines,
      discountPercent: entry.discountPercent,
      gstPercent: entry.gstPercent,
    );
    final csvText = QuoteFormatter.formatCsv(items: entry.items);
    _showQuotePreview(
      context,
      quoteCode: entry.code,
      items: entry.items,
      contactName: entry.contactName,
      phone: entry.phone,
      site: entry.site,
      notes: entry.notes,
      discountPercent: entry.discountPercent,
      gstPercent: entry.gstPercent,
      statusLabel: entry.statusLabel,
      createdAt: entry.createdAt,
      summaryText: summaryText,
      csvText: csvText,
    );
  }

  void _deleteSavedEntry(BuildContext context, _SavedQuoteEntry entry) {
    if (!isFirebaseAvailable) {
      ref.read(inquiryHistoryProvider.notifier).removePreviewEntry(entry.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Removed ${entry.code}')));
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Submitted cloud quotes are archived permanently.',
          ),
        ),
      );
  }

  void _showQuotePreview(
    BuildContext context, {
    required String quoteCode,
    required List<InquiryItem> items,
    required String contactName,
    required String phone,
    required String site,
    required String notes,
    required int discountPercent,
    required int gstPercent,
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
      site: site,
      notes: notes,
      discountPercent: discountPercent,
      gstPercent: gstPercent,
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
                            : () => _sharePdfDocument(
                                  sheetContext,
                                  context,
                                  pdfBytes: pdfBytes,
                                  fileName: fileName,
                                ),
                        icon: !ready && snapshot.connectionState == ConnectionState.waiting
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
                            : () => _printPdfDocument(
                                  sheetContext,
                                  context,
                                  pdfBytes: pdfBytes,
                                  fileName: fileName,
                                ),
                        icon: const Icon(Icons.print_outlined, size: 18),
                        label: const Text('Preview / Print PDF'),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppConstants.gutterSm),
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
                    child: OutlinedButton.icon(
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

  Future<void> _sharePdfDocument(
    BuildContext sheetContext,
    BuildContext hostContext, {
    required Uint8List pdfBytes,
    required String fileName,
  }) async {
    final messenger = ScaffoldMessenger.of(hostContext);
    Navigator.of(sheetContext).pop();
    try {
      await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not open PDF share sheet on this device.'),
          ),
        );
    }
  }

  Future<void> _printPdfDocument(
    BuildContext sheetContext,
    BuildContext hostContext, {
    required Uint8List pdfBytes,
    required String fileName,
  }) async {
    final messenger = ScaffoldMessenger.of(hostContext);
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
            content: Text('Could not open PDF print preview on this device.'),
          ),
        );
    }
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

  List<_SavedQuoteEntry> _buildSavedEntries(
    List<InquirySubmission> history,
  ) {
    final entries = <_SavedQuoteEntry>[
      for (final s in history)
        _SavedQuoteEntry(
          id: s.id,
          code: _submissionCode(s),
          contactName: s.contactName,
          phone: s.phone,
          site: '',
          notes: s.notes,
          role: s.role,
          items: s.items,
          discountPercent: 0,
          gstPercent: 0,
          createdAt: s.createdAt,
          statusLabel: s.status == 'Submitted' ? 'Approved' : s.status,
        ),
    ];

    entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final items = ref.watch(inquiryItemsProvider);
    final totalBoxes = ref.watch(inquiryTotalBoxesProvider);
    final subtotal = ref.watch(inquiryEstimatedTotalProvider);
    final taxState = ref.watch(inquiryTaxDiscountProvider);
    final user = ref.watch(authControllerProvider);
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
    final discountAmt = taxState.discountAmount(subtotal);
    final gstAmt = taxState.gstAmount(subtotal);
    final grandTotal = taxState.grandTotal(subtotal);

    final savedEntries = _buildSavedEntries(history);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: const Text('Quote & Inquiry'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppConstants.gutterXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CustomerDetailsCard(
                    nameController: _nameController,
                    phoneController: _phoneController,
                    siteController: _siteController,
                    notesController: _notesController,
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  _LineItemsHeader(
                    itemCount: items.length,
                    onAddTile: () => _openCatalogPicker(context),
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
                    _DiscountTaxCard(
                      taxState: taxState,
                      onSelectDiscount: (pct) => ref
                          .read(inquiryTaxDiscountProvider.notifier)
                          .setDiscount(pct),
                      onSelectGst: (pct) => ref
                          .read(inquiryTaxDiscountProvider.notifier)
                          .setGst(pct),
                    ),
                    const SizedBox(height: AppConstants.gutterLg),
                    _GrandTotalSummaryCard(
                      totalBoxes: totalBoxes,
                      totalSqFt: totalSqFt,
                      subtotal: subtotal,
                      discountPercent: taxState.discountPercent,
                      discountAmount: discountAmt,
                      gstPercent: taxState.gstPercent,
                      gstAmount: gstAmt,
                      grandTotal: grandTotal,
                      isSubmitting: _isSubmitting,
                      onShareQuote: () {
                        final text = QuoteFormatter.formatTextSummary(
                          items: items,
                          total: grandTotal,
                          contactName: _nameController.text,
                          phone: _phoneController.text,
                          notes: _combinedNotes(taxState: taxState),
                          discountPercent: taxState.discountPercent,
                          gstPercent: taxState.gstPercent,
                        );
                        final csv = QuoteFormatter.formatCsv(items: items);
                        final now = DateTime.now();
                        _showQuotePreview(
                          context,
                          quoteCode: 'QT-${now.year}-EST',
                          items: items,
                          contactName: _nameController.text,
                          phone: _phoneController.text,
                          site: _siteController.text,
                          notes: _notesController.text,
                          discountPercent: taxState.discountPercent,
                          gstPercent: taxState.gstPercent,
                          statusLabel: 'Estimate',
                          createdAt: now,
                          summaryText: text,
                          csvText: csv,
                        );
                      },
                      onSaveQuote: () => _handleSaveQuote(context),
                    ),
                  ],
                  if (savedEntries.isNotEmpty) ...[
                    const SizedBox(height: AppConstants.sectionGap),
                    Text(
                      'Saved Quotes (${savedEntries.length})',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppConstants.gutterMd),
                    for (var i = 0; i < savedEntries.length; i++) ...[
                      if (i > 0)
                        const SizedBox(height: AppConstants.gutterMd),
                      _SavedQuoteCard(
                        entry: savedEntries[i],
                        formattedDate:
                            _formatShortDate(savedEntries[i].createdAt),
                        onLoad: () => _loadSavedEntry(savedEntries[i]),
                        onShare: () =>
                            _shareSavedEntry(context, savedEntries[i]),
                        onDelete: () =>
                            _deleteSavedEntry(context, savedEntries[i]),
                      ),
                    ],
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
    required this.siteController,
    required this.notesController,
  });

  final TextEditingController nameController;
  final TextEditingController phoneController;
  final TextEditingController siteController;
  final TextEditingController notesController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notes = notesController.text.trim();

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
            label: 'Customer / Dealer Name',
            controller: nameController,
            hintText: 'Your Name / Firm Name',
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AppConstants.gutterSm),
          LayoutBuilder(
            builder: (context, constraints) {
              final phoneField = _LabeledInputField(
                label: 'Phone / WhatsApp',
                controller: phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                isBoldNumeric: true,
              );
              final siteField = _LabeledInputField(
                label: 'Site / Project',
                controller: siteController,
                hintText: 'Project / Site',
                textInputAction: TextInputAction.next,
              );

              if (constraints.maxWidth < 290) {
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
          if (notes.isNotEmpty) ...[
            const SizedBox(height: AppConstants.gutterSm),
            _LabeledInputField(
              label: 'Delivery Notes (optional)',
              controller: notesController,
              hintText: 'Optional delivery notes',
              textInputAction: TextInputAction.done,
            ),
          ],
        ],
      ),
    );
  }
}

class _LabeledInputField extends StatelessWidget {
  const _LabeledInputField({
    required this.label,
    required this.controller,
    this.hintText,
    this.keyboardType,
    this.textInputAction,
    this.isBoldNumeric = false,
  });

  final String label;
  final TextEditingController controller;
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
            'Tap + Add Tile above to add tiles to your quote.',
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
    _rateController = TextEditingController(
      text: _fmtNum(widget.item.effectiveRatePerSqFt),
    );
  }

  @override
  void didUpdateWidget(covariant _LineItemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextRate = widget.item.effectiveRatePerSqFt;
    if (oldWidget.item.effectiveRatePerSqFt != nextRate &&
        _parse(_rateController.text) != nextRate) {
      _rateController.text = _fmtNum(nextRate);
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
                        InkWell(
                          onTap: () => notifier.removeTile(item.tile.id),
                          borderRadius: BorderRadius.circular(
                            AppConstants.radiusSm,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Text(
                              'Remove',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.tile.sku} · ${TerraFormat.inr(rate)}/sq.ft',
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

class _DiscountTaxCard extends StatelessWidget {
  const _DiscountTaxCard({
    required this.taxState,
    required this.onSelectDiscount,
    required this.onSelectGst,
  });

  final InquiryTaxDiscountState taxState;
  final ValueChanged<int> onSelectDiscount;
  final ValueChanged<int> onSelectGst;

  static const _discountOptions = [0, 5, 10, 15];
  static const _gstOptions = [0, 5, 12, 18];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Discount & Tax',
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Text(
                'Trade Discount: ',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                '${taxState.discountPercent}%',
                style: TerraTypography.tabular(
                  theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterSm),
          _PercentagePillRow(
            options: _discountOptions,
            selectedValue: taxState.discountPercent,
            onSelect: onSelectDiscount,
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Text(
                'GST Slab: ',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                '${taxState.gstPercent}%',
                style: TerraTypography.tabular(
                  theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterSm),
          _PercentagePillRow(
            options: _gstOptions,
            selectedValue: taxState.gstPercent,
            onSelect: onSelectGst,
          ),
        ],
      ),
    );
  }
}

class _PercentagePillRow extends StatelessWidget {
  const _PercentagePillRow({
    required this.options,
    required this.selectedValue,
    required this.onSelect,
  });

  final List<int> options;
  final int selectedValue;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: AppConstants.gutterSm),
          Expanded(
            child: Material(
              color: options[i] == selectedValue
                  ? colorScheme.primary
                  : colorScheme.surfaceContainerLowest,
              shape: StadiumBorder(
                side: BorderSide(
                  color: options[i] == selectedValue
                      ? colorScheme.primary
                      : colorScheme.outlineVariant,
                ),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => onSelect(options[i]),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Center(
                    child: Text(
                      '${options[i]}%',
                      style: TerraTypography.tabular(
                        theme.textTheme.labelMedium?.copyWith(
                          color: options[i] == selectedValue
                              ? colorScheme.onPrimary
                              : colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _GrandTotalSummaryCard extends StatelessWidget {
  const _GrandTotalSummaryCard({
    required this.totalBoxes,
    required this.totalSqFt,
    required this.subtotal,
    required this.discountPercent,
    required this.discountAmount,
    required this.gstPercent,
    required this.gstAmount,
    required this.grandTotal,
    required this.isSubmitting,
    required this.onShareQuote,
    required this.onSaveQuote,
  });

  final int totalBoxes;
  final double totalSqFt;
  final double subtotal;
  final int discountPercent;
  final double discountAmount;
  final int gstPercent;
  final double gstAmount;
  final double grandTotal;
  final bool isSubmitting;
  final VoidCallback onShareQuote;
  final VoidCallback onSaveQuote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.terraColors;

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
          _SummaryMetricRow(
            label: 'Total Coverage',
            value: TerraFormat.sqFt(totalSqFt),
          ),
          const SizedBox(height: AppConstants.gutterXs),
          _SummaryMetricRow(
            label: 'Tiles Subtotal',
            value: TerraFormat.inr(subtotal),
          ),
          const SizedBox(height: AppConstants.gutterXs),
          _SummaryMetricRow(
            label: 'Discount ($discountPercent%)',
            value: '-${TerraFormat.inr(discountAmount)}',
            valueColor: semantic.success,
          ),
          const SizedBox(height: AppConstants.gutterXs),
          _SummaryMetricRow(
            label: 'GST ($gstPercent%)',
            value: '+${TerraFormat.inr(gstAmount)}',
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
                    : const Icon(Icons.bookmark_added_outlined, size: 18),
                label: Text(isSubmitting ? 'Saving...' : 'Save Quote'),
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

class _SummaryMetricRow extends StatelessWidget {
  const _SummaryMetricRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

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
              color: valueColor ?? colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _SavedQuoteCard extends StatelessWidget {
  const _SavedQuoteCard({
    required this.entry,
    required this.formattedDate,
    required this.onLoad,
    required this.onShare,
    required this.onDelete,
  });

  final _SavedQuoteEntry entry;
  final String formattedDate;
  final VoidCallback onLoad;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = entry.totalAmount();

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
                      '${entry.code} · ${entry.contactName}',
                      style: theme.textTheme.titleMedium,
                    ),
                    TerraStatusPill(
                      label: entry.statusLabel,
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
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              _SmallActionPill(label: 'Load', onTap: onLoad),
              const SizedBox(width: AppConstants.gutterSm),
              _SmallActionPill(label: 'Share', onTap: onShare),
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

class _SmallActionPill extends StatelessWidget {
  const _SmallActionPill({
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

class _CatalogTilePickerSheet extends StatefulWidget {
  const _CatalogTilePickerSheet({
    required this.tiles,
  });

  final List<TileProduct> tiles;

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
                        final rate = tile.ratePerSqFt;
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
