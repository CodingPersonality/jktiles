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
import '../../inquiry/presentation/inquiry_providers.dart';
import '../domain/tile_calculation.dart';
import 'calculator_providers.dart';

/// Multi-Room Tile, Deduction & Box Calculator styled in Terra Atelier.
class CalculatorScreen extends ConsumerStatefulWidget {
  const CalculatorScreen({super.key});

  @override
  ConsumerState<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends ConsumerState<CalculatorScreen> {
  Future<void> _pickCatalogTile(BuildContext context) async {
    final tiles = ref.read(catalogTilesProvider).value ?? const <TileProduct>[];
    final notifier = ref.read(calculatorControllerProvider.notifier);

    final selection = await showModalBottomSheet<Object?>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (context, scrollController) => SafeArea(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(AppConstants.gutterLg),
            children: [
              Text(
                'Select Material or Size',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppConstants.gutterMd),
              if (tiles.isNotEmpty) ...[
                Text(
                  'SHOWROOM CATALOG SKUS',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                const SizedBox(height: AppConstants.gutterSm),
                for (var i = 0; i < tiles.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: _TileMiniSwatch(
                      primaryHex: tiles[i].primaryColorHex,
                      veinHex: tiles[i].veinColorHex,
                    ),
                    title: Text(tiles[i].name),
                    subtitle: Text(
                      '${tiles[i].sku} · ${TerraFormat.dimensionsMm(tiles[i].widthMm, tiles[i].heightMm)} · ${TerraFormat.sqFt(tiles[i].coverageSqFtPerBox)}/box',
                      style: TerraTypography.tabular(
                        Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    trailing: TerraStatusPill(
                      label: tiles[i].inStock ? 'In Stock' : 'Order',
                      tone: tiles[i].inStock
                          ? TerraPillTone.success
                          : TerraPillTone.warning,
                    ),
                    onTap: () => Navigator.of(sheetContext).pop(tiles[i]),
                  ),
                ],
                const SizedBox(height: AppConstants.gutterLg),
              ],
              Text(
                'STANDARD PACKING SIZES',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
              const SizedBox(height: AppConstants.gutterSm),
              for (var i = 0; i < TilePresetSize.defaults.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor:
                        Theme.of(context).colorScheme.secondaryContainer,
                    child: Icon(
                      Icons.aspect_ratio_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                    ),
                  ),
                  title: Text(TilePresetSize.defaults[i].label),
                  subtitle: Text(
                    '${TerraFormat.sqFt(TilePresetSize.defaults[i].coverageSqFtPerBox)} / box',
                    style: TerraTypography.tabular(
                      Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(i),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (selection is TileProduct) {
      notifier.selectTile(selection);
    } else if (selection is int) {
      notifier.setPresetIndex(selection);
    }
  }

  Future<void> _shareSpec({
    required CalculatorState calc,
    required TileCalculationResult result,
    required bool isDealer,
  }) async {
    final materialLabel = calc.selectedTile != null
        ? '${calc.selectedTile!.name} (${calc.selectedTile!.sku})'
        : calc.activePreset.label;
    final buffer = StringBuffer()
      ..writeln('JK Tiles & Ceramics — Project Calculation Spec')
      ..writeln('Material: $materialLabel')
      ..writeln('Unit: ${calc.unit.label} | Wastage: ${calc.wastagePercent.toStringAsFixed(0)}%')
      ..writeln('---');
    for (final room in calc.rooms) {
      final areaLabel = room.useDimensions
          ? '${room.length} × ${room.width} ${calc.unit.lengthSuffix}'
          : '${room.directArea} ${calc.unit.areaSuffix}';
      final deductText =
          room.deductSqFt > 0 ? ', deduct ${TerraFormat.sqFt(room.deductSqFt)}' : '';
      buffer.writeln(
        '• ${room.name} (${room.surfaceType.label}): $areaLabel$deductText -> Net ${TerraFormat.sqFt(room.netAreaSqFt(calc.unit))}',
      );
    }
    buffer
      ..writeln('---')
      ..writeln('Combined Net Area: ${TerraFormat.sqFt(result.netAreaSqFt)}')
      ..writeln('With Wastage: ${TerraFormat.sqFt(result.areaWithWastageSqFt)}')
      ..writeln('Total Boxes Needed: ${result.boxesNeeded} (${result.totalTilesNeeded} tiles, ${TerraFormat.sqFt(result.actualCoveredSqFt)})');
    if (result.estimatedPrice != null) {
      buffer.writeln(
        '${isDealer ? 'Est. Dealer Total' : 'Est. Project Total'}: ${TerraFormat.inr(result.estimatedPrice!)}',
      );
    }
    if (result.boxesNeeded > 0) {
      buffer.writeln(
        'Est. Setting Materials: ${result.adhesiveBags} Adhesive Bags · ${result.groutKg} kg Grout · ${result.spacerPacks} Spacer Packs',
      );
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Project specification copied to clipboard'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final calc = ref.watch(calculatorControllerProvider);
    final result = ref.watch(calculatorResultProvider);
    final isDealer = ref.watch(authControllerProvider)?.isDealer ?? false;
    final tiles = ref.watch(catalogTilesProvider).value ?? const <TileProduct>[];

    return AdaptiveScaffold(
      title: 'Tile & Box Calculator',
      actions: const [
        Padding(
          padding: EdgeInsets.only(right: AppConstants.gutterSm),
          child: TerraStatusPill(
            label: 'Multi-Room',
            tone: TerraPillTone.tertiary,
            icon: Icons.layers_outlined,
          ),
        ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= AppConstants.mediumBreakpoint;
          final inputsColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MaterialSelectionCard(
                calc: calc,
                catalogTiles: tiles,
                isDealer: isDealer,
                onOpenPicker: () => _pickCatalogTile(context),
              ),
              const SizedBox(height: AppConstants.gutterLg),
              _SpacesSection(calc: calc),
              const SizedBox(height: AppConstants.gutterLg),
              _WastageCard(wastagePercent: calc.wastagePercent),
            ],
          );

          final summaryCard = _ProjectSummaryCard(
            calc: calc,
            result: result,
            isDealer: isDealer,
            onPickTile: () => _pickCatalogTile(context),
            onShareSpec: () => _shareSpec(
              calc: calc,
              result: result,
              isDealer: isDealer,
            ),
          );

          if (!isWide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                inputsColumn,
                const SizedBox(height: AppConstants.gutterLg),
                summaryCard,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: inputsColumn),
              const SizedBox(width: AppConstants.gutterXl),
              Expanded(flex: 2, child: summaryCard),
            ],
          );
        },
      ),
    );
  }
}

class _MaterialSelectionCard extends ConsumerWidget {
  const _MaterialSelectionCard({
    required this.calc,
    required this.catalogTiles,
    required this.isDealer,
    required this.onOpenPicker,
  });

  final CalculatorState calc;
  final List<TileProduct> catalogTiles;
  final bool isDealer;
  final VoidCallback onOpenPicker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final notifier = ref.read(calculatorControllerProvider.notifier);
    final selectedTile = calc.selectedTile;
    final preset = calc.activePreset;
    final quickTiles = catalogTiles.take(5).toList();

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
                onPressed: onOpenPicker,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: const Text('Pick Tile'),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppConstants.gutterSm),
                  child: ChoiceChip(
                    label: Text(preset.shortLabel),
                    selected: selectedTile == null,
                    onSelected: (_) => notifier.selectTile(null),
                  ),
                ),
                for (final tile in quickTiles)
                  Padding(
                    padding: const EdgeInsets.only(right: AppConstants.gutterSm),
                    child: ChoiceChip(
                      label: Text(tile.name),
                      selected: selectedTile?.id == tile.id,
                      onSelected: (_) => notifier.selectTile(tile),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Container(
            padding: const EdgeInsets.all(AppConstants.gutterMd),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: selectedTile != null
                ? Row(
                    children: [
                      _TileMiniSwatch(
                        primaryHex: selectedTile.primaryColorHex,
                        veinHex: selectedTile.veinColorHex,
                        size: 56,
                      ),
                      const SizedBox(width: AppConstants.gutterMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: AppConstants.gutterSm,
                              runSpacing: AppConstants.gutterXs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                TerraMonoBadge(
                                  text: selectedTile.sku,
                                  foregroundColor: colorScheme.primary,
                                ),
                                TerraStatusPill(
                                  label: selectedTile.inStock
                                      ? 'In Stock'
                                      : 'Made to Order',
                                  tone: selectedTile.inStock
                                      ? TerraPillTone.success
                                      : TerraPillTone.warning,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              selectedTile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${TerraFormat.sqFt(selectedTile.coverageSqFtPerBox)}/box · '
                              '${selectedTile.tilesPerBox} pcs · '
                              '${TerraFormat.inr(selectedTile.priceForRole(isDealer: isDealer))}/sq.ft',
                              style: TerraTypography.tabular(
                                theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: colorScheme.secondaryContainer,
                          borderRadius:
                              BorderRadius.circular(AppConstants.radiusDefault),
                          border: Border.all(color: colorScheme.outlineVariant),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.aspect_ratio_rounded,
                          color: colorScheme.onSecondaryContainer,
                        ),
                      ),
                      const SizedBox(width: AppConstants.gutterMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: AppConstants.gutterSm,
                              runSpacing: AppConstants.gutterXs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                TerraMonoBadge(
                                  text:
                                      'STD-${preset.widthMm}X${preset.heightMm}',
                                  foregroundColor: colorScheme.primary,
                                ),
                                const TerraStatusPill(
                                  label: 'Standard Pack',
                                  tone: TerraPillTone.neutral,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              preset.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${TerraFormat.sqFt(preset.coverageSqFtPerBox)}/box · Tap Pick Tile for INR pricing',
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
        ],
      ),
    );
  }
}

class _SpacesSection extends ConsumerWidget {
  const _SpacesSection({required this.calc});

  final CalculatorState calc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final notifier = ref.read(calculatorControllerProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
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
                    'Project Spaces (${calc.rooms.length})',
                    style: theme.textTheme.headlineMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppConstants.gutterSm),
            ActionChip(
              backgroundColor: colorScheme.secondaryContainer,
              side: BorderSide.none,
              avatar: Icon(
                Icons.add_rounded,
                size: 18,
                color: colorScheme.onSecondaryContainer,
              ),
              label: Text(
                'Add Room',
                style: TextStyle(color: colorScheme.onSecondaryContainer),
              ),
              onPressed: notifier.addRoom,
            ),
          ],
        ),
        const SizedBox(height: AppConstants.gutterMd),
        SegmentedButton<AreaUnit>(
          segments: [
            for (final u in AreaUnit.values)
              ButtonSegment(value: u, label: Text(u.label)),
          ],
          selected: {calc.unit},
          onSelectionChanged: (sel) => notifier.setUnit(sel.first),
        ),
        const SizedBox(height: AppConstants.gutterSm),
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
        for (var i = 0; i < calc.rooms.length; i++) ...[
          if (i > 0) const SizedBox(height: AppConstants.gutterMd),
          _RoomCard(
            key: ValueKey(calc.rooms[i].id),
            room: calc.rooms[i],
            unit: calc.unit,
            canRemove: calc.rooms.length > 1,
          ),
        ],
      ],
    );
  }
}

class _RoomCard extends ConsumerStatefulWidget {
  const _RoomCard({
    super.key,
    required this.room,
    required this.unit,
    required this.canRemove,
  });

  final CalculatorRoom room;
  final AreaUnit unit;
  final bool canRemove;

  @override
  ConsumerState<_RoomCard> createState() => _RoomCardState();
}

class _RoomCardState extends ConsumerState<_RoomCard> {
  late final TextEditingController _nameController;
  late final TextEditingController _lenController;
  late final TextEditingController _widController;
  late final TextEditingController _areaController;
  late final TextEditingController _deductController;

  final _nameFocus = FocusNode();
  final _lenFocus = FocusNode();
  final _widFocus = FocusNode();
  final _areaFocus = FocusNode();
  final _deductFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.room.name);
    _lenController =
        TextEditingController(text: _formatInput(widget.room.length));
    _widController =
        TextEditingController(text: _formatInput(widget.room.width));
    _areaController =
        TextEditingController(text: _formatInput(widget.room.directArea));
    _deductController =
        TextEditingController(text: _formatInput(widget.room.deductSqFt));
  }

  @override
  void didUpdateWidget(covariant _RoomCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_nameFocus.hasFocus && _nameController.text != widget.room.name) {
      _nameController.text = widget.room.name;
    }
    if (!_lenFocus.hasFocus &&
        _parsePositive(_lenController.text) != widget.room.length) {
      _lenController.text = _formatInput(widget.room.length);
    }
    if (!_widFocus.hasFocus &&
        _parsePositive(_widController.text) != widget.room.width) {
      _widController.text = _formatInput(widget.room.width);
    }
    if (!_areaFocus.hasFocus &&
        _parsePositive(_areaController.text) != widget.room.directArea) {
      _areaController.text = _formatInput(widget.room.directArea);
    }
    if (!_deductFocus.hasFocus &&
        _parsePositive(_deductController.text) != widget.room.deductSqFt) {
      _deductController.text = _formatInput(widget.room.deductSqFt);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _lenController.dispose();
    _widController.dispose();
    _areaController.dispose();
    _deductController.dispose();
    _nameFocus.dispose();
    _lenFocus.dispose();
    _widFocus.dispose();
    _areaFocus.dispose();
    _deductFocus.dispose();
    super.dispose();
  }

  String _formatInput(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toString();
  }

  double _parsePositive(String value) {
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed.isNaN || parsed < 0) return 0.0;
    return parsed;
  }

  IconData _iconForRoom(RoomSurfaceType type) => switch (type) {
        RoomSurfaceType.floor => Icons.living_outlined,
        RoomSurfaceType.wallAndFloor => Icons.bathtub_outlined,
        RoomSurfaceType.wall => Icons.view_quilt_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final notifier = ref.read(calculatorControllerProvider.notifier);
    final room = widget.room;
    final netSqFt = room.netAreaSqFt(widget.unit);
    final decimalFormatter = FilteringTextInputFormatter.allow(
      RegExp(r'^\d*\.?\d*'),
    );

    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                _iconForRoom(room.surfaceType),
                size: 20,
                color: colorScheme.primary,
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: TextField(
                  controller: _nameController,
                  focusNode: _nameFocus,
                  style: theme.textTheme.titleMedium,
                  decoration: const InputDecoration(
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 4),
                  ),
                  onChanged: (v) => notifier.updateRoom(room.id, name: v),
                ),
              ),
              const SizedBox(width: AppConstants.gutterXs),
              InkWell(
                borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                onTap: () => notifier.cycleRoomSurfaceType(room.id),
                child: TerraStatusPill(
                  label: room.surfaceType.label,
                  tone: TerraPillTone.neutral,
                ),
              ),
              if (widget.canRemove) ...[
                const SizedBox(width: AppConstants.gutterXs),
                IconButton(
                  tooltip: 'Remove room',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onPressed: () => notifier.removeRoom(room.id),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppConstants.gutterSm),
          Row(
            children: [
              ChoiceChip(
                label: const Text('L × W'),
                selected: room.useDimensions,
                onSelected: (_) =>
                    notifier.updateRoom(room.id, useDimensions: true),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              ChoiceChip(
                label: const Text('Total Area'),
                selected: !room.useDimensions,
                onSelected: (_) =>
                    notifier.updateRoom(room.id, useDimensions: false),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          if (room.useDimensions)
            Row(
              children: [
                Expanded(
                  child: _RoomNumberField(
                    controller: _lenController,
                    focusNode: _lenFocus,
                    label: 'Length (${widget.unit.lengthSuffix})',
                    formatter: decimalFormatter,
                    onChanged: (v) => notifier.updateRoom(
                      room.id,
                      length: _parsePositive(v),
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.gutterSm),
                Expanded(
                  child: _RoomNumberField(
                    controller: _widController,
                    focusNode: _widFocus,
                    label: 'Width (${widget.unit.lengthSuffix})',
                    formatter: decimalFormatter,
                    onChanged: (v) => notifier.updateRoom(
                      room.id,
                      width: _parsePositive(v),
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.gutterSm),
                Expanded(
                  child: _RoomNumberField(
                    controller: _deductController,
                    focusNode: _deductFocus,
                    label: 'Deduct (sq.ft)',
                    formatter: decimalFormatter,
                    onChanged: (v) => notifier.updateRoom(
                      room.id,
                      deductSqFt: _parsePositive(v),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: _RoomNumberField(
                    controller: _areaController,
                    focusNode: _areaFocus,
                    label: 'Gross Area (${widget.unit.areaSuffix})',
                    formatter: decimalFormatter,
                    onChanged: (v) => notifier.updateRoom(
                      room.id,
                      directArea: _parsePositive(v),
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.gutterSm),
                Expanded(
                  child: _RoomNumberField(
                    controller: _deductController,
                    focusNode: _deductFocus,
                    label: 'Deduct (sq.ft)',
                    formatter: decimalFormatter,
                    onChanged: (v) => notifier.updateRoom(
                      room.id,
                      deductSqFt: _parsePositive(v),
                    ),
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
                  room.deductSqFt > 0
                      ? 'Net Area (after deduction)'
                      : 'Net Room Area',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Text(
                TerraFormat.sqFt(netSqFt),
                style: TerraTypography.tabular(theme.textTheme.titleSmall),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoomNumberField extends StatelessWidget {
  const _RoomNumberField({
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.formatter,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final TextInputFormatter formatter;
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
          style: theme.textTheme.labelSmall,
        ),
        const SizedBox(height: AppConstants.gutterXs),
        TextField(
          controller: controller,
          focusNode: focusNode,
          style: TerraTypography.tabular(
            theme.textTheme.titleSmall,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [formatter],
          decoration: InputDecoration(
            isDense: true,
            fillColor: colorScheme.surfaceContainerLow,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 12,
            ),
          ),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _WastageCard extends ConsumerWidget {
  const _WastageCard({required this.wastagePercent});

  final double wastagePercent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final notifier = ref.read(calculatorControllerProvider.notifier);

    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Cutting & Breakage Wastage',
                  style: theme.textTheme.bodyMedium,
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
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _WastagePillButton(
                    percent: i * 5.0,
                    selected: wastagePercent == i * 5.0,
                    onTap: () => notifier.setWastage(i * 5.0),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppConstants.gutterXs),
          Slider(
            min: 0,
            max: 25,
            divisions: 25,
            value: wastagePercent.clamp(0, 25),
            onChanged: (v) => notifier.setWastage(v.roundToDouble()),
          ),
        ],
      ),
    );
  }
}

class _WastagePillButton extends StatelessWidget {
  const _WastagePillButton({
    required this.percent,
    required this.selected,
    required this.onTap,
  });

  final double percent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: selected
          ? colorScheme.primary
          : colorScheme.surfaceContainerLowest,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? colorScheme.primary : colorScheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppConstants.minTouchTarget),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            '${percent.toStringAsFixed(0)}%',
            style: TerraTypography.tabular(
              theme.textTheme.labelMedium?.copyWith(
                color: selected ? colorScheme.onPrimary : colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectSummaryCard extends ConsumerWidget {
  const _ProjectSummaryCard({
    required this.calc,
    required this.result,
    required this.isDealer,
    required this.onPickTile,
    required this.onShareSpec,
  });

  final CalculatorState calc;
  final TileCalculationResult result;
  final bool isDealer;
  final VoidCallback onPickTile;
  final VoidCallback onShareSpec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TerraCard(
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
              TerraMonoBadge(
                text:
                    '${calc.rooms.length} ${calc.rooms.length == 1 ? 'SPACE' : 'SPACES'}',
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BOXES NEEDED',
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${result.boxesNeeded}',
                      style: TerraTypography.tabular(
                        theme.textTheme.displayMedium?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    Text(
                      'Boxes Needed',
                      style: theme.textTheme.bodySmall,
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
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      result.estimatedPrice != null
                          ? TerraFormat.inr(result.estimatedPrice!, decimals: 0)
                          : 'Pick SKU',
                      textAlign: TextAlign.end,
                      style: TerraTypography.tabular(
                        theme.textTheme.displayMedium,
                      ),
                    ),
                    Text(
                      result.estimatedPrice != null
                          ? (isDealer ? 'Dealer Trade Est.' : 'Material Est. (MRP)')
                          : 'Select tile for INR rate',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          const Divider(height: 1),
          const SizedBox(height: AppConstants.gutterMd),
          _BreakdownRow(
            label: 'Combined Net Area',
            value: TerraFormat.sqFt(result.netAreaSqFt),
          ),
          const SizedBox(height: AppConstants.gutterSm),
          _BreakdownRow(
            label: 'With ${calc.wastagePercent.toStringAsFixed(0)}% Pattern Wastage',
            value: TerraFormat.sqFt(result.areaWithWastageSqFt),
          ),
          const SizedBox(height: AppConstants.gutterSm),
          _BreakdownRow(
            label: 'Supplied Box Coverage',
            value:
                '${TerraFormat.sqFt(result.actualCoveredSqFt)} (${result.totalTilesNeeded} tiles)',
          ),
          if (result.boxesNeeded > 0) ...[
            const SizedBox(height: AppConstants.gutterMd),
            Container(
              padding: const EdgeInsets.all(AppConstants.gutterMd),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.build_circle_outlined,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(
                    child: Text(
                      'Setting Materials Est.: ${result.adhesiveBags} adhesive bags · '
                      '${result.groutKg} kg grout · ${result.spacerPacks} spacer packs',
                      style: TerraTypography.tabular(theme.textTheme.bodySmall),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppConstants.gutterLg),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    final tile = calc.selectedTile;
                    if (tile == null || result.boxesNeeded <= 0) {
                      onPickTile();
                      return;
                    }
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
                          onPressed: () =>
                              context.go(AppConstants.inquiryRoute),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                  label: Text(
                    calc.selectedTile != null && result.boxesNeeded > 0
                        ? 'Add to Quote'
                        : 'Select Tile',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onShareSpec,
                  icon: const Icon(Icons.share_outlined, size: 18),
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
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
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

class _TileMiniSwatch extends StatelessWidget {
  const _TileMiniSwatch({
    required this.primaryHex,
    required this.veinHex,
    this.size = 40,
  });

  final int primaryHex;
  final int veinHex;
  final double size;

  @override
  Widget build(BuildContext context) {
    final base = Color(primaryHex);
    final vein = Color(veinHex);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            base,
            Color.lerp(base, vein, 0.25) ?? base,
            Color.lerp(base, vein, 0.40) ?? vein,
          ],
        ),
      ),
    );
  }
}
