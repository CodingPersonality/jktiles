import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../catalog/domain/tile_product.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../../catalog/presentation/widgets/tile_swatch_preview.dart';
import '../../inquiry/presentation/inquiry_providers.dart';
import '../domain/tile_calculation.dart';
import 'calculator_providers.dart';

/// Multi-Room Tile & Box Calculator (Calculator Pro) following the Terra Atelier
/// design system across Android & iOS phones and tablets.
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
              child: Text(
                'Select Catalog Material',
                style: Theme.of(sheetContext).textTheme.headlineMedium,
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
        initialMode: calc.useDimensions,
        initialUnit: calc.unit,
        nextIndex: calc.nextRoomSeq,
      ),
    );

    if (result == null) return;
    ref.read(calculatorControllerProvider.notifier).addRoom(
          name: result.name,
          roomType: result.roomType,
          spaceType: result.spaceType,
          useDimensions: result.useDimensions,
          unit: result.unit,
          length: result.length,
          width: result.width,
          directArea: result.directArea,
          deduction: result.deduction,
        );
  }

  void _shareSpec(BuildContext context) {
    final calc = ref.read(calculatorControllerProvider);
    final result = ref.read(calculatorResultProvider);
    final companions = ref.read(companionMaterialsProvider);
    final isDealer = ref.read(authControllerProvider)?.isDealer ?? false;

    final spec = _buildShareSpecText(
      calc: calc,
      result: result,
      companions: companions,
      isDealer: isDealer,
    );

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
                'Project Estimate Spec',
                style: Theme.of(sheetContext).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppConstants.gutterMd),
              TerraCard(
                tone: TerraCardTone.container,
                padding: const EdgeInsets.all(AppConstants.gutterMd),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      spec,
                      style: TerraTypography.monoSm(
                        sheetContext,
                        color: Theme.of(sheetContext).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.gutterLg),
              FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: spec));
                  if (sheetContext.mounted) {
                    Navigator.of(sheetContext).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Project specification copied'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy Specification'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _buildShareSpecText({
    required CalculatorState calc,
    required TileCalculationResult result,
    required CompanionMaterialsEstimate companions,
    required bool isDealer,
  }) {
    final buffer = StringBuffer()
      ..writeln('JK Tiles & Ceramics — Project Estimate')
      ..writeln(
        calc.selectedTile != null
            ? 'Material: ${calc.selectedTile!.name} (${calc.selectedTile!.sku})'
            : 'Material Size: ${calc.activePreset.label}',
      )
      ..writeln('Spaces (${calc.rooms.length}):');
    for (final room in calc.rooms) {
      buffer.writeln(
        '- ${room.name} [${room.spaceType.label}]: '
        '${TerraFormat.sqFt(room.netAreaSqFt)} '
        '(${room.netAreaSqM.toStringAsFixed(2)} m²)',
      );
    }
    buffer
      ..writeln('---')
      ..writeln('Combined Net Area: ${TerraFormat.sqFt(result.netAreaSqFt)}')
      ..writeln(
        'With ${calc.wastagePercent.toStringAsFixed(0)}% Wastage: '
        '${TerraFormat.sqFt(result.areaWithWastageSqFt)}',
      )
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final calc = ref.watch(calculatorControllerProvider);
    final result = ref.watch(calculatorResultProvider);
    final companions = ref.watch(companionMaterialsProvider);
    final catalogTiles =
        ref.watch(catalogTilesProvider).value ?? const <TileProduct>[];
    final isDealer = ref.watch(authControllerProvider)?.isDealer ?? false;
    final notifier = ref.read(calculatorControllerProvider.notifier);

    return AdaptiveScaffold(
      title: 'Tile & Box Calculator',
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: AppConstants.gutterSm),
          child: TerraStatusPill(
            label: '${calc.rooms.length} ${calc.rooms.length == 1 ? 'Space' : 'Spaces'}',
            tone: TerraPillTone.tertiary,
            icon: Icons.layers_outlined,
          ),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MaterialSectionCard(
            calc: calc,
            catalogTiles: catalogTiles,
            isDealer: isDealer,
            onPickTile: () => _pickCatalogTile(context),
            onSelectCatalogTile: notifier.selectTile,
            onSelectPreset: notifier.setPresetIndex,
          ),
          const SizedBox(height: AppConstants.sectionGap),
          _RoomsSectionHeader(
            roomCount: calc.rooms.length,
            onAddRoom: () => _openAddRoomDialog(context),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final preset in const [
                  ('Bathroom 6×8 ft', 6.0, 8.0),
                  ('Kitchen 10×10 ft', 10.0, 10.0),
                  ('Bedroom 12×12 ft', 12.0, 12.0),
                  ('Living 16×20 ft', 16.0, 20.0),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: AppConstants.gutterSm),
                    child: ActionChip(
                      label: Text(preset.$1),
                      onPressed: () => notifier.applyRoomPreset(
                        lengthFt: preset.$2,
                        widthFt: preset.$3,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          _ModeAndUnitBar(
            useDimensions: calc.useDimensions,
            unit: calc.unit,
            onModeChanged: notifier.setUseDimensions,
            onUnitChanged: notifier.setUnit,
          ),
          const SizedBox(height: AppConstants.gutterMd),
          for (var i = 0; i < calc.rooms.length; i++) ...[
            _RoomEditorCard(
              key: ValueKey(calc.rooms[i].id),
              room: calc.rooms[i],
              canRemove: calc.rooms.length > 1,
              onRemove: () => notifier.removeRoom(calc.rooms[i].id),
              onChanged: ({name, length, width, directArea, deduction}) {
                notifier.updateRoomValues(
                  calc.rooms[i].id,
                  name: name,
                  length: length,
                  width: width,
                  directArea: directArea,
                  deduction: deduction,
                );
              },
            ),
            if (i < calc.rooms.length - 1)
              const SizedBox(height: AppConstants.gutterMd),
          ],
          const SizedBox(height: AppConstants.sectionGap),
          _WastageSectionCard(
            wastagePercent: calc.wastagePercent,
            onChanged: notifier.setWastage,
          ),
          if (result.boxesNeeded > 0) ...[
            const SizedBox(height: AppConstants.gutterLg),
            _CompanionMaterialsCard(companions: companions),
          ],
          const SizedBox(height: AppConstants.sectionGap),
          TerraCard(
            tone: TerraCardTone.container,
            padding: const EdgeInsets.all(AppConstants.gutterLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Estimated Requirement',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    if (calc.rooms.length > 1) ...[
                      const SizedBox(width: AppConstants.gutterSm),
                      TerraMonoBadge(text: '${calc.rooms.length} ROOMS'),
                    ],
                  ],
                ),
                const SizedBox(height: AppConstants.gutterMd),
                Row(
                  children: [
                    Expanded(
                      child: TerraCard(
                        tone: TerraCardTone.secondary,
                        borderColor: colorScheme.primary.withValues(alpha: 0.28),
                        padding: const EdgeInsets.all(AppConstants.gutterMd),
                        child: _ResultStat(
                          label: 'Boxes Needed',
                          value: '${result.boxesNeeded}',
                          highlight: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppConstants.gutterMd),
                    Expanded(
                      child: TerraCard(
                        tone: TerraCardTone.lowest,
                        padding: const EdgeInsets.all(AppConstants.gutterMd),
                        child: _ResultStat(
                          label: result.estimatedPrice != null
                              ? (isDealer ? 'Dealer Total' : 'Project Total')
                              : 'Total Tiles',
                          value: result.estimatedPrice != null
                              ? TerraFormat.inr(
                                  result.estimatedPrice!,
                                  decimals: 0,
                                )
                              : '${result.totalTilesNeeded}',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppConstants.gutterLg),
                const Divider(height: 1),
                const SizedBox(height: AppConstants.gutterMd),
                _BreakdownRow(
                  label: 'Net Room Area',
                  value: TerraFormat.sqFt(result.netAreaSqFt),
                  secondaryValue: '${result.netAreaSqM.toStringAsFixed(2)} m²',
                ),
                const SizedBox(height: AppConstants.gutterSm),
                _BreakdownRow(
                  label:
                      'With ${calc.wastagePercent.toStringAsFixed(0)}% Wastage',
                  value: TerraFormat.sqFt(result.areaWithWastageSqFt),
                  secondaryValue:
                      '${result.areaWithWastageSqM.toStringAsFixed(2)} m²',
                ),
                const SizedBox(height: AppConstants.gutterSm),
                _BreakdownRow(
                  label: 'Supplied Box Coverage',
                  value:
                      '${TerraFormat.sqFt(result.actualCoveredSqFt)} (${result.totalTilesNeeded} tiles)',
                ),
                if (result.estimatedPrice != null) ...[
                  const SizedBox(height: AppConstants.gutterSm),
                  _BreakdownRow(
                    label: isDealer
                        ? 'Est. Dealer Trade Total'
                        : 'Est. Material Cost (MRP)',
                    value: TerraFormat.inr(result.estimatedPrice!),
                    emphasize: true,
                  ),
                ],
                const SizedBox(height: AppConstants.gutterLg),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: (calc.selectedTile != null && result.boxesNeeded > 0)
                          ? FilledButton.icon(
                              onPressed: () {
                                ref
                                    .read(inquiryItemsProvider.notifier)
                                    .addTile(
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
                                      onPressed: () =>
                                          context.go(AppConstants.inquiryRoute),
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.add_shopping_cart_rounded,
                                size: 18,
                              ),
                              label: Text(
                                'Add ${result.boxesNeeded} Boxes',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            )
                          : FilledButton.icon(
                              onPressed: () => _pickCatalogTile(context),
                              icon: const Icon(Icons.grid_view_rounded, size: 18),
                              label: const Text(
                                'Pick Tile for Quote',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                    ),
                    const SizedBox(width: AppConstants.gutterSm),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        onPressed: () => _shareSpec(context),
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                        label: const Text(
                          'Share Spec',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MaterialSectionCard extends StatelessWidget {
  const _MaterialSectionCard({
    required this.calc,
    required this.catalogTiles,
    required this.isDealer,
    required this.onPickTile,
    required this.onSelectCatalogTile,
    required this.onSelectPreset,
  });

  final CalculatorState calc;
  final List<TileProduct> catalogTiles;
  final bool isDealer;
  final VoidCallback onPickTile;
  final void Function(TileProduct?) onSelectCatalogTile;
  final void Function(int) onSelectPreset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tile = calc.selectedTile;
    final quickSkus = catalogTiles.take(5).toList();

    return TerraCard(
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
                label: Text(tile == null ? 'Pick Tile' : 'Change'),
              ),
            ],
          ),
          if (quickSkus.isNotEmpty) ...[
            const SizedBox(height: AppConstants.gutterMd),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: AppConstants.gutterSm),
                    child: ChoiceChip(
                      label: const Text('Standard Size'),
                      selected: tile == null,
                      onSelected: (_) => onSelectCatalogTile(null),
                    ),
                  ),
                  for (final candidate in quickSkus)
                    Padding(
                      padding: const EdgeInsets.only(
                        right: AppConstants.gutterSm,
                      ),
                      child: ChoiceChip(
                        label: Text(candidate.name),
                        selected: tile?.id == candidate.id,
                        onSelected: (_) => onSelectCatalogTile(candidate),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppConstants.gutterMd),
          if (tile != null)
            Container(
              padding: const EdgeInsets.all(AppConstants.gutterMd),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: TileSwatchPreview(
                      tile: tile,
                      height: 64,
                      borderRadius: AppConstants.radiusSm,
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
                            TerraStatusPill(
                              label: tile.inStock ? 'In Stock' : 'Made to Order',
                              tone: tile.inStock
                                  ? TerraPillTone.success
                                  : TerraPillTone.warning,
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
            )
          else
            DropdownButtonFormField<int>(
              initialValue: calc.presetIndex,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Standard Tile Packing Size',
              ),
              selectedItemBuilder: (context) => [
                for (var i = 0; i < TilePresetSize.defaults.length; i++)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      TerraFormat.formatSizeLabel(
                        TilePresetSize.defaults[i].label,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              items: [
                for (var i = 0; i < TilePresetSize.defaults.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      TerraFormat.formatSizeLabel(
                        TilePresetSize.defaults[i].label,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) onSelectPreset(value);
              },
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
                'ROOMS & DEDUCTIONS',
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
        ActionChip(
          backgroundColor: colorScheme.secondaryContainer,
          side: BorderSide(color: colorScheme.outlineVariant),
          avatar: Icon(
            Icons.add_rounded,
            size: 16,
            color: colorScheme.onSecondaryContainer,
          ),
          label: Text(
            'Add Room',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSecondaryContainer,
            ),
          ),
          onPressed: onAddRoom,
        ),
      ],
    );
  }
}

class _ModeAndUnitBar extends StatelessWidget {
  const _ModeAndUnitBar({
    required this.useDimensions,
    required this.unit,
    required this.onModeChanged,
    required this.onUnitChanged,
  });

  final bool useDimensions;
  final AreaUnit unit;
  final ValueChanged<bool> onModeChanged;
  final ValueChanged<AreaUnit> onUnitChanged;

  @override
  Widget build(BuildContext context) {
    return TerraCard(
      padding: const EdgeInsets.all(AppConstants.gutterSm),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 460;
          final modeSeg = SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('L × W')),
              ButtonSegment(value: false, label: Text('Total Area')),
            ],
            selected: {useDimensions},
            onSelectionChanged: (sel) => onModeChanged(sel.first),
          );
          final unitSeg = SegmentedButton<AreaUnit>(
            showSelectedIcon: false,
            segments: [
              for (final u in AreaUnit.values)
                ButtonSegment(value: u, label: Text(u.label)),
            ],
            selected: {unit},
            onSelectionChanged: (sel) => onUnitChanged(sel.first),
          );

          if (isWide) {
            return Row(
              children: [
                Expanded(child: modeSeg),
                const SizedBox(width: AppConstants.gutterSm),
                Expanded(child: unitSeg),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              modeSeg,
              const SizedBox(height: AppConstants.gutterSm),
              unitSeg,
            ],
          );
        },
      ),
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
    double? length,
    double? width,
    double? directArea,
    double? deduction,
  }) onChanged;

  @override
  State<_RoomEditorCard> createState() => _RoomEditorCardState();
}

class _RoomEditorCardState extends State<_RoomEditorCard> {
  late final TextEditingController _nameController;
  late final TextEditingController _lenController;
  late final TextEditingController _widController;
  late final TextEditingController _areaController;
  late final TextEditingController _deductController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.room.name);
    _lenController = TextEditingController(text: _fmtNum(widget.room.length));
    _widController = TextEditingController(text: _fmtNum(widget.room.width));
    _areaController =
        TextEditingController(text: _fmtNum(widget.room.directArea));
    _deductController =
        TextEditingController(text: _fmtNum(widget.room.deduction));
  }

  @override
  void didUpdateWidget(covariant _RoomEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.room.unit != widget.room.unit ||
        oldWidget.room.useDimensions != widget.room.useDimensions ||
        oldWidget.room.length != widget.room.length &&
            _parse( _lenController.text) != widget.room.length) {
      _syncController(_lenController, widget.room.length);
    }
    if (oldWidget.room.unit != widget.room.unit ||
        oldWidget.room.width != widget.room.width &&
            _parse(_widController.text) != widget.room.width) {
      _syncController(_widController, widget.room.width);
    }
    if (oldWidget.room.unit != widget.room.unit ||
        oldWidget.room.useDimensions != widget.room.useDimensions ||
        oldWidget.room.directArea != widget.room.directArea &&
            _parse(_areaController.text) != widget.room.directArea) {
      _syncController(_areaController, widget.room.directArea);
    }
    if (oldWidget.room.unit != widget.room.unit ||
        oldWidget.room.deduction != widget.room.deduction &&
            _parse(_deductController.text) != widget.room.deduction) {
      _syncController(_deductController, widget.room.deduction);
    }
    if (oldWidget.room.name != widget.room.name &&
        _nameController.text != widget.room.name) {
      _nameController.text = widget.room.name;
    }
  }

  void _syncController(TextEditingController ctrl, double val) {
    final nextText = _fmtNum(val);
    if (ctrl.text != nextText) {
      ctrl.text = nextText;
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
    _lenController.dispose();
    _widController.dispose();
    _areaController.dispose();
    _deductController.dispose();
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
    final numStyle = TerraTypography.tabular(
      theme.textTheme.titleSmall,
    );

    InputDecoration compactField(String label) => InputDecoration(
          labelText: label,
          filled: true,
          fillColor: colorScheme.surfaceContainerLow,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 12,
          ),
        );

    return TerraCard(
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
                    contentPadding: EdgeInsets.symmetric(vertical: 4),
                  ),
                  onChanged: (v) => widget.onChanged(name: v),
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              TerraStatusPill(
                label: room.spaceType.label,
                tone: TerraPillTone.neutral,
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
          if (room.useDimensions)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _lenController,
                    style: numStyle,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    decoration: compactField(
                      'Length (${room.unit.lengthSuffix})',
                    ),
                    onChanged: (v) => widget.onChanged(length: _parse(v)),
                  ),
                ),
                const SizedBox(width: AppConstants.gutterSm),
                Expanded(
                  child: TextField(
                    controller: _widController,
                    style: numStyle,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    decoration: compactField(
                      'Breadth (${room.unit.lengthSuffix})',
                    ),
                    onChanged: (v) => widget.onChanged(width: _parse(v)),
                  ),
                ),
                const SizedBox(width: AppConstants.gutterSm),
                Expanded(
                  child: TextField(
                    controller: _deductController,
                    style: numStyle,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    decoration: compactField(
                      'Deduct (${room.unit.areaSuffix})',
                    ),
                    onChanged: (v) => widget.onChanged(deduction: _parse(v)),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _areaController,
                    style: numStyle,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    decoration: compactField(
                      'Total Area (${room.unit.areaSuffix})',
                    ),
                    onChanged: (v) => widget.onChanged(directArea: _parse(v)),
                  ),
                ),
                const SizedBox(width: AppConstants.gutterSm),
                Expanded(
                  child: TextField(
                    controller: _deductController,
                    style: numStyle,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    decoration: compactField(
                      'Deduct (${room.unit.areaSuffix})',
                    ),
                    onChanged: (v) => widget.onChanged(deduction: _parse(v)),
                  ),
                ),
              ],
            ),
          const SizedBox(height: AppConstants.gutterMd),
          const Divider(height: 1),
          const SizedBox(height: AppConstants.gutterSm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Net Room Area',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Flexible(
                child: Text(
                  '${TerraFormat.sqFt(room.netAreaSqFt)} · ${room.netAreaSqM.toStringAsFixed(2)} m²',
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

class _WastageSectionCard extends StatelessWidget {
  const _WastageSectionCard({
    required this.wastagePercent,
    required this.onChanged,
  });

  final double wastagePercent;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Cutting & Breakage Wastage',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              TerraMonoBadge(
                text: '${wastagePercent.toStringAsFixed(0)}%',
                backgroundColor: colorScheme.secondaryContainer,
                foregroundColor: colorScheme.onSecondaryContainer,
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0) const SizedBox(width: AppConstants.gutterXs),
                Expanded(
                  child: ChoiceChip(
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    label: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${i * 5}%',
                          style: const TextStyle(
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    selected: wastagePercent == i * 5.0,
                    onSelected: (_) => onChanged(i * 5.0),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _CompanionMaterialsCard extends StatelessWidget {
  const _CompanionMaterialsCard({required this.companions});

  final CompanionMaterialsEstimate companions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return TerraCard(
      tone: TerraCardTone.lowest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COMPANION MATERIALS',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: AppConstants.gutterSm),
          Row(
            children: [
              Expanded(
                child: _CompanionStat(
                  label: 'Tile Adhesive',
                  value: '${companions.adhesiveBags} Bags',
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: _CompanionStat(
                  label: 'Tile Grout',
                  value: '${companions.groutKg} kg',
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: _CompanionStat(
                  label: 'Spacers',
                  value: '${companions.spacerPacks} Packs',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompanionStat extends StatelessWidget {
  const _CompanionStat({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppConstants.gutterSm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TerraTypography.tabular(theme.textTheme.titleSmall),
          ),
        ],
      ),
    );
  }
}

class _NewRoomInput {
  const _NewRoomInput({
    required this.name,
    required this.roomType,
    required this.spaceType,
    required this.useDimensions,
    required this.unit,
    required this.length,
    required this.width,
    required this.directArea,
    required this.deduction,
  });

  final String name;
  final String roomType;
  final SpaceSurfaceType spaceType;
  final bool useDimensions;
  final AreaUnit unit;
  final double length;
  final double width;
  final double directArea;
  final double deduction;
}

class _AddRoomDialog extends StatefulWidget {
  const _AddRoomDialog({
    required this.initialMode,
    required this.initialUnit,
    required this.nextIndex,
  });

  final bool initialMode;
  final AreaUnit initialUnit;
  final int nextIndex;

  @override
  State<_AddRoomDialog> createState() => _AddRoomDialogState();
}

class _AddRoomDialogState extends State<_AddRoomDialog> {
  String _roomType = 'None';
  SpaceSurfaceType _spaceType = SpaceSurfaceType.floor;
  late bool _useDimensions;
  late AreaUnit _unit;

  late final TextEditingController _lenCtrl;
  late final TextEditingController _widCtrl;
  late final TextEditingController _deductCtrl;
  late final TextEditingController _totalAreaCtrl;

  @override
  void initState() {
    super.initState();
    _useDimensions = widget.initialMode;
    _unit = widget.initialUnit;
    final isMetric = _unit == AreaUnit.meters;
    _lenCtrl = TextEditingController(text: isMetric ? '3.66' : '12');
    _widCtrl = TextEditingController(text: isMetric ? '3.05' : '10');
    _deductCtrl = TextEditingController(text: '0');
    _totalAreaCtrl = TextEditingController(text: isMetric ? '11.15' : '120');
  }

  @override
  void dispose() {
    _lenCtrl.dispose();
    _widCtrl.dispose();
    _deductCtrl.dispose();
    _totalAreaCtrl.dispose();
    super.dispose();
  }

  double _parse(String v) => mathMax0(double.tryParse(v.trim()) ?? 0.0);

  double mathMax0(double v) => (v.isNaN || v < 0) ? 0.0 : v;

  void _switchUnit(AreaUnit nextUnit) {
    if (nextUnit == _unit) return;
    const ftToM = 0.3048;
    final toMetric = nextUnit == AreaUnit.meters;
    final lenFactor = toMetric ? ftToM : (1.0 / ftToM);
    final areaFactor = toMetric
        ? (1.0 / AppConstants.sqMetersToSqFeet)
        : AppConstants.sqMetersToSqFeet;

    String convert(String raw, double factor) {
      final val = _parse(raw) * factor;
      return double.parse(val.toStringAsFixed(2)).toString();
    }

    setState(() {
      _unit = nextUnit;
      _lenCtrl.text = convert(_lenCtrl.text, lenFactor);
      _widCtrl.text = convert(_widCtrl.text, lenFactor);
      _deductCtrl.text = convert(_deductCtrl.text, areaFactor);
      _totalAreaCtrl.text = convert(_totalAreaCtrl.text, areaFactor);
    });
  }

  void _switchMode(bool nextUseDimensions) {
    if (nextUseDimensions == _useDimensions) return;
    setState(() {
      if (!nextUseDimensions) {
        final gross = _parse(_lenCtrl.text) * _parse(_widCtrl.text);
        _totalAreaCtrl.text = double.parse(gross.toStringAsFixed(2)).toString();
      }
      _useDimensions = nextUseDimensions;
    });
  }

  Future<void> _pickRoomType(BuildContext context) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.all(AppConstants.gutterLg),
          itemCount: CalculatorRoomTypeCatalog.types.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final type = CalculatorRoomTypeCatalog.types[index];
            final selected = type == _roomType;
            return ListTile(
              title: Text(type),
              trailing: selected
                  ? Icon(
                      Icons.check_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    )
                  : null,
              onTap: () => Navigator.of(sheetContext).pop(type),
            );
          },
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() => _roomType = chosen);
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
              const SizedBox(height: AppConstants.gutterMd),
              Text('Space Type', style: theme.textTheme.labelMedium),
              const SizedBox(height: AppConstants.gutterXs),
              Wrap(
                spacing: AppConstants.gutterXs,
                runSpacing: AppConstants.gutterXs,
                children: [
                  for (final st in SpaceSurfaceType.values)
                    ChoiceChip(
                      label: Text(st.label),
                      selected: _spaceType == st,
                      onSelected: (_) => setState(() => _spaceType = st),
                    ),
                ],
              ),
              const SizedBox(height: AppConstants.gutterMd),
              Text('Measurement', style: theme.textTheme.labelMedium),
              const SizedBox(height: AppConstants.gutterXs),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('L × W')),
                      selected: _useDimensions,
                      onSelected: (_) => _switchMode(true),
                    ),
                  ),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Total Area')),
                      selected: !_useDimensions,
                      onSelected: (_) => _switchMode(false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.gutterMd),
              Text('Unit', style: theme.textTheme.labelMedium),
              const SizedBox(height: AppConstants.gutterXs),
              Row(
                children: [
                  for (var i = 0; i < AreaUnit.values.length; i++) ...[
                    if (i > 0) const SizedBox(width: AppConstants.gutterSm),
                    Expanded(
                      child: ChoiceChip(
                        label: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(AreaUnit.values[i].label),
                          ),
                        ),
                        selected: _unit == AreaUnit.values[i],
                        onSelected: (_) => _switchUnit(AreaUnit.values[i]),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppConstants.gutterMd),
              if (_useDimensions)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _lenCtrl,
                        style: TerraTypography.tabular(theme.textTheme.bodyMedium),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*'),
                          ),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Len (${_unit.lengthSuffix})',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppConstants.gutterXs),
                    Expanded(
                      child: TextField(
                        controller: _widCtrl,
                        style: TerraTypography.tabular(theme.textTheme.bodyMedium),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*'),
                          ),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Wid (${_unit.lengthSuffix})',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppConstants.gutterXs),
                    Expanded(
                      child: TextField(
                        controller: _deductCtrl,
                        style: TerraTypography.tabular(theme.textTheme.bodyMedium),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*'),
                          ),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Deduct',
                        ),
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _totalAreaCtrl,
                        style: TerraTypography.tabular(theme.textTheme.bodyMedium),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*'),
                          ),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Area (${_unit.areaSuffix})',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppConstants.gutterSm),
                    Expanded(
                      child: TextField(
                        controller: _deductCtrl,
                        style: TerraTypography.tabular(theme.textTheme.bodyMedium),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*'),
                          ),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Deduct (${_unit.areaSuffix})',
                        ),
                      ),
                    ),
                  ],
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
                          final resolvedName = _roomType == 'None'
                              ? 'Room ${widget.nextIndex}'
                              : _roomType.replaceAll(RegExp(r'\s*Tiles$'), '');
                          Navigator.of(context).pop(
                            _NewRoomInput(
                              name: resolvedName,
                              roomType: _roomType,
                              spaceType: _spaceType,
                              useDimensions: _useDimensions,
                              unit: _unit,
                              length: _parse(_lenCtrl.text),
                              width: _parse(_widCtrl.text),
                              directArea: _parse(_totalAreaCtrl.text),
                              deduction: _parse(_deductCtrl.text),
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

class _ResultStat extends StatelessWidget {
  const _ResultStat({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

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
          style: theme.textTheme.labelMedium?.copyWith(
            color: highlight
                ? colorScheme.onSecondaryContainer
                : colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppConstants.gutterXs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TerraTypography.tabular(
              theme.textTheme.displayMedium?.copyWith(
                color: highlight
                    ? colorScheme.primary
                    : colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.value,
    this.secondaryValue,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final String? secondaryValue;
  final bool emphasize;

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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                textAlign: TextAlign.end,
                style: TerraTypography.tabular(
                  theme.textTheme.titleSmall?.copyWith(
                    color: emphasize
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
              if (secondaryValue != null)
                Text(
                  secondaryValue!,
                  textAlign: TextAlign.end,
                  style: TerraTypography.tabular(theme.textTheme.bodySmall),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
