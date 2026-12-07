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

/// Tile Area & Box Calculator screen supporting feet/meters, wastage %,
/// and Terra Atelier tonal result panels with `tabular-nums` figures.
class CalculatorScreen extends ConsumerStatefulWidget {
  const CalculatorScreen({super.key});

  @override
  ConsumerState<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends ConsumerState<CalculatorScreen> {
  final _lengthController = TextEditingController(text: '12');
  final _widthController = TextEditingController(text: '10');
  final _areaController = TextEditingController(text: '120');

  @override
  void dispose() {
    _lengthController.dispose();
    _widthController.dispose();
    _areaController.dispose();
    super.dispose();
  }

  double _parsePositive(String value) {
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed.isNaN || parsed < 0) return 0.0;
    return parsed;
  }

  void _applyRoomPreset(double lengthFt, double widthFt) {
    _lengthController.text = lengthFt.toStringAsFixed(0);
    _widthController.text = widthFt.toStringAsFixed(0);
    ref
        .read(calculatorControllerProvider.notifier)
        .applyRoomPreset(lengthFt: lengthFt, widthFt: widthFt);
  }

  Future<void> _pickCatalogTile(BuildContext context) async {
    final tiles = ref.read(catalogTilesProvider).value ?? const <TileProduct>[];
    if (tiles.isEmpty) return;

    final chosen = await showModalBottomSheet<TileProduct>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.all(AppConstants.gutterLg),
          itemCount: tiles.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final tile = tiles[index];
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: Color(tile.primaryColorHex),
                child: Icon(
                  Icons.grid_on_rounded,
                  size: 18,
                  color: Color(tile.veinColorHex),
                ),
              ),
              title: Text(tile.name),
              subtitle: Text(
                '${TerraFormat.dimensionsMm(tile.widthMm, tile.heightMm)} • '
                '${TerraFormat.sqFt(tile.coverageSqFtPerBox)}/box',
              ),
              onTap: () => Navigator.of(context).pop(tile),
            );
          },
        ),
      ),
    );

    if (chosen != null) {
      ref.read(calculatorControllerProvider.notifier).selectTile(chosen);
    }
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
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TerraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        calc.selectedTile != null
                            ? 'Selected Catalog Tile'
                            : 'Standard Tile Size',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _pickCatalogTile(context),
                      icon: const Icon(Icons.grid_view_rounded, size: 18),
                      label: const Text('Pick Tile'),
                    ),
                  ],
                ),
                if (calc.selectedTile != null) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: Color(calc.selectedTile!.primaryColorHex),
                      child: Icon(
                        Icons.layers_rounded,
                        color: Color(calc.selectedTile!.veinColorHex),
                      ),
                    ),
                    title: Text(calc.selectedTile!.name),
                    subtitle: Text(
                      '${TerraFormat.dimensionsMm(calc.selectedTile!.widthMm, calc.selectedTile!.heightMm)} • '
                      '${calc.selectedTile!.tilesPerBox} tiles/box '
                      '(${TerraFormat.sqFt(calc.selectedTile!.coverageSqFtPerBox)})',
                      style: TerraTypography.tabular(theme.textTheme.bodySmall),
                    ),
                    trailing: IconButton(
                      tooltip: 'Clear tile selection',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => notifier.selectTile(null),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: AppConstants.gutterSm),
                  DropdownButtonFormField<int>(
                    initialValue: calc.presetIndex,
                    decoration: const InputDecoration(
                      labelText: 'Tile Packing Size',
                    ),
                    items: [
                      for (var i = 0; i < TilePresetSize.defaults.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            TerraFormat.formatSizeLabel(
                              TilePresetSize.defaults[i].label,
                            ),
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) notifier.setPresetIndex(value);
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppConstants.gutterLg),
          TerraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Room Dimensions',
                  style: theme.textTheme.titleMedium,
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
                          padding: const EdgeInsets.only(
                            right: AppConstants.gutterSm,
                          ),
                          child: ActionChip(
                            label: Text(preset.$1),
                            onPressed: () =>
                                _applyRoomPreset(preset.$2, preset.$3),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppConstants.gutterMd),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      label: Text('Length × Width'),
                      icon: Icon(Icons.straighten_rounded),
                    ),
                    ButtonSegment(
                      value: false,
                      label: Text('Total Area'),
                      icon: Icon(Icons.square_foot_rounded),
                    ),
                  ],
                  selected: {calc.useDimensions},
                  onSelectionChanged: (sel) =>
                      notifier.setUseDimensions(sel.first),
                ),
                const SizedBox(height: AppConstants.gutterSm),
                SegmentedButton<AreaUnit>(
                  segments: [
                    for (final u in AreaUnit.values)
                      ButtonSegment(value: u, label: Text(u.label)),
                  ],
                  selected: {calc.unit},
                  onSelectionChanged: (sel) => notifier.setUnit(sel.first),
                ),
                const SizedBox(height: AppConstants.gutterLg),
                if (calc.useDimensions)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _lengthController,
                          style: TerraTypography.tabular(
                            theme.textTheme.bodyLarge,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          decoration: InputDecoration(
                            labelText: 'Length (${calc.unit.lengthSuffix})',
                          ),
                          onChanged: (v) =>
                              notifier.setLength(_parsePositive(v)),
                        ),
                      ),
                      const SizedBox(width: AppConstants.gutterMd),
                      Expanded(
                        child: TextField(
                          controller: _widthController,
                          style: TerraTypography.tabular(
                            theme.textTheme.bodyLarge,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          decoration: InputDecoration(
                            labelText: 'Width (${calc.unit.lengthSuffix})',
                          ),
                          onChanged: (v) =>
                              notifier.setWidth(_parsePositive(v)),
                        ),
                      ),
                    ],
                  )
                else
                  TextField(
                    controller: _areaController,
                    style: TerraTypography.tabular(theme.textTheme.bodyLarge),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'^\d*\.?\d*'),
                      ),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Total Area (${calc.unit.areaSuffix})',
                    ),
                    onChanged: (v) =>
                        notifier.setDirectArea(_parsePositive(v)),
                  ),
                const SizedBox(height: AppConstants.gutterLg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Wastage allowance (cutting & spares)',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: AppConstants.gutterSm),
                    TerraMonoBadge(
                      text: '${calc.wastagePercent.toStringAsFixed(0)}%',
                      backgroundColor: colorScheme.secondaryContainer,
                      foregroundColor: colorScheme.onSecondaryContainer,
                    ),
                  ],
                ),
                const SizedBox(height: AppConstants.gutterSm),
                Wrap(
                  spacing: AppConstants.gutterSm,
                  runSpacing: AppConstants.gutterSm,
                  children: [
                    for (final pct in [5.0, 10.0, 15.0])
                      ChoiceChip(
                        label: Text(
                          pct == 10.0
                              ? '10% (Recommended)'
                              : '${pct.toStringAsFixed(0)}%',
                        ),
                        selected: calc.wastagePercent == pct,
                        onSelected: (_) => notifier.setWastage(pct),
                      ),
                  ],
                ),
                Slider(
                  min: 0,
                  max: 25,
                  divisions: 25,
                  value: calc.wastagePercent.clamp(0, 25),
                  onChanged: (v) => notifier.setWastage(v.roundToDouble()),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.gutterLg),
          TerraCard(
            tone: TerraCardTone.container,
            padding: const EdgeInsets.all(AppConstants.gutterLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Estimated Requirement',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: AppConstants.gutterMd),
                Row(
                  children: [
                    Expanded(
                      child: TerraCard(
                        tone: TerraCardTone.secondary,
                        borderColor: colorScheme.primary.withValues(alpha: 0.25),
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
                          label: 'Total Tiles',
                          value: '${result.totalTilesNeeded}',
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
                ),
                const SizedBox(height: AppConstants.gutterSm),
                _BreakdownRow(
                  label:
                      'With ${calc.wastagePercent.toStringAsFixed(0)}% Wastage',
                  value: TerraFormat.sqFt(result.areaWithWastageSqFt),
                ),
                const SizedBox(height: AppConstants.gutterSm),
                _BreakdownRow(
                  label: 'Box Coverage Total',
                  value: TerraFormat.sqFt(result.actualCoveredSqFt),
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
                if (calc.selectedTile != null && result.boxesNeeded > 0)
                  FilledButton.icon(
                    onPressed: () {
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
                            onPressed: () =>
                                context.go(AppConstants.inquiryRoute),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.add_shopping_cart_rounded),
                    label: Text(
                      'Add ${result.boxesNeeded} Boxes to Inquiry',
                    ),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: () => _pickCatalogTile(context),
                    icon: const Icon(Icons.grid_view_rounded),
                    label: const Text(
                      'Select a Catalog Tile for Cost & Inquiry',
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
          style: theme.textTheme.labelMedium?.copyWith(
            color: highlight
                ? colorScheme.onSecondaryContainer
                : colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppConstants.gutterXs),
        Text(
          value,
          style: TerraTypography.tabular(
            theme.textTheme.displayMedium?.copyWith(
              color: highlight
                  ? colorScheme.primary
                  : colorScheme.onSurface,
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
    this.emphasize = false,
  });

  final String label;
  final String value;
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
      ],
    );
  }
}
