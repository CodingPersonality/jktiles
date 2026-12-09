import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../catalog/domain/tile_product.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../../catalog/presentation/widgets/tile_swatch_preview.dart';
import '../../inquiry/domain/inquiry_item.dart';
import '../../inquiry/domain/quote_formatter.dart';
import '../../inquiry/domain/quote_pdf_generator.dart';
import '../../inquiry/presentation/inquiry_providers.dart';
import '../domain/tile_calculation.dart';
import 'calculator_providers.dart';

/// Simple single-area Tile & Box Calculator with Share Sample Quotation
/// (PDF, Preview, CSV).
class CalculatorScreen extends ConsumerStatefulWidget {
  const CalculatorScreen({super.key});

  @override
  ConsumerState<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends ConsumerState<CalculatorScreen> {
  late final TextEditingController _areaController;

  @override
  void initState() {
    super.initState();
    final initialArea = ref.read(calculatorControllerProvider).areaSqFt;
    _areaController = TextEditingController(text: _fmtNum(initialArea));
  }

  @override
  void dispose() {
    _areaController.dispose();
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

  Future<void> _pickCatalogTile(BuildContext context) async {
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
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.gutterLg,
                vertical: AppConstants.gutterXs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Select Tile',
                      style: Theme.of(sheetContext).textTheme.headlineMedium,
                    ),
                  ),
                  if (ref.read(calculatorControllerProvider).selectedTile != null)
                    TextButton(
                      onPressed: () {
                        ref
                            .read(calculatorControllerProvider.notifier)
                            .selectTile(null);
                        Navigator.of(sheetContext).pop();
                      },
                      child: const Text('Clear'),
                    ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.all(AppConstants.gutterLg),
                itemCount: tiles.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final tile = tiles[index];
                  final rate = tile.priceForRole(isDealer: isDealer);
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
                    title: Text(tile.name),
                    subtitle: Text(
                      '${tile.sku} · ${TerraFormat.sqFt(tile.coverageSqFtPerBox)}/box · ${TerraFormat.inr(rate)}/sq.ft',
                      style: TerraTypography.tabular(
                        Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    trailing: TerraStatusPill(
                      label: tile.inStock ? 'In Stock' : 'Order',
                      tone: tile.inStock
                          ? TerraPillTone.success
                          : TerraPillTone.warning,
                    ),
                    onTap: () => Navigator.of(sheetContext).pop(tile),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (chosen != null) {
      ref.read(calculatorControllerProvider.notifier).selectTile(chosen);
    }
  }

  InquiryItem _buildSampleInquiryItem(
    CalculatorState calc,
    TileCalculationResult result,
  ) {
    final boxes = result.boxesNeeded > 0 ? result.boxesNeeded : 1;
    final tile =
        calc.selectedTile ??
        TileProduct(
          id: 'sample-estimate',
          name: 'Standard Estimate Tile',
          sku: 'SAMPLE-EST',
          category: TileCategory.floor,
          rooms: const [TileRoom.livingRoom],
          sizeLabel: calc.activePreset.label,
          widthMm: 600,
          heightMm: 1200,
          tilesPerBox: calc.activePreset.tilesPerBox,
          coverageSqFtPerBox: calc.activePreset.coverageSqFtPerBox,
          finish: TileFinish.matte,
          colorName: 'Standard',
          customerPricePerSqFt: 0,
          dealerPricePerSqFt: 0,
          inStock: true,
          primaryColorHex: 0xFFEAE3DA,
          veinColorHex: 0xFF604630,
          description: 'Calculator sample estimate item.',
        );
    return InquiryItem(tile: tile, boxes: boxes);
  }

  String _buildSampleCsv({
    required CalculatorState calc,
    required InquiryItem item,
    required bool isDealer,
  }) {
    final baseCsv = QuoteFormatter.formatCsv(
      items: [item],
      isDealer: isDealer,
    );
    final buf = StringBuffer()
      ..writeln('# DISCLAIMER: This is a sample quotation, not a final quotation.')
      ..write(baseCsv)
      ..writeln()
      ..writeln('Total Area (sq.ft),${calc.areaSqFt.toStringAsFixed(2)}');
    return buf.toString();
  }

  String _buildSampleSummaryText({
    required CalculatorState calc,
    required TileCalculationResult result,
    required CompanionMaterialsEstimate companions,
    required bool isDealer,
  }) {
    final buffer = StringBuffer()
      ..writeln('JK Tiles Co. — Sample Quotation')
      ..writeln('DISCLAIMER: This is a sample quotation, not a final quotation.')
      ..writeln(
        calc.selectedTile != null
            ? 'Material: ${calc.selectedTile!.name} (${calc.selectedTile!.sku})'
            : 'Material Size: ${calc.activePreset.label}',
      )
      ..writeln('Total Area: ${TerraFormat.sqFt(result.netAreaSqFt)}')
      ..writeln(
        'Supplied Coverage: ${TerraFormat.sqFt(result.actualCoveredSqFt)} '
        '(${result.totalTilesNeeded} tiles / ${result.boxesNeeded} boxes)',
      )
      ..writeln(
        'Companion Estimate: ${companions.adhesiveBags} Adhesive Bags · '
        '${companions.groutKg} kg Grout · ${companions.spacerPacks} Spacer Packs',
      );
    if (result.estimatedPrice != null) {
      buffer.writeln(
        'Estimated Total (${isDealer ? 'Dealer' : 'MRP'}): '
        '${TerraFormat.inr(result.estimatedPrice!)}',
      );
    }
    return buffer.toString();
  }

  void _shareSampleQuotation(BuildContext context) {
    final calc = ref.read(calculatorControllerProvider);
    final result = ref.read(calculatorResultProvider);
    final companions = ref.read(companionMaterialsProvider);
    final user = ref.read(authControllerProvider);
    final isDealer = user?.isDealer ?? false;

    final item = _buildSampleInquiryItem(calc, result);
    final sampleCode =
        'SMP-${DateTime.now().year}-${(DateTime.now().millisecondsSinceEpoch % 1000).toString().padLeft(3, '0')}';
    final fileName = QuotePdfGenerator.buildFileName(sampleCode);

    final pdfFuture = QuotePdfGenerator.generate(
      quoteCode: sampleCode,
      items: [item],
      isDealer: isDealer,
      contactName: user?.name.isNotEmpty == true ? user!.name : 'Sample Client',
      phone: user?.phone ?? '',
      site: TerraFormat.sqFt(result.netAreaSqFt),
      notes:
          'Calculated via Calculator (${TerraFormat.sqFt(result.netAreaSqFt)} total area)',
      statusLabel: 'Sample Quotation',
      isSampleQuotation: true,
    );

    final csvText = _buildSampleCsv(
      calc: calc,
      item: item,
      isDealer: isDealer,
    );
    final summaryText = _buildSampleSummaryText(
      calc: calc,
      result: result,
      companions: companions,
      isDealer: isDealer,
    );

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final colorScheme = theme.colorScheme;
        final semantic = sheetContext.terraColors;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.gutterLg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Share Sample Quotation',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: AppConstants.gutterXs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.gutterMd,
                    vertical: AppConstants.gutterSm,
                  ),
                  decoration: BoxDecoration(
                    color: semantic.warningContainer,
                    borderRadius: BorderRadius.circular(
                      AppConstants.radiusDefault,
                    ),
                    border: Border.all(
                      color: semantic.warning.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    'Disclaimer: This is a sample quotation, not a final quotation.',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: semantic.onWarningContainer,
                    ),
                  ),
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
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppConstants.gutterMd),
                FutureBuilder<Uint8List>(
                  future: pdfFuture,
                  builder: (ctx, snapshot) {
                    final pdfBytes = snapshot.data;
                    final ready =
                        snapshot.connectionState == ConnectionState.done &&
                        pdfBytes != null;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton.icon(
                          onPressed: !ready
                              ? null
                              : () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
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
                          icon: snapshot.connectionState == ConnectionState.waiting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator.adaptive(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.picture_as_pdf_rounded,
                                  size: 18,
                                ),
                          label: Text(
                            snapshot.hasError
                                ? 'PDF Generation Failed'
                                : ready
                                    ? 'Share as PDF'
                                    : 'Preparing PDF...',
                          ),
                        ),
                        const SizedBox(height: AppConstants.gutterSm),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: !ready
                                    ? null
                                    : () async {
                                        final messenger = ScaffoldMessenger.of(
                                          context,
                                        );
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
                                                  'Could not open PDF preview on this device.',
                                                ),
                                              ),
                                            );
                                        }
                                      },
                                icon: const Icon(
                                  Icons.visibility_outlined,
                                  size: 18,
                                ),
                                label: const Text('Preview'),
                              ),
                            ),
                            const SizedBox(width: AppConstants.gutterSm),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  Navigator.of(sheetContext).pop();
                                  try {
                                    await Clipboard.setData(
                                      ClipboardData(text: csvText),
                                    );
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Sample quotation CSV copied for Excel/Sheets',
                                          ),
                                        ),
                                      );
                                  } catch (_) {
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Could not access clipboard.',
                                          ),
                                        ),
                                      );
                                  }
                                },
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
        );
      },
    );
  }

  void _handleAddToQuote(
    BuildContext context,
    CalculatorState calc,
    TileCalculationResult result,
  ) {
    final tile = calc.selectedTile;
    if (tile == null || result.boxesNeeded <= 0) return;

    ref.read(inquiryItemsProvider.notifier).addTile(
          tile,
          boxes: result.boxesNeeded,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Added ${result.boxesNeeded} boxes of ${tile.name} to Inquiry',
        ),
        action: SnackBarAction(
          label: 'View',
          onPressed: () => context.go(AppConstants.inquiryRoute),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final calc = ref.watch(calculatorControllerProvider);
    final result = ref.watch(calculatorResultProvider);
    final isDealer = ref.watch(authControllerProvider)?.isDealer ?? false;
    final notifier = ref.read(calculatorControllerProvider.notifier);

    ref.listen<CalculatorState>(calculatorControllerProvider, (prev, next) {
      if (prev?.areaSqFt != next.areaSqFt &&
          _parse(_areaController.text) != next.areaSqFt) {
        final formatted = _fmtNum(next.areaSqFt);
        if (_areaController.text != formatted) {
          _areaController.text = formatted;
        }
      }
    });

    return AdaptiveScaffold(
      title: 'Tile & Box Calculator',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Selected Material
          _MaterialSectionCard(
            selectedTile: calc.selectedTile,
            isDealer: isDealer,
            onPickTile: () => _pickCatalogTile(context),
            onClearTile: () => notifier.selectTile(null),
          ),
          const SizedBox(height: AppConstants.gutterLg),

          // 2. Single Total Area (sq.ft) Input
          _SingleAreaCard(
            controller: _areaController,
            onChanged: (raw) => notifier.setDirectArea(_parse(raw)),
          ),
          const SizedBox(height: AppConstants.gutterLg),

          // 3. Project Summary & Actions
          _SummaryCard(
            result: result,
            isDealer: isDealer,
            hasSelectedTile: calc.selectedTile != null,
            onAddToQuote: () => _handleAddToQuote(context, calc, result),
            onShareSampleQuotation: () => _shareSampleQuotation(context),
          ),
        ],
      ),
    );
  }
}

class _MaterialSectionCard extends StatelessWidget {
  const _MaterialSectionCard({
    required this.selectedTile,
    required this.isDealer,
    required this.onPickTile,
    required this.onClearTile,
  });

  final TileProduct? selectedTile;
  final bool isDealer;
  final VoidCallback onPickTile;
  final VoidCallback onClearTile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.terraColors;
    final tile = selectedTile;

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Selected Material',
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              FilledButton.icon(
                onPressed: onPickTile,
                icon: Icon(
                  tile == null
                      ? Icons.add_circle_outline_rounded
                      : Icons.swap_horiz_rounded,
                  size: 18,
                ),
                label: Text(tile == null ? 'Select Tile' : 'Change'),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          InkWell(
            onTap: onPickTile,
            borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
            child: Container(
              padding: const EdgeInsets.all(AppConstants.gutterMd),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: tile == null
                  ? Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(
                              AppConstants.radiusDefault,
                            ),
                            border: Border.all(
                              color: colorScheme.outlineVariant,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.add_box_outlined,
                            size: 22,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: AppConstants.gutterMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'No tile selected',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tap Select Tile above to pick a tile and see box pricing.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        SizedBox(
                          width: 64,
                          height: 64,
                          child: TileSwatchPreview(
                            tile: tile,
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
                                    child: Text(
                                      tile.sku,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TerraTypography.monoSm(
                                        context,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppConstants.gutterXs),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: ShapeDecoration(
                                      color: tile.inStock
                                          ? semantic.successContainer
                                          : semantic.warningContainer,
                                      shape: const StadiumBorder(),
                                    ),
                                    child: Text(
                                      tile.inStock
                                          ? 'In Stock'
                                          : 'Made to Order',
                                      style: TerraTypography.tabular(
                                        theme.textTheme.labelSmall?.copyWith(
                                          color: tile.inStock
                                              ? semantic.onSuccessContainer
                                              : semantic.onWarningContainer,
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Clear tile selection',
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 28,
                                      minHeight: 28,
                                    ),
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                    onPressed: onClearTile,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tile.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${TerraFormat.sqFt(tile.coverageSqFtPerBox)}/box · '
                                '${tile.tilesPerBox} pcs · '
                                '${TerraFormat.inr(tile.priceForRole(isDealer: isDealer))}/sq.ft',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TerraTypography.tabular(
                                  theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SingleAreaCard extends StatelessWidget {
  const _SingleAreaCard({
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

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
            'Total Area (sq.ft)',
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Enter the total square feet you need',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          TextField(
            controller: controller,
            style: TerraTypography.tabular(
              theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            decoration: InputDecoration(
              filled: true,
              fillColor: colorScheme.surfaceContainerLow,
              hintText: 'e.g. 120',
              suffixText: 'sq.ft',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
            ),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.result,
    required this.isDealer,
    required this.hasSelectedTile,
    required this.onAddToQuote,
    required this.onShareSampleQuotation,
  });

  final TileCalculationResult result;
  final bool isDealer;
  final bool hasSelectedTile;
  final VoidCallback onAddToQuote;
  final VoidCallback onShareSampleQuotation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final totalDisplay = result.estimatedPrice != null
        ? TerraFormat.inr(result.estimatedPrice!, decimals: 0)
        : '—';

    return TerraCard(
      tone: TerraCardTone.container,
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
                      'TOTAL BOXES',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${result.boxesNeeded}',
                            style: TerraTypography.tabular(
                              theme.textTheme.displayMedium?.copyWith(
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                          Text(
                            ' Boxes',
                            style: theme.textTheme.displayMedium?.copyWith(
                              color: colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.gutterMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      isDealer ? 'DEALER TOTAL' : 'ESTIMATED TOTAL',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        totalDisplay,
                        style: TerraTypography.tabular(
                          theme.textTheme.displayMedium?.copyWith(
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
          const Divider(height: 1),
          const SizedBox(height: AppConstants.gutterMd),
          _SummaryRow(
            label: 'Total Area',
            value: TerraFormat.sqFt(result.netAreaSqFt),
          ),
          const SizedBox(height: AppConstants.gutterSm),
          _SummaryRow(
            label: 'Box Coverage',
            value:
                '${TerraFormat.sqFt(result.actualCoveredSqFt)} (${result.totalTilesNeeded} tiles)',
          ),
          const SizedBox(height: AppConstants.gutterLg),
          if (hasSelectedTile && result.boxesNeeded > 0) ...[
            FilledButton.icon(
              onPressed: onAddToQuote,
              icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
              label: const Text('Add to Quote'),
            ),
            const SizedBox(height: AppConstants.gutterSm),
          ],
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: colorScheme.surfaceContainerLowest,
              foregroundColor: colorScheme.onSurface,
            ),
            onPressed: onShareSampleQuotation,
            icon: const Icon(Icons.share_outlined, size: 18),
            label: const Text('Share Sample Quotation'),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: AppConstants.gutterSm),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TerraTypography.tabular(theme.textTheme.titleSmall),
          ),
        ),
      ],
    );
  }
}
