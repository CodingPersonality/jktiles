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
import '../../../shared/widgets/terra_feedback.dart';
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
  late final TextEditingController _customCategoryController;
  late final TextEditingController _customFinishController;
  late final TextEditingController _customRoomController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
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
  late List<String> _customRooms;
  bool _showCustomRoomInput = false;
  late bool _inStock;
  late List<String> _imageUrls;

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
    _customCategoryController = TextEditingController(
      text: t?.customCategory ?? '',
    );
    _customFinishController = TextEditingController(
      text: t?.customFinish ?? '',
    );
    _customRoomController = TextEditingController();
    _widthController = TextEditingController(text: '${t?.widthMm ?? 600}');
    _heightController = TextEditingController(text: '${t?.heightMm ?? 1200}');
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
    _customRooms = List<String>.from(t?.customRooms ?? const []);
    _showCustomRoomInput = _customRooms.isNotEmpty;
    _inStock = t?.effectiveInStock ?? true;
    _imageUrls = List<String>.from(t?.imageUrls ?? const []);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _customCategoryController.dispose();
    _customFinishController.dispose();
    _customRoomController.dispose();
    _widthController.dispose();
    _heightController.dispose();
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

    return TileProduct(
      id: _effectiveSaveId(),
      name: _nameController.text.trim(),
      sku: sku,
      category: _category,
      rooms: _rooms.toList(),
      customRooms: List<String>.unmodifiable(_customRooms),
      sizeLabel: TerraFormat.dimensionsMm(widthMm, heightMm),
      widthMm: widthMm,
      heightMm: heightMm,
      tilesPerBox: int.tryParse(_tilesPerBoxController.text.trim()) ?? 2,
      coverageSqFtPerBox:
          double.tryParse(_coverageController.text.trim()) ?? 15.5,
      finish: _finish,
      colorName: '',
      ratePerSqFt: double.tryParse(_rateController.text.trim()) ?? 0,
      inStock: stockBoxes != null ? stockBoxes > 0 : _inStock,
      primaryColorHex: 0xFFF2ECE5,
      veinColorHex: 0xFFDDD3C8,
      description: _descriptionController.text.trim(),
      imageUrls: List<String>.unmodifiable(_imageUrls),
      stockBoxes: stockBoxes,
      customCategory:
          _useCustomCategory ? _customCategoryController.text.trim() : '',
      customFinish:
          _useCustomFinish ? _customFinishController.text.trim() : '',
    );
  }

  Future<void> _uploadFiles(List<XFile> files) async {
    if (files.isEmpty) return;
    if (!isFirebaseAvailable) {
      TerraSnack.important(
        context,
        'Cloud Storage requires live Firebase connection. Use Image URL offline.',
        tone: TerraSnackTone.warning,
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
        // Photo thumbnails immediately appear in the strip below; no noisy toast needed.
      }
    } on AppException catch (e) {
      if (mounted) {
        TerraSnack.error(context, e.message);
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
        TerraSnack.error(context, e.message);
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
        TerraSnack.error(context, e.message);
      }
    }
  }

  Future<void> _addImageUrlDialog() async {
    if (_imageUrls.length >= 10) {
      TerraSnack.show(
        context,
        'Maximum 10 images per tile.',
        tone: TerraSnackTone.warning,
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

  void _addCustomRoom() {
    final raw = _customRoomController.text.trim();
    if (raw.isEmpty) return;
    final matchedBuiltIn = TileRoom.values.cast<TileRoom?>().firstWhere(
      (r) => r?.label.toLowerCase() == raw.toLowerCase(),
      orElse: () => null,
    );
    setState(() {
      if (matchedBuiltIn != null) {
        _rooms.add(matchedBuiltIn);
      } else {
        final alreadyExists = _customRooms.any(
          (r) => r.toLowerCase() == raw.toLowerCase(),
        );
        if (!alreadyExists && _customRooms.length < 10) {
          _customRooms.add(raw);
        }
      }
      _customRoomController.clear();
    });
  }

  Future<void> _save() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) return;
    if (_customRoomController.text.trim().isNotEmpty) {
      _addCustomRoom();
    }
    if (_rooms.isEmpty && _customRooms.isEmpty) {
      TerraSnack.show(
        context,
        'Select or add at least one room suitability.',
        tone: TerraSnackTone.warning,
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final tile = _buildTileFromForm();
      await ref.read(tileCatalogRepositoryProvider).saveTile(tile);
      ref.invalidate(catalogTilesProvider);
      if (mounted) {
        TerraSnack.success(context, 'Saved ${tile.name}');
        context.pop();
      }
    } on AppException catch (e) {
      if (mounted) {
        TerraSnack.error(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AdaptiveScaffold(
      title: widget.isCloning
          ? 'Clone Tile'
          : (_isEditingExisting ? 'Edit Tile' : 'Add New Tile'),
      fallbackRoute: AppConstants.adminCatalogRoute,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_imageUrls.isNotEmpty) ...[
              TileImageGallery(tile: _buildTileFromForm(), height: 180),
              const SizedBox(height: AppConstants.gutterMd),
            ],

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
                      'Optional · Add up to 10 product photos from Gallery, Camera, or URL.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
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
                    isExpanded: true,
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
                    isExpanded: true,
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
                for (final customRoom in _customRooms)
                  InputChip(
                    label: Text(customRoom),
                    selected: true,
                    onDeleted: () =>
                        setState(() => _customRooms.remove(customRoom)),
                    onPressed: () =>
                        setState(() => _customRooms.remove(customRoom)),
                  ),
                FilterChip(
                  avatar: Icon(
                    _showCustomRoomInput ? Icons.close_rounded : Icons.add_rounded,
                    size: 16,
                  ),
                  label: Text(_showCustomRoomInput ? 'Hide Other' : 'Other / Custom'),
                  selected: _showCustomRoomInput,
                  onSelected: (selected) {
                    setState(() => _showCustomRoomInput = selected);
                  },
                ),
              ],
            ),
            if (_showCustomRoomInput) ...[
              const SizedBox(height: AppConstants.spaceSm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customRoomController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addCustomRoom(),
                      decoration: const InputDecoration(
                        labelText: 'Custom Room Name',
                        hintText: 'e.g. Bedroom, Balcony, Pooja Room, Lobby',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppConstants.spaceSm),
                  FilledButton.tonalIcon(
                    onPressed: _addCustomRoom,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add'),
                  ),
                ],
              ),
            ],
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
