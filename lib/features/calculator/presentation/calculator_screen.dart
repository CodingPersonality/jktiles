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

/// Multi-Room Tile & Box Calculator with clean total-area entry and
/// Share Sample Quotation (PDF, Preview, CSV).
class CalculatorScreen extends ConsumerStatefulWidget {
  const CalculatorScreen({super.key});

  @override
  ConsumerState<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends ConsumerState<CalculatorScreen> {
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
                      'Select Catalog Material',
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
                      child: const Text('Use Standard'),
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

  Future<void> _openAddRoomDialog(BuildContext context) async {
    final calc = ref.read(calculatorControllerProvider);
    final result = await showDialog<_NewRoomInput>(
      context: context,
      builder: (_) => _AddRoomDialog(
        nextIndex: calc.nextRoomSeq,
      ),
    );

    if (result == null) return;
    ref.read(calculatorControllerProvider.notifier).addRoom(
          name: result.name,
          roomType: result.roomType,
          spaceType: result.spaceType,
          areaSqFt: result.areaSqFt,
        );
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
      ..writeln('Space,Scope,Area (sq.ft)');
    for (final room in calc.rooms) {
      buf.writeln(
        '"${room.name.replaceAll('"', '""')}","${room.spaceType.label}",${room.netAreaSqFt.toStringAsFixed(2)}',
      );
    }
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
      ..writeln('Spaces (${calc.rooms.length}):');
    for (final room in calc.rooms) {
      buffer.writeln(
        '- ${room.name} [${room.spaceType.label}]: ${TerraFormat.sqFt(room.netAreaSqFt)}',
      );
    }
    buffer
      ..writeln('---')
      ..writeln('Combined Area: ${TerraFormat.sqFt(result.netAreaSqFt)}')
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
    final spacesSummary = calc.rooms
        .map((r) => '${r.name} (${TerraFormat.sqFt(r.netAreaSqFt)})')
        .join(', ');

    final pdfFuture = QuotePdfGenerator.generate(
      quoteCode: sampleCode,
      items: [item],
      isDealer: isDealer,
      contactName: user?.name.isNotEmpty == true ? user!.name : 'Sample Client',
      phone: user?.phone ?? '',
      site: spacesSummary,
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
    if (calc.selectedTile != null && result.boxesNeeded > 0) {
      ref.read(inquiryItemsProvider.notifier).addTile(
            calc.selectedTile!,
            boxes: result.boxesNeeded,
          );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Added ${result.boxesNeeded} boxes of '
            '${calc.selectedTile!.name} to Inquiry',
          ),
          action: SnackBarAction(
            label: 'View',
            onPressed: () => context.go(AppConstants.inquiryRoute),
          ),
        ),
      );
      return;
    }
    _pickCatalogTile(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final calc = ref.watch(calculatorControllerProvider);
    final result = ref.watch(calculatorResultProvider);
    final isDealer = ref.watch(authControllerProvider)?.isDealer ?? false;
    final notifier = ref.read(calculatorControllerProvider.notifier);

    return AdaptiveScaffold(
      title: 'Tile & Box Calculator',
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: AppConstants.gutterSm),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: ShapeDecoration(
              color: colorScheme.secondaryContainer,
              shape: const StadiumBorder(),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 14,
                  color: colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 4),
                Text(
                  'Multi-Room',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSecondaryContainer,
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
          // 1. Tile & Stock — Selected Material
          _MaterialSectionCard(
            selectedTile: calc.selectedTile,
            isDealer: isDealer,
            onPickTile: () => _pickCatalogTile(context),
            onClearTile: () => notifier.selectTile(null),
          ),
          const SizedBox(height: AppConstants.gutterLg),

          // 2. Rooms — Project Spaces
          _RoomsSectionHeader(
            roomCount: calc.rooms.length,
            onAddRoom: () => _openAddRoomDialog(context),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          for (var i = 0; i < calc.rooms.length; i++) ...[
            _RoomEditorCard(
              key: ValueKey(calc.rooms[i].id),
              room: calc.rooms[i],
              canRemove: calc.rooms.length > 1,
              onRemove: () => notifier.removeRoom(calc.rooms[i].id),
              onChanged: ({name, areaSqFt}) {
                notifier.updateRoomValues(
                  calc.rooms[i].id,
                  name: name,
                  areaSqFt: areaSqFt,
                );
              },
            ),
            if (i < calc.rooms.length - 1)
              const SizedBox(height: AppConstants.gutterMd),
          ],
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TILE & STOCK',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.primary,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Selected Material',
                      style: theme.textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              FilledButton.icon(
                onPressed: onPickTile,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: Text(tile == null ? 'Add' : 'Change'),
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
                                'No tiles selected',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tap "+ Add" to select a tile and see exact box pricing.',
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

class _RoomsSectionHeader extends StatelessWidget {
  const _RoomsSectionHeader({
    required this.roomCount,
    required this.onAddRoom,
  });

  final int roomCount;
  final VoidCallback onAddRoom;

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
                'ROOMS',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.primary,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Project Spaces ($roomCount)',
                style: theme.textTheme.headlineMedium,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppConstants.gutterSm),
        Material(
          color: colorScheme.secondaryContainer,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onAddRoom,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Add Room',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RoomEditorCard extends StatefulWidget {
  const _RoomEditorCard({
    super.key,
    required this.room,
    required this.canRemove,
    required this.onRemove,
    required this.onChanged,
  });

  final CalculatorRoom room;
  final bool canRemove;
  final VoidCallback onRemove;
  final void Function({
    String? name,
    double? areaSqFt,
  }) onChanged;

  @override
  State<_RoomEditorCard> createState() => _RoomEditorCardState();
}

class _RoomEditorCardState extends State<_RoomEditorCard> {
  late final TextEditingController _nameController;
  late final TextEditingController _areaController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.room.name);
    _areaController =
        TextEditingController(text: _fmtNum(widget.room.areaSqFt));
  }

  @override
  void didUpdateWidget(covariant _RoomEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.room.areaSqFt != widget.room.areaSqFt &&
        _parse(_areaController.text) != widget.room.areaSqFt) {
      final nextText = _fmtNum(widget.room.areaSqFt);
      if (_areaController.text != nextText) {
        _areaController.text = nextText;
      }
    }
    if (oldWidget.room.name != widget.room.name &&
        _nameController.text != widget.room.name) {
      _nameController.text = widget.room.name;
    }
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
  void dispose() {
    _nameController.dispose();
    _areaController.dispose();
    super.dispose();
  }

  IconData _iconForRoomType(String roomType) {
    final lower = roomType.toLowerCase();
    if (lower.contains('bath')) return Icons.bathtub_outlined;
    if (lower.contains('kitchen')) return Icons.kitchen_outlined;
    if (lower.contains('bed')) return Icons.bed_outlined;
    if (lower.contains('outdoor') || lower.contains('garden')) {
      return Icons.deck_outlined;
    }
    if (lower.contains('parking')) return Icons.local_parking_rounded;
    if (lower.contains('stair')) return Icons.stairs_outlined;
    if (lower.contains('balcony') || lower.contains('terrace')) {
      return Icons.balcony_outlined;
    }
    if (lower.contains('pool')) return Icons.pool_outlined;
    return Icons.living_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final room = widget.room;

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                _iconForRoomType(room.roomType),
                size: 20,
                color: colorScheme.primary,
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: TextField(
                  controller: _nameController,
                  style: theme.textTheme.titleMedium,
                  decoration: const InputDecoration(
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 2),
                  ),
                  onChanged: (v) => widget.onChanged(name: v),
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: ShapeDecoration(
                  color: colorScheme.secondaryContainer,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  room.spaceType.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
              if (widget.canRemove)
                IconButton(
                  tooltip: 'Remove room',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onPressed: widget.onRemove,
                ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          _LabeledNumberInput(
            label: 'Total Area (sq.ft)',
            controller: _areaController,
            onChanged: (v) => widget.onChanged(areaSqFt: _parse(v)),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          const Divider(height: 1),
          const SizedBox(height: AppConstants.gutterSm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Room Area',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Flexible(
                child: Text(
                  TerraFormat.sqFt(room.netAreaSqFt),
                  textAlign: TextAlign.end,
                  style: TerraTypography.tabular(theme.textTheme.titleSmall),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LabeledNumberInput extends StatelessWidget {
  const _LabeledNumberInput({
    required this.label,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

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
            theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
          ],
          decoration: InputDecoration(
            filled: true,
            fillColor: colorScheme.surfaceContainerLow,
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
                      isDealer ? 'DEALER TOTAL' : 'PROJECT TOTAL',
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
            label: 'Combined Area',
            value: TerraFormat.sqFt(result.netAreaSqFt),
          ),
          const SizedBox(height: AppConstants.gutterSm),
          _SummaryRow(
            label: 'Supplied Box Coverage',
            value:
                '${TerraFormat.sqFt(result.actualCoveredSqFt)} (${result.totalTilesNeeded} tiles)',
          ),
          const SizedBox(height: AppConstants.gutterLg),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onAddToQuote,
                  child: Text(
                    hasSelectedTile ? 'Add to Quote' : 'Pick Tile',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colorScheme.surfaceContainerLowest,
                    foregroundColor: colorScheme.onSurface,
                  ),
                  onPressed: onShareSampleQuotation,
                  icon: const Icon(Icons.share_outlined, size: 18),
                  label: const Text(
                    'Share Sample Quotation',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _NewRoomInput {
  const _NewRoomInput({
    required this.name,
    required this.roomType,
    required this.spaceType,
    required this.areaSqFt,
  });

  final String name;
  final String roomType;
  final SpaceSurfaceType spaceType;
  final double areaSqFt;
}

class _AddRoomDialog extends StatefulWidget {
  const _AddRoomDialog({
    required this.nextIndex,
  });

  final int nextIndex;

  @override
  State<_AddRoomDialog> createState() => _AddRoomDialogState();
}

class _AddRoomDialogState extends State<_AddRoomDialog> {
  String _roomType = 'None';
  SpaceSurfaceType _spaceType = SpaceSurfaceType.floor;

  final _totalAreaCtrl = TextEditingController(text: '120');
  final _customNameCtrl = TextEditingController();
  String? _customNameError;

  @override
  void dispose() {
    _totalAreaCtrl.dispose();
    _customNameCtrl.dispose();
    super.dispose();
  }

  double _parse(String v) {
    final parsed = double.tryParse(v.trim()) ?? 0.0;
    return (parsed.isNaN || parsed < 0) ? 0.0 : parsed;
  }

  Future<void> _pickRoomType(BuildContext context) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _RoomTypePickerSheet(selectedType: _roomType),
    );
    if (chosen != null && mounted) {
      setState(() {
        _roomType = chosen;
        if (chosen != 'Other') {
          _customNameError = null;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppConstants.pageMargin,
        vertical: AppConstants.gutterXl,
      ),
      backgroundColor: colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.radiusLg),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.gutterLg),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'NEW SPACE',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            'Add Room',
                            style: theme.textTheme.headlineMedium,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close dialog',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppConstants.gutterMd),
                InkWell(
                  borderRadius: BorderRadius.circular(
                    AppConstants.radiusDefault,
                  ),
                  onTap: () => _pickRoomType(context),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Room Type',
                      suffixIcon: Icon(Icons.expand_more_rounded),
                    ),
                    child: Text(
                      _roomType,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ),
                if (_roomType == 'Other') ...[
                  const SizedBox(height: AppConstants.gutterSm),
                  TextField(
                    controller: _customNameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Custom Room Name',
                      hintText: 'Enter room name (e.g., Study, Foyer)',
                      errorText: _customNameError,
                    ),
                    onChanged: (_) {
                      if (_customNameError != null) {
                        setState(() => _customNameError = null);
                      }
                    },
                  ),
                ],
                const SizedBox(height: AppConstants.gutterMd),
                Text('Space Type', style: theme.textTheme.labelMedium),
                const SizedBox(height: AppConstants.gutterXs),
                Wrap(
                  spacing: AppConstants.gutterXs,
                  runSpacing: AppConstants.gutterXs,
                  children: [
                    for (final st in SpaceSurfaceType.values)
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text(st.label),
                        selected: _spaceType == st,
                        onSelected: (_) => setState(() => _spaceType = st),
                      ),
                  ],
                ),
                const SizedBox(height: AppConstants.gutterMd),
                _LabeledNumberInput(
                  label: 'Total Area (sq.ft)',
                  controller: _totalAreaCtrl,
                  onChanged: (_) {},
                ),
                const SizedBox(height: AppConstants.gutterLg),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: AppConstants.gutterSm),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          final customName = _customNameCtrl.text.trim();
                          if (_roomType == 'Other' && customName.isEmpty) {
                            setState(() {
                              _customNameError = 'Please enter a room name';
                            });
                            return;
                          }
                          final resolvedName = switch (_roomType) {
                            'Other' => customName,
                            'None' => 'Room ${widget.nextIndex}',
                            _ => _roomType.replaceAll(
                              RegExp(r'\s*Tiles$'),
                              '',
                            ),
                          };
                          Navigator.of(context).pop(
                            _NewRoomInput(
                              name: resolvedName,
                              roomType: _roomType,
                              spaceType: _spaceType,
                              areaSqFt: _parse(_totalAreaCtrl.text),
                            ),
                          );
                        },
                        child: const Text('Add Room'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoomTypePickerSheet extends StatefulWidget {
  const _RoomTypePickerSheet({required this.selectedType});

  final String selectedType;

  @override
  State<_RoomTypePickerSheet> createState() => _RoomTypePickerSheetState();
}

class _RoomTypePickerSheetState extends State<_RoomTypePickerSheet> {
  final _scrollController = ScrollController();
  bool _canScrollMore = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrollCue);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollCue());
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateScrollCue);
    _scrollController.dispose();
    super.dispose();
  }

  void _updateScrollCue() {
    if (!mounted || !_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final hasMore =
        pos.maxScrollExtent > 8 && pos.pixels < pos.maxScrollExtent - 16;
    if (hasMore != _canScrollMore) {
      setState(() => _canScrollMore = hasMore);
    }
  }

  void _scrollDownABit() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final nextOffset = (pos.pixels + 220).clamp(0.0, pos.maxScrollExtent);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _scrollController.jumpTo(nextOffset);
    } else {
      _scrollController.animateTo(
        nextOffset,
        duration: AppMotion.surfaceEnterDuration,
        curve: AppMotion.surfaceEnterCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final sheetHeight = (MediaQuery.sizeOf(context).height * 0.62).clamp(
      280.0,
      520.0,
    );
    final totalCount = CalculatorRoomTypeCatalog.types.length;

    return SafeArea(
      child: SizedBox(
        height: sheetHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppConstants.gutterLg,
                0,
                AppConstants.gutterLg,
                AppConstants.gutterMd,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select Room Type',
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${CalculatorRoomTypeCatalog.types.length} room types · Scroll for more options',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TerraMonoBadge(
                    text: '$totalCount TYPES',
                    backgroundColor: colorScheme.secondaryContainer,
                    foregroundColor: colorScheme.onSecondaryContainer,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Stack(
                children: [
                  Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    interactive: true,
                    child: ListView.separated(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        AppConstants.gutterLg,
                        AppConstants.gutterSm,
                        AppConstants.gutterLg,
                        AppConstants.gutterXl * 2,
                      ),
                      itemCount: CalculatorRoomTypeCatalog.types.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final type = CalculatorRoomTypeCatalog.types[index];
                        final selected = type == widget.selectedType;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppConstants.gutterSm,
                          ),
                          title: Text(type),
                          trailing: selected
                              ? Icon(
                                  Icons.check_rounded,
                                  color: colorScheme.primary,
                                )
                              : null,
                          onTap: () => Navigator.of(context).pop(type),
                        );
                      },
                    ),
                  ),
                  if (_canScrollMore)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(
                          AppConstants.gutterLg,
                          18,
                          AppConstants.gutterLg,
                          AppConstants.gutterSm,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              colorScheme.surfaceContainerLow.withValues(
                                alpha: 0.0,
                              ),
                              colorScheme.surfaceContainerLow.withValues(
                                alpha: 0.96,
                              ),
                            ],
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Material(
                          color: colorScheme.secondaryContainer,
                          shape: const StadiumBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: _scrollDownABit,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: colorScheme.onSecondaryContainer,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'Scroll down for more',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: colorScheme
                                                .onSecondaryContainer,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
