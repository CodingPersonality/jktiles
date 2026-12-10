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
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../calculator/domain/tile_calculation.dart';
import '../../favorites/presentation/favorites_providers.dart';
import '../../inquiry/domain/inquiry_item.dart';
import '../../inquiry/domain/quote_formatter.dart';
import '../../inquiry/domain/quote_pdf_generator.dart';
import '../../inquiry/presentation/inquiry_providers.dart';
import '../data/tile_media_service.dart';
import '../domain/tile_product.dart';
import 'catalog_providers.dart';
import 'widgets/tile_swatch_preview.dart';

/// Product detail screen with integrated single-area box calculator,
/// customizable rate per sq.ft, Add to Inquiry, and Sample Quotation sharing.
class TileDetailScreen extends ConsumerWidget {
  const TileDetailScreen({
    super.key,
    required this.tileId,
  });

  final String tileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tilesAsync = ref.watch(catalogTilesProvider);

    return tilesAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator.adaptive()),
      ),
      error: (err, _) => Scaffold(
        body: ErrorView(
          title: 'Failed to Load Tile',
          message: err.toString(),
          onRetry: () => context.go(AppConstants.catalogRoute),
        ),
      ),
      data: (tiles) {
        TileProduct? tile;
        for (final item in tiles) {
          if (item.id == tileId) {
            tile = item;
            break;
          }
        }
        if (tile == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Tile Not Found')),
            body: ErrorView(
              title: 'Tile Not Found',
              message: 'This tile SKU could not be found in the catalog.',
              onRetry: () => context.go(AppConstants.catalogRoute),
            ),
          );
        }

        return _TileDetailBody(tile: tile);
      },
    );
  }
}

class _TileDetailBody extends ConsumerStatefulWidget {
  const _TileDetailBody({required this.tile});

  final TileProduct tile;

  @override
  ConsumerState<_TileDetailBody> createState() => _TileDetailBodyState();
}

class _TileDetailBodyState extends ConsumerState<_TileDetailBody> {
  late final TextEditingController _areaController;
  late final TextEditingController _rateController;

  bool _isSharingProduct = false;

  @override
  void initState() {
    super.initState();
    _areaController = TextEditingController(text: '120');
    _rateController = TextEditingController(
      text: widget.tile.ratePerSqFt > 0 ? _fmtNum(widget.tile.ratePerSqFt) : '',
    );
  }

  @override
  void didUpdateWidget(covariant _TileDetailBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tile.id != widget.tile.id ||
        oldWidget.tile.ratePerSqFt != widget.tile.ratePerSqFt) {
      _rateController.text =
          widget.tile.ratePerSqFt > 0 ? _fmtNum(widget.tile.ratePerSqFt) : '';
    }
  }

  @override
  void dispose() {
    _areaController.dispose();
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

  String _buildSampleCsv({
    required double areaSqFt,
    required InquiryItem item,
  }) {
    final baseCsv = QuoteFormatter.formatCsv(items: [item]);
    final buf = StringBuffer()
      ..writeln('# DISCLAIMER: This is a sample quotation, not a final quotation.')
      ..write(baseCsv)
      ..writeln()
      ..writeln('Total Area (sq.ft),${areaSqFt.toStringAsFixed(2)}');
    return buf.toString();
  }

  Future<void> _shareProductCard(BuildContext context, TileProduct tile) async {
    if (_isSharingProduct) return;
    setState(() => _isSharingProduct = true);
    try {
      await TileMediaService.shareTileProduct(tile);
    } catch (_) {
      if (context.mounted) {
        await Clipboard.setData(
          ClipboardData(text: TileMediaService.formatShareCaption(tile)),
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('Product specs copied — ready to paste in WhatsApp'),
              ),
            );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSharingProduct = false);
      }
    }
  }

  String _buildSampleSummaryText({
    required TileProduct tile,
    required TileCalculationResult result,
    required double customRate,
  }) {
    final buffer = StringBuffer()
      ..writeln('JK Tiles Co. — Sample Quotation')
      ..writeln('DISCLAIMER: This is a sample quotation, not a final quotation.')
      ..writeln('Material: ${tile.name} (${tile.sku})')
      ..writeln('Rate: ${TerraFormat.inr(customRate)}/sq.ft')
      ..writeln('Total Area: ${TerraFormat.sqFt(result.netAreaSqFt)}')
      ..writeln(
        'Supplied Coverage: ${TerraFormat.sqFt(result.actualCoveredSqFt)} '
        '(${result.totalTilesNeeded} tiles / ${result.boxesNeeded} boxes)',
      );
    if (result.estimatedPrice != null) {
      buffer.writeln(
        'Estimated Total: ${TerraFormat.inr(result.estimatedPrice!)}',
      );
    }
    return buffer.toString();
  }

  void _shareSampleQuotation(
    BuildContext context, {
    required TileProduct tile,
    required double areaSqFt,
    required double customRate,
    required TileCalculationResult result,
  }) {
    final boxes = result.boxesNeeded > 0 ? result.boxesNeeded : 1;
    final item = InquiryItem(
      tile: tile,
      boxes: boxes,
      customRatePerSqFt: customRate,
    );
    final user = ref.read(authControllerProvider);
    final sampleCode =
        'SMP-${DateTime.now().year}-${(DateTime.now().millisecondsSinceEpoch % 1000).toString().padLeft(3, '0')}';
    final fileName = QuotePdfGenerator.buildFileName(sampleCode);

    final pdfFuture = QuotePdfGenerator.generate(
      quoteCode: sampleCode,
      items: [item],
      contactName: user?.name.isNotEmpty == true ? user!.name : 'Sample Client',
      phone: user?.phone ?? '',
      site: TerraFormat.sqFt(result.netAreaSqFt),
      notes: 'Estimated for ${TerraFormat.sqFt(result.netAreaSqFt)}',
      statusLabel: 'Sample Quotation',
      isSampleQuotation: true,
    );

    final csvText = _buildSampleCsv(areaSqFt: areaSqFt, item: item);
    final summaryText = _buildSampleSummaryText(
      tile: tile,
      result: result,
      customRate: customRate,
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

  @override
  Widget build(BuildContext context) {
    final tile = widget.tile;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isFavorite = ref.watch(favoritesProvider).contains(tile.id);

    final areaSqFt = _parse(_areaController.text);
    final customRate = _parse(_rateController.text);
    final calcResult = TileCalculatorService.calculateForTile(
      areaSqFt: areaSqFt,
      tile: tile,
      customRatePerSqFt: customRate,
    );
    final defaultBoxPrice = tile.ratePerSqFt * tile.coverageSqFtPerBox;

    return AdaptiveScaffold(
      title: tile.name,
      actions: [
        IconButton(
          tooltip: 'Share tile specs',
          icon: _isSharingProduct
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                )
              : const Icon(Icons.share_outlined),
          onPressed: _isSharingProduct
              ? null
              : () => _shareProductCard(context, tile),
        ),
        IconButton(
          tooltip: isFavorite ? 'Remove favorite' : 'Save favorite',
          icon: Icon(
            isFavorite
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            color: isFavorite ? colorScheme.primary : null,
          ),
          onPressed: () => ref.read(favoritesProvider.notifier).toggle(tile.id),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TileImageGallery(tile: tile, height: 236),
          const SizedBox(height: AppConstants.gutterLg),
          if (tile.brand.isNotEmpty) ...[
            Text(
              tile.brand.toUpperCase(),
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.primary,
                letterSpacing: 0.9,
              ),
            ),
            const SizedBox(height: 2),
          ],
          Text(
            tile.name,
            style: theme.textTheme.headlineLarge,
          ),
          const SizedBox(height: AppConstants.gutterSm),
          Wrap(
            spacing: AppConstants.gutterSm,
            runSpacing: AppConstants.gutterSm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TerraMonoBadge(text: tile.sku),
              TerraStatusPill(
                label: tile.stockStatusLabel,
                tone: tile.effectiveInStock
                    ? (tile.isLowStock
                          ? TerraPillTone.warning
                          : TerraPillTone.success)
                    : TerraPillTone.warning,
              ),
              TerraStatusPill(
                label: tile.effectiveCategoryLabel,
                tone: TerraPillTone.tertiary,
              ),
            ],
          ),
          if (tile.ratePerSqFt > 0) ...[
            const SizedBox(height: AppConstants.gutterLg),
            TerraCard(
              tone: TerraCardTone.container,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                runSpacing: AppConstants.gutterMd,
                spacing: AppConstants.gutterLg,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Standard Rate',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppConstants.gutterXs),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            TerraFormat.inr(tile.ratePerSqFt),
                            style: TerraTypography.tabular(
                              theme.textTheme.headlineLarge?.copyWith(
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                          Text(
                            ' /sq.ft',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Per Box Estimate',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppConstants.gutterXs),
                      Text(
                        TerraFormat.inr(defaultBoxPrice),
                        style: TerraTypography.tabular(
                          theme.textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (tile.description.trim().isNotEmpty) ...[
            const SizedBox(height: AppConstants.gutterLg),
            Text(tile.description, style: theme.textTheme.bodyLarge),
          ],
          const SizedBox(height: AppConstants.gutterMd),
          Wrap(
            spacing: AppConstants.gutterSm,
            runSpacing: AppConstants.gutterSm,
            children: [
              for (final room in tile.rooms) Chip(label: Text(room.label)),
            ],
          ),
          if (tile.customOptions.isNotEmpty) ...[
            const SizedBox(height: AppConstants.gutterLg),
            TerraCard(
              tone: TerraCardTone.container,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Available Options',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  for (var i = 0; i < tile.customOptions.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppConstants.gutterSm),
                    Text(
                      tile.customOptions[i].label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: AppConstants.gutterXs,
                      runSpacing: AppConstants.gutterXs,
                      children: [
                        for (final val in tile.customOptions[i].values)
                          Chip(label: Text(val)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppConstants.gutterLg),
          TerraCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SpecRow(
                  label: 'Dimensions',
                  value: TerraFormat.dimensionsMm(
                    tile.widthMm,
                    tile.heightMm,
                  ),
                  useMono: true,
                ),
                if (tile.thicknessMm != null && tile.thicknessMm! > 0) ...[
                  const Divider(height: 1),
                  _SpecRow(
                    label: 'Thickness',
                    value:
                        '${tile.thicknessMm == tile.thicknessMm!.roundToDouble() ? tile.thicknessMm!.toStringAsFixed(0) : tile.thicknessMm} mm',
                    useTabular: true,
                  ),
                ],
                const Divider(height: 1),
                _SpecRow(
                  label: 'Surface Finish',
                  value: tile.effectiveFinishLabel,
                ),
                const Divider(height: 1),
                _SpecRow(label: 'Color Tone', value: tile.colorName),
                const Divider(height: 1),
                _SpecRow(
                  label: 'Packing',
                  value:
                      '${tile.tilesPerBox} tiles / box (${TerraFormat.sqFt(tile.coverageSqFtPerBox)})',
                  useTabular: true,
                ),
                if (tile.stockBoxes != null) ...[
                  const Divider(height: 1),
                  _SpecRow(
                    label: 'Available Stock',
                    value: '${tile.stockBoxes} boxes',
                    useTabular: true,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          OutlinedButton.icon(
            onPressed: _isSharingProduct
                ? null
                : () => _shareProductCard(context, tile),
            icon: const Icon(Icons.share_rounded, size: 18),
            label: Text(
              _isSharingProduct
                  ? 'Preparing Product Card...'
                  : 'Share Product Details (WhatsApp)',
            ),
          ),
          const SizedBox(height: AppConstants.gutterXl),

          // Integrated Box Calculator + Custom Rate + Direct Inquiry
          TerraCard(
            tone: TerraCardTone.container,
            padding: const EdgeInsets.all(AppConstants.gutterLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Box Calculator',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Enter area and your custom rate to calculate boxes and add to inquiry.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppConstants.gutterMd),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final areaInput = _CalculatorNumberField(
                      label: 'Total Area (sq.ft)',
                      controller: _areaController,
                      hintText: 'e.g. 120',
                      suffixText: 'sq.ft',
                      onChanged: (_) => setState(() {}),
                    );
                    final rateInput = _CalculatorNumberField(
                      label: 'Rate (₹/sq.ft)',
                      controller: _rateController,
                      hintText: 'Enter rate',
                      prefixText: '₹ ',
                      onChanged: (_) => setState(() {}),
                    );

                    if (constraints.maxWidth < 300) {
                      return Column(
                        children: [
                          areaInput,
                          const SizedBox(height: AppConstants.gutterSm),
                          rateInput,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: areaInput),
                        const SizedBox(width: AppConstants.gutterSm),
                        Expanded(child: rateInput),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppConstants.gutterMd),
                const Divider(height: 1),
                const SizedBox(height: AppConstants.gutterMd),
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
                                  '${calcResult.boxesNeeded}',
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
                            'ESTIMATED TOTAL',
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
                              customRate > 0
                                  ? TerraFormat.inr(
                                      calcResult.estimatedPrice ?? 0,
                                      decimals: 0,
                                    )
                                  : '—',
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
                const SizedBox(height: AppConstants.gutterSm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Box Coverage',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppConstants.gutterSm),
                    Flexible(
                      child: Text(
                        '${TerraFormat.sqFt(calcResult.actualCoveredSqFt)} (${calcResult.totalTilesNeeded} tiles)',
                        textAlign: TextAlign.end,
                        style: TerraTypography.tabular(
                          theme.textTheme.titleSmall,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppConstants.gutterLg),
                FilledButton.icon(
                  onPressed: calcResult.boxesNeeded > 0
                      ? () {
                          ref.read(inquiryItemsProvider.notifier).addTile(
                                tile,
                                boxes: calcResult.boxesNeeded,
                                customRatePerSqFt:
                                    customRate > 0 ? customRate : null,
                              );
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Added ${calcResult.boxesNeeded} boxes of ${tile.name} to Inquiry',
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          context.go(AppConstants.inquiryRoute);
                        }
                      : null,
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                  label: Text(
                    calcResult.boxesNeeded > 0
                        ? 'Add ${calcResult.boxesNeeded} Boxes to Inquiry'
                        : 'Add to Inquiry',
                  ),
                ),
                const SizedBox(height: AppConstants.gutterSm),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colorScheme.surfaceContainerLowest,
                    foregroundColor: colorScheme.onSurface,
                  ),
                  onPressed: () => _shareSampleQuotation(
                    context,
                    tile: tile,
                    areaSqFt: areaSqFt,
                    customRate: customRate,
                    result: calcResult,
                  ),
                  icon: const Icon(Icons.share_outlined, size: 18),
                  label: const Text('Share Sample Quotation'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CalculatorNumberField extends StatelessWidget {
  const _CalculatorNumberField({
    required this.label,
    required this.controller,
    required this.onChanged,
    this.hintText,
    this.prefixText,
    this.suffixText,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? hintText;
  final String? prefixText;
  final String? suffixText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppConstants.gutterXs),
        TextField(
          controller: controller,
          style: TerraTypography.tabular(
            theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
          ],
          decoration: InputDecoration(
            filled: true,
            fillColor: colorScheme.surfaceContainerLowest,
            hintText: hintText,
            prefixText: prefixText,
            suffixText: suffixText,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
          ),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({
    required this.label,
    required this.value,
    this.useMono = false,
    this.useTabular = false,
  });

  final String label;
  final String value;
  final bool useMono;
  final bool useTabular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    TextStyle? valueStyle = theme.textTheme.titleSmall;
    if (useMono) {
      valueStyle = TerraTypography.monoSm(
        context,
        color: theme.colorScheme.onSurface,
      );
    } else if (useTabular) {
      valueStyle = TerraTypography.tabular(valueStyle);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.gutterLg,
        vertical: 14,
      ),
      child: Row(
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
          const SizedBox(width: AppConstants.gutterLg),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: valueStyle,
            ),
          ),
        ],
      ),
    );
  }
}
