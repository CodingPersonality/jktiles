import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/terra_components.dart';
import '../domain/tile_product.dart';
import 'catalog_providers.dart';
import 'widgets/tile_swatch_preview.dart';

class _SwatchPreset {
  const _SwatchPreset(this.name, this.primaryHex, this.veinHex);
  final String name;
  final int primaryHex;
  final int veinHex;
}

const _swatchPresets = [
  _SwatchPreset('Ivory Gold', 0xFFF3EFE6, 0xFFC59B27),
  _SwatchPreset('Charcoal', 0xFF1E1F24, 0xFFD4AF37),
  _SwatchPreset('Warm Beige', 0xFFD8CAB4, 0xFFA68B67),
  _SwatchPreset('Slate Grey', 0xFF5D6168, 0xFFD5D7DB),
  _SwatchPreset('Pearl White', 0xFFEDEAE4, 0xFF8A8E94),
  _SwatchPreset('Terracotta', 0xFF9C543E, 0xFF5A2E22),
  _SwatchPreset('Emerald', 0xFF1E483E, 0xFFD4AF37),
];

/// Add or edit form for a [TileProduct] in the Admin Catalog Editor.
class AdminTileFormScreen extends ConsumerStatefulWidget {
  const AdminTileFormScreen({super.key, this.existingTile});

  final TileProduct? existingTile;

  @override
  ConsumerState<AdminTileFormScreen> createState() =>
      _AdminTileFormScreenState();
}

class _AdminTileFormScreenState extends ConsumerState<AdminTileFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _skuController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _tilesPerBoxController;
  late final TextEditingController _coverageController;
  late final TextEditingController _customerPriceController;
  late final TextEditingController _dealerPriceController;
  late final TextEditingController _descriptionController;

  late TileCategory _category;
  late TileFinish _finish;
  late Set<TileRoom> _rooms;
  late bool _inStock;
  late int _primaryHex;
  late int _veinHex;
  late String _colorName;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final t = widget.existingTile;
    _nameController = TextEditingController(text: t?.name ?? '');
    _skuController = TextEditingController(text: t?.sku ?? '');
    _widthController = TextEditingController(text: '${t?.widthMm ?? 600}');
    _heightController = TextEditingController(text: '${t?.heightMm ?? 1200}');
    _tilesPerBoxController =
        TextEditingController(text: '${t?.tilesPerBox ?? 2}');
    _coverageController =
        TextEditingController(text: '${t?.coverageSqFtPerBox ?? 15.5}');
    _customerPriceController = TextEditingController(
      text: t != null ? t.customerPricePerSqFt.toStringAsFixed(0) : '120',
    );
    _dealerPriceController = TextEditingController(
      text: t != null ? t.dealerPricePerSqFt.toStringAsFixed(0) : '98',
    );
    _descriptionController = TextEditingController(text: t?.description ?? '');

    _category = t?.category ?? TileCategory.floor;
    _finish = t?.finish ?? TileFinish.glossy;
    _rooms = (t?.rooms ?? const [TileRoom.livingRoom]).toSet();
    _inStock = t?.inStock ?? true;
    _primaryHex = t?.primaryColorHex ?? _swatchPresets.first.primaryHex;
    _veinHex = t?.veinColorHex ?? _swatchPresets.first.veinHex;
    _colorName = t?.colorName ?? _swatchPresets.first.name;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _tilesPerBoxController.dispose();
    _coverageController.dispose();
    _customerPriceController.dispose();
    _dealerPriceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  TileProduct _buildTileFromForm() {
    final widthMm = int.tryParse(_widthController.text.trim()) ?? 600;
    final heightMm = int.tryParse(_heightController.text.trim()) ?? 1200;
    final sku = _skuController.text.trim().toUpperCase();
    final id = widget.existingTile?.id ??
        'jk-${sku.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}';

    return TileProduct(
      id: id,
      name: _nameController.text.trim(),
      sku: sku,
      category: _category,
      rooms: _rooms.isEmpty ? const [TileRoom.livingRoom] : _rooms.toList(),
      sizeLabel: TerraFormat.dimensionsMm(widthMm, heightMm),
      widthMm: widthMm,
      heightMm: heightMm,
      tilesPerBox: int.tryParse(_tilesPerBoxController.text.trim()) ?? 2,
      coverageSqFtPerBox:
          double.tryParse(_coverageController.text.trim()) ?? 15.5,
      finish: _finish,
      colorName: _colorName,
      customerPricePerSqFt:
          double.tryParse(_customerPriceController.text.trim()) ?? 0,
      dealerPricePerSqFt:
          double.tryParse(_dealerPriceController.text.trim()) ?? 0,
      inStock: _inStock,
      primaryColorHex: _primaryHex,
      veinColorHex: _veinHex,
      description: _descriptionController.text.trim(),
    );
  }

  Future<void> _save() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) return;
    if (_rooms.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one room suitability.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final tile = _buildTileFromForm();
      await ref.read(tileCatalogRepositoryProvider).saveTile(tile);
      ref.invalidate(catalogTilesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved ${tile.name}')),
        );
        context.pop();
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingTile != null;
    final previewTile = _buildTileFromForm();

    return AdaptiveScaffold(
      title: isEditing ? 'Edit Tile' : 'Add New Tile',
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TileSwatchPreview(tile: previewTile, height: 140),
            const SizedBox(height: AppConstants.gutterLg),
            TerraCard(
              tone: TerraCardTone.container,
              child: Wrap(
                spacing: AppConstants.gutterSm,
                runSpacing: AppConstants.gutterSm,
                children: [
                  for (final preset in _swatchPresets)
                    ChoiceChip(
                      avatar: CircleAvatar(
                        backgroundColor: Color(preset.primaryHex),
                      ),
                      label: Text(preset.name),
                      selected: _colorName == preset.name,
                      onSelected: (_) {
                        setState(() {
                          _colorName = preset.name;
                          _primaryHex = preset.primaryHex;
                          _veinHex = preset.veinHex;
                        });
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppConstants.gutterLg),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Tile Name'),
              onChanged: (_) => setState(() {}),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a tile name' : null,
            ),
            const SizedBox(height: AppConstants.spaceSm),
            TextFormField(
              controller: _skuController,
              enabled: !isEditing,
              decoration: const InputDecoration(labelText: 'SKU Code'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter an SKU code' : null,
            ),
            const SizedBox(height: AppConstants.spaceSm),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<TileCategory>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final c in TileCategory.values)
                        DropdownMenuItem(value: c, child: Text(c.label)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                ),
                const SizedBox(width: AppConstants.spaceSm),
                Expanded(
                  child: DropdownButtonFormField<TileFinish>(
                    initialValue: _finish,
                    decoration: const InputDecoration(labelText: 'Finish'),
                    items: [
                      for (final f in TileFinish.values)
                        DropdownMenuItem(value: f, child: Text(f.label)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _finish = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spaceMd),
            Text(
              'Recommended Rooms',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: AppConstants.spaceXs),
            Wrap(
              spacing: AppConstants.spaceSm,
              runSpacing: AppConstants.spaceSm,
              children: [
                for (final room in TileRoom.values)
                  FilterChip(
                    label: Text(room.label),
                    selected: _rooms.contains(room),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _rooms.add(room);
                        } else {
                          _rooms.remove(room);
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppConstants.spaceMd),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _widthController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Width (mm)'),
                    onChanged: (_) => setState(() {}),
                    validator: (v) =>
                        (int.tryParse(v ?? '') ?? 0) <= 0 ? 'Invalid' : null,
                  ),
                ),
                const SizedBox(width: AppConstants.spaceSm),
                Expanded(
                  child: TextFormField(
                    controller: _heightController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Height (mm)'),
                    onChanged: (_) => setState(() {}),
                    validator: (v) =>
                        (int.tryParse(v ?? '') ?? 0) <= 0 ? 'Invalid' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spaceSm),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _tilesPerBoxController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Tiles / Box'),
                    validator: (v) =>
                        (int.tryParse(v ?? '') ?? 0) <= 0 ? 'Invalid' : null,
                  ),
                ),
                const SizedBox(width: AppConstants.spaceSm),
                Expanded(
                  child: TextFormField(
                    controller: _coverageController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Sq.ft / Box',
                    ),
                    validator: (v) =>
                        (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Invalid' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spaceSm),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _customerPriceController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Customer MRP (₹/sq.ft)',
                    ),
                    validator: (v) =>
                        (double.tryParse(v ?? '') ?? -1) < 0 ? 'Invalid' : null,
                  ),
                ),
                const SizedBox(width: AppConstants.spaceSm),
                Expanded(
                  child: TextFormField(
                    controller: _dealerPriceController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Dealer Rate (₹/sq.ft)',
                    ),
                    validator: (v) =>
                        (double.tryParse(v ?? '') ?? -1) < 0 ? 'Invalid' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spaceSm),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('In Stock'),
              value: _inStock,
              onChanged: (v) => setState(() => _inStock = v),
            ),
            TextFormField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: AppConstants.spaceLg),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: const Icon(Icons.save_rounded),
              label: Text(_isSaving ? 'Saving...' : 'Save Tile'),
            ),
          ],
        ),
      ),
    );
  }
}
