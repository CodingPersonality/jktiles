import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/tile_media_service.dart';
import '../domain/tile_product.dart';
import 'catalog_providers.dart';
import 'widgets/tile_swatch_preview.dart';

class AdminTileFormArgs {
  const AdminTileFormArgs({
    required this.tile,
    this.isCloning = false,
  });

  final TileProduct tile;
  final bool isCloning;
}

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

const _sizePresets = [
  (w: 300, h: 600),
  (w: 600, h: 600),
  (w: 600, h: 1200),
  (w: 800, h: 1600),
  (w: 1200, h: 1200),
];

/// Add, edit, or clone form for a [TileProduct] in the Admin Catalog Editor.
class AdminTileFormScreen extends ConsumerStatefulWidget {
  const AdminTileFormScreen({
    super.key,
    this.existingTile,
    this.isCloning = false,
  });

  final TileProduct? existingTile;
  final bool isCloning;

  @override
  ConsumerState<AdminTileFormScreen> createState() =>
      _AdminTileFormScreenState();
}

class _AdminTileFormScreenState extends ConsumerState<AdminTileFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mediaService = TileMediaService();

  late final TextEditingController _nameController;
  late final TextEditingController _skuController;
  late final TextEditingController _brandController;
  late final TextEditingController _customCategoryController;
  late final TextEditingController _customFinishController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _thicknessController;
  late final TextEditingController _tilesPerBoxController;
  late final TextEditingController _coverageController;
  late final TextEditingController _stockBoxesController;
  late final TextEditingController _rateController;
  late final TextEditingController _descriptionController;

  late TileCategory _category;
  late bool _useCustomCategory;
  late TileFinish _finish;
  late bool _useCustomFinish;
  late Set<TileRoom> _rooms;
  late bool _inStock;
  late int _primaryHex;
  late int _veinHex;
  late String _colorName;
  late List<String> _imageUrls;
  late List<TileCustomOption> _customOptions;

  bool _isSaving = false;
  bool _isUploadingImage = false;
  late String _draftTileId;

  bool get _isEditingExisting =>
      widget.existingTile != null && !widget.isCloning;

  @override
  void initState() {
    super.initState();
    final t = widget.existingTile;
    _draftTileId = _isEditingExisting
        ? t!.id
        : 'jk-${DateTime.now().millisecondsSinceEpoch}';

    _nameController = TextEditingController(
      text: t == null ? '' : (widget.isCloning ? '${t.name} (Copy)' : t.name),
    );
    _skuController = TextEditingController(
      text: widget.isCloning ? '' : (t?.sku ?? ''),
    );
    _brandController = TextEditingController(text: t?.brand ?? '');
    _customCategoryController = TextEditingController(
      text: t?.customCategory ?? '',
    );
    _customFinishController = TextEditingController(
      text: t?.customFinish ?? '',
    );
    _widthController = TextEditingController(text: '${t?.widthMm ?? 600}');
    _heightController = TextEditingController(text: '${t?.heightMm ?? 1200}');
    _thicknessController = TextEditingController(
      text: (t?.thicknessMm != null && t!.thicknessMm! > 0)
          ? (t.thicknessMm! == t.thicknessMm!.roundToDouble()
                ? t.thicknessMm!.toStringAsFixed(0)
                : t.thicknessMm!.toString())
          : '',
    );
    _tilesPerBoxController = TextEditingController(
      text: '${t?.tilesPerBox ?? 2}',
    );
    _coverageController = TextEditingController(
      text: '${t?.coverageSqFtPerBox ?? 15.5}',
    );
    _stockBoxesController = TextEditingController(
      text: t?.stockBoxes != null ? '${t!.stockBoxes}' : '',
    );
    _rateController = TextEditingController(
      text: (t != null && t.ratePerSqFt > 0)
          ? (t.ratePerSqFt == t.ratePerSqFt.roundToDouble()
                ? t.ratePerSqFt.toStringAsFixed(0)
                : t.ratePerSqFt.toString())
          : '',
    );
    _descriptionController = TextEditingController(text: t?.description ?? '');

    _category = t?.category ?? TileCategory.floor;
    _useCustomCategory = (t?.customCategory ?? '').trim().isNotEmpty;
    _finish = t?.finish ?? TileFinish.glossy;
    _useCustomFinish = (t?.customFinish ?? '').trim().isNotEmpty;
    _rooms = (t?.rooms ?? const [TileRoom.livingRoom]).toSet();
    _inStock = t?.effectiveInStock ?? true;
    _primaryHex = t?.primaryColorHex ?? _swatchPresets.first.primaryHex;
    _veinHex = t?.veinColorHex ?? _swatchPresets.first.veinHex;
    _colorName = t?.colorName ?? _swatchPresets.first.name;
    _imageUrls = List<String>.from(t?.imageUrls ?? const []);
    _customOptions = List<TileCustomOption>.from(t?.customOptions ?? const []);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _brandController.dispose();
    _customCategoryController.dispose();
    _customFinishController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _thicknessController.dispose();
    _tilesPerBoxController.dispose();
    _coverageController.dispose();
    _stockBoxesController.dispose();
    _rateController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _effectiveSaveId() {
    if (_isEditingExisting) return widget.existingTile!.id;
    final skuSlug = _skuController.text
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    if (skuSlug.isNotEmpty) {
      return widget.isCloning
          ? 'jk-$skuSlug-${DateTime.now().millisecondsSinceEpoch % 10000}'
          : 'jk-$skuSlug';
    }
    return _draftTileId;
  }

  TileProduct _buildTileFromForm() {
    final widthMm = int.tryParse(_widthController.text.trim()) ?? 600;
    final heightMm = int.tryParse(_heightController.text.trim()) ?? 1200;
    final sku = _skuController.text.trim().toUpperCase();
    final stockText = _stockBoxesController.text.trim();
    final stockBoxes = stockText.isEmpty ? null : int.tryParse(stockText);
    final thicknessText = _thicknessController.text.trim();
    final thicknessMm =
        thicknessText.isEmpty ? null : double.tryParse(thicknessText);

    return TileProduct(
      id: _effectiveSaveId(),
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
      ratePerSqFt: double.tryParse(_rateController.text.trim()) ?? 0,
      inStock: stockBoxes != null ? stockBoxes > 0 : _inStock,
      primaryColorHex: _primaryHex,
      veinColorHex: _veinHex,
      description: _descriptionController.text.trim(),
      imageUrls: List<String>.unmodifiable(_imageUrls),
      stockBoxes: stockBoxes,
      brand: _brandController.text.trim(),
      thicknessMm: thicknessMm,
      customCategory:
          _useCustomCategory ? _customCategoryController.text.trim() : '',
      customFinish:
          _useCustomFinish ? _customFinishController.text.trim() : '',
      customOptions: List<TileCustomOption>.unmodifiable(_customOptions),
    );
  }

  Future<void> _uploadFiles(List<XFile> files) async {
    if (files.isEmpty) return;
    if (!isFirebaseAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Cloud Storage requires live Firebase connection. Use Image URL offline.',
          ),
        ),
      );
      return;
    }

    setState(() => _isUploadingImage = true);
    final folderId = _effectiveSaveId();
    final uploaderUid = ref.read(authControllerProvider)?.id;
    var added = 0;

    try {
      for (final file in files) {
        if (_imageUrls.length >= 10) break;
        final url = await _mediaService.uploadTileImage(
          tileId: folderId,
          file: file,
          uploaderUid: uploaderUid,
        );
        if (!mounted) return;
        setState(() {
          _imageUrls = [..._imageUrls, url];
          added++;
        });
      }
      if (mounted && added > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Uploaded $added photo(s) successfully')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final files = await _mediaService.pickGalleryImages();
      await _uploadFiles(files);
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _pickFromCamera() async {
    try {
      final file = await _mediaService.pickCameraImage();
      if (file != null) {
        await _uploadFiles([file]);
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _addImageUrlDialog() async {
    if (_imageUrls.length >= 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 10 images per tile.')),
      );
      return;
    }
    final urlCtrl = TextEditingController();
    String? errorMsg;

    final result = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Add Image URL'),
          content: TextField(
            controller: urlCtrl,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: 'Image HTTPS URL',
              hintText: 'https://example.com/tile-photo.jpg',
              errorText: errorMsg,
            ),
            onChanged: (_) => setDlgState(() => errorMsg = null),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final raw = urlCtrl.text.trim();
                final uri = Uri.tryParse(raw);
                if (uri == null ||
                    !(uri.scheme == 'https' || uri.scheme == 'http') ||
                    uri.host.isEmpty) {
                  setDlgState(() => errorMsg = 'Enter a valid http(s) image URL');
                  return;
                }
                Navigator.of(dlgCtx).pop(raw);
              },
              child: const Text('Add Photo'),
            ),
          ],
        ),
      ),
    );
    urlCtrl.dispose();

    if (result != null && mounted) {
      setState(() {
        if (!_imageUrls.contains(result)) {
          _imageUrls = [..._imageUrls, result];
        }
      });
    }
  }

  Future<void> _addOrEditCustomOption({int? editIndex}) async {
    final existing = editIndex != null ? _customOptions[editIndex] : null;
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final valuesCtrl = TextEditingController(
      text: existing != null ? existing.values.join(', ') : '',
    );
    String? errorText;

    final result = await showDialog<TileCustomOption>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(existing == null ? 'Add Custom Option' : 'Edit Option'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: labelCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Option Name',
                    hintText: 'e.g. Available Sizes, Edge, Grade',
                  ),
                ),
                const SizedBox(height: AppConstants.gutterMd),
                TextField(
                  controller: valuesCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Choices (comma separated)',
                    hintText: 'e.g. 600×600 mm, 600×1200 mm',
                    errorText: errorText,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final label = labelCtrl.text.trim();
                final values = valuesCtrl.text
                    .split(',')
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();
                if (label.isEmpty || values.isEmpty) {
                  setDlgState(
                    () => errorText = 'Enter an option name and at least one choice.',
                  );
                  return;
                }
                Navigator.of(dlgCtx).pop(
                  TileCustomOption(label: label, values: values),
                );
              },
              child: const Text('Save Option'),
            ),
          ],
        ),
      ),
    );
    labelCtrl.dispose();
    valuesCtrl.dispose();

    if (result != null && mounted) {
      setState(() {
        final next = [..._customOptions];
        if (editIndex != null) {
          next[editIndex] = result;
        } else {
          next.add(result);
        }
        _customOptions = next;
      });
    }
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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final previewTile = _buildTileFromForm();

    return AdaptiveScaffold(
      title: widget.isCloning
          ? 'Clone Tile'
          : (_isEditingExisting ? 'Edit Tile' : 'Add New Tile'),
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TileImageGallery(tile: previewTile, height: 180),
            const SizedBox(height: AppConstants.gutterMd),

            // Multi-image upload (Gallery / Camera / Image URL)
            TerraCard(
              tone: TerraCardTone.container,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Product Photos (${_imageUrls.length}/10)',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (_isUploadingImage)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator.adaptive(
                            strokeWidth: 2,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  Wrap(
                    spacing: AppConstants.gutterSm,
                    runSpacing: AppConstants.gutterSm,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _isUploadingImage ? null : _pickFromGallery,
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Gallery'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _isUploadingImage ? null : _pickFromCamera,
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Camera'),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            _isUploadingImage ? null : _addImageUrlDialog,
                        icon: const Icon(Icons.add_link_rounded, size: 18),
                        label: const Text('Image URL'),
                      ),
                    ],
                  ),
                  if (_imageUrls.isNotEmpty) ...[
                    const SizedBox(height: AppConstants.gutterMd),
                    SizedBox(
                      height: 82,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _imageUrls.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppConstants.gutterSm),
                        itemBuilder: (_, idx) {
                          final url = _imageUrls[idx];
                          final isCover = idx == 0;
                          return Stack(
                            children: [
                              GestureDetector(
                                onTap: isCover
                                    ? null
                                    : () {
                                        setState(() {
                                          final next = [..._imageUrls];
                                          final picked = next.removeAt(idx);
                                          next.insert(0, picked);
                                          _imageUrls = next;
                                        });
                                      },
                                child: Container(
                                  width: 82,
                                  height: 82,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      AppConstants.radiusSm,
                                    ),
                                    border: Border.all(
                                      color: isCover
                                          ? colorScheme.primary
                                          : colorScheme.outlineVariant,
                                      width: isCover ? 2 : 1,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      AppConstants.radiusSm - 1,
                                    ),
                                    child: TilePhotoImage(
                                      source: url,
                                      fallback: const Center(
                                        child: Icon(Icons.broken_image_outlined),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (isCover)
                                Positioned(
                                  bottom: 4,
                                  left: 4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primary,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'Cover',
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: colorScheme.onPrimary,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: InkWell(
                                  onTap: () {
                                    setState(() {
                                      _imageUrls = [
                                        for (var i = 0; i < _imageUrls.length; i++)
                                          if (i != idx) _imageUrls[i],
                                      ];
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.7),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap any photo to set it as Cover.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: AppConstants.gutterSm),
                    Text(
                      'Fallback Swatch Color Tone (shown if no photos added):',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppConstants.gutterXs),
                    Wrap(
                      spacing: AppConstants.gutterXs,
                      runSpacing: AppConstants.gutterXs,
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
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppConstants.gutterLg),

            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Tile Name *'),
              onChanged: (_) => setState(() {}),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a tile name' : null,
            ),
            const SizedBox(height: AppConstants.spaceSm),
            TextFormField(
              controller: _skuController,
              decoration: const InputDecoration(labelText: 'SKU Code *'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter an SKU code' : null,
            ),
            const SizedBox(height: AppConstants.spaceSm),

            // Category + optional Custom Category
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<TileCategory?>(
                    initialValue: _useCustomCategory ? null : _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final c in TileCategory.values)
                        DropdownMenuItem<TileCategory?>(
                          value: c,
                          child: Text(c.label),
                        ),
                      const DropdownMenuItem<TileCategory?>(
                        value: null,
                        child: Text('Custom...'),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() {
                        if (v == null) {
                          _useCustomCategory = true;
                        } else {
                          _useCustomCategory = false;
                          _category = v;
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(width: AppConstants.spaceSm),
                Expanded(
                  child: DropdownButtonFormField<TileFinish?>(
                    initialValue: _useCustomFinish ? null : _finish,
                    decoration: const InputDecoration(labelText: 'Finish'),
                    items: [
                      for (final f in TileFinish.values)
                        DropdownMenuItem<TileFinish?>(
                          value: f,
                          child: Text(f.label),
                        ),
                      const DropdownMenuItem<TileFinish?>(
                        value: null,
                        child: Text('Custom...'),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() {
                        if (v == null) {
                          _useCustomFinish = true;
                        } else {
                          _useCustomFinish = false;
                          _finish = v;
                        }
                      });
                    },
                  ),
                ),
              ],
            ),
            if (_useCustomCategory) ...[
              const SizedBox(height: AppConstants.spaceSm),
              TextFormField(
                controller: _customCategoryController,
                decoration: const InputDecoration(
                  labelText: 'Custom Category Name *',
                  hintText: 'e.g. Parking, Staircase, Poolside',
                ),
                validator: (v) =>
                    (_useCustomCategory && (v == null || v.trim().isEmpty))
                    ? 'Enter custom category name'
                    : null,
              ),
            ],
            if (_useCustomFinish) ...[
              const SizedBox(height: AppConstants.spaceSm),
              TextFormField(
                controller: _customFinishController,
                decoration: const InputDecoration(
                  labelText: 'Custom Finish Name *',
                  hintText: 'e.g. Sugar, High Gloss, Lappato',
                ),
                validator: (v) =>
                    (_useCustomFinish && (v == null || v.trim().isEmpty))
                    ? 'Enter custom finish name'
                    : null,
              ),
            ],
            const SizedBox(height: AppConstants.spaceMd),
            Text(
              'Recommended Rooms',
              style: theme.textTheme.labelLarge,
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

            // Quick Size Presets + Width / Height
            Text(
              'Size Presets (mm)',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: AppConstants.spaceXs),
            Wrap(
              spacing: AppConstants.gutterXs,
              runSpacing: AppConstants.gutterXs,
              children: [
                for (final preset in _sizePresets)
                  ActionChip(
                    label: Text('${preset.w}×${preset.h}'),
                    onPressed: () {
                      setState(() {
                        _widthController.text = '${preset.w}';
                        _heightController.text = '${preset.h}';
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppConstants.spaceSm),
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
            TextFormField(
              controller: _rateController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Default Rate (₹/sq.ft, Optional)',
                hintText: 'Leave blank if rate is not fixed',
              ),
              validator: (v) {
                final raw = (v ?? '').trim();
                if (raw.isEmpty) return null;
                final parsed = double.tryParse(raw);
                return (parsed == null || parsed < 0) ? 'Invalid rate' : null;
              },
            ),
            const SizedBox(height: AppConstants.spaceSm),

            // Live Box Stock Count + Stock Toggle
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _stockBoxesController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Stock Boxes (Optional)',
                      hintText: 'e.g. 120',
                    ),
                    onChanged: (raw) {
                      final parsed = int.tryParse(raw.trim());
                      if (parsed != null) {
                        setState(() => _inStock = parsed > 0);
                      }
                    },
                  ),
                ),
                const SizedBox(width: AppConstants.spaceSm),
                Expanded(
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('In Stock'),
                    value: _inStock,
                    onChanged: (v) => setState(() {
                      _inStock = v;
                      if (!v && _stockBoxesController.text.trim().isNotEmpty) {
                        _stockBoxesController.text = '0';
                      }
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spaceSm),
            TextFormField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: AppConstants.gutterLg),

            // Brand, Thickness & Customizable Options
            TerraCard(
              tone: TerraCardTone.container,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Customizable Options & Specs',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _addOrEditCustomOption(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add Option'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _brandController,
                          decoration: const InputDecoration(
                            labelText: 'Brand / Collection',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppConstants.spaceSm),
                      Expanded(
                        child: TextFormField(
                          controller: _thicknessController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Thickness (mm)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_customOptions.isNotEmpty) ...[
                    const SizedBox(height: AppConstants.gutterMd),
                    for (var i = 0; i < _customOptions.length; i++) ...[
                      if (i > 0) const SizedBox(height: AppConstants.gutterSm),
                      TerraCard(
                        tone: TerraCardTone.lowest,
                        padding: const EdgeInsets.all(AppConstants.gutterMd),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _customOptions[i].label,
                                    style: theme.textTheme.labelLarge,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Edit option',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  onPressed: () =>
                                      _addOrEditCustomOption(editIndex: i),
                                ),
                                IconButton(
                                  tooltip: 'Remove option',
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: colorScheme.error,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _customOptions = [
                                        for (var j = 0;
                                            j < _customOptions.length;
                                            j++)
                                          if (j != i) _customOptions[j],
                                      ];
                                    });
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: AppConstants.gutterXs,
                              runSpacing: AppConstants.gutterXs,
                              children: [
                                for (final val in _customOptions[i].values)
                                  Chip(label: Text(val)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppConstants.spaceLg),
            FilledButton.icon(
              onPressed: (_isSaving || _isUploadingImage) ? null : _save,
              icon: const Icon(Icons.save_rounded),
              label: Text(
                _isSaving
                    ? 'Saving...'
                    : (widget.isCloning
                          ? 'Save Cloned Tile'
                          : 'Save Tile'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
