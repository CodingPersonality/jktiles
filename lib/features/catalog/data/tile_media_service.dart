import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/terra_format.dart';
import '../domain/tile_product.dart';

/// Handles tile product multi-image picking, Firebase Storage uploads, and
/// WhatsApp-ready product card sharing across Android and iOS.
class TileMediaService {
  TileMediaService({
    ImagePicker? picker,
    this.storage,
  }) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  final FirebaseStorage? storage;

  Future<List<XFile>> pickGalleryImages() async {
    try {
      return await _picker.pickMultiImage(
        maxWidth: 1400,
        maxHeight: 1400,
        imageQuality: 84,
      );
    } catch (e) {
      throw UnexpectedException('Could not open photo gallery.', cause: e);
    }
  }

  Future<XFile?> pickCameraImage() async {
    try {
      return await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1400,
        maxHeight: 1400,
        imageQuality: 84,
      );
    } catch (e) {
      throw UnexpectedException('Could not open camera.', cause: e);
    }
  }

  Future<String> uploadTileImage({
    required String tileId,
    required XFile file,
  }) async {
    final resolvedStorage = storage ?? FirebaseStorage.instance;
    final bytes = await file.readAsBytes();
    final safeTileId = tileId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final rawName = file.name.isEmpty ? 'tile.jpg' : file.name;
    final safeName = rawName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final lower = safeName.toLowerCase();
    final contentType = lower.endsWith('.png')
        ? 'image/png'
        : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');

    final ref = resolvedStorage.ref().child(
      'tiles/$safeTileId/${DateTime.now().millisecondsSinceEpoch}_$safeName',
    );

    try {
      await ref.putData(bytes, SettableMetadata(contentType: contentType));
      return await ref.getDownloadURL();
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found' ||
          e.code == 'bucket-not-found' ||
          e.code == 'unauthenticated' ||
          e.code == 'unauthorized' ||
          e.code == 'unknown') {
        throw NetworkException(
          'Cloud Storage bucket is not active on Firebase Console yet, or permission was denied. Activate Storage in Firebase Console -> Storage, or add an Image URL directly below.',
          cause: e,
        );
      }
      throw NetworkException(
        e.message ?? 'Image upload failed. Try again or add an Image URL.',
        cause: e,
      );
    }
  }

  /// Formats crisp WhatsApp/client product details for a [TileProduct].
  static String formatShareCaption(TileProduct tile) {
    final buf = StringBuffer()
      ..writeln('*JK Tiles Co.* — Product Specification')
      ..writeln('*${tile.name}* (${tile.sku})');
    if (tile.brand.isNotEmpty) {
      buf.writeln('Brand / Collection: ${tile.brand}');
    }
    buf.writeln(
      'Size: ${TerraFormat.dimensionsMm(tile.widthMm, tile.heightMm)}'
      '${tile.thicknessMm != null && tile.thicknessMm! > 0 ? ' · ${tile.thicknessMm!.toStringAsFixed(tile.thicknessMm! == tile.thicknessMm!.roundToDouble() ? 0 : 1)} mm thick' : ''}',
    );
    buf.writeln(
      'Category & Finish: ${tile.effectiveCategoryLabel} · ${tile.effectiveFinishLabel}',
    );
    buf.writeln(
      'Packing: ${tile.tilesPerBox} pcs/box (${TerraFormat.sqFt(tile.coverageSqFtPerBox)}/box)',
    );
    buf.writeln('Availability: ${tile.stockStatusLabel}');
    if (tile.ratePerSqFt > 0) {
      buf.writeln('Rate: ${TerraFormat.inr(tile.ratePerSqFt)}/sq.ft');
    }
    for (final opt in tile.customOptions) {
      if (opt.label.isNotEmpty && opt.values.isNotEmpty) {
        buf.writeln('${opt.label}: ${opt.values.join(', ')}');
      }
    }
    if (tile.description.trim().isNotEmpty) {
      buf.writeln('---');
      buf.writeln(tile.description.trim());
    }
    return buf.toString().trim();
  }

  /// Shares tile details + cover image (when available) to WhatsApp / Share Sheet.
  static Future<void> shareTileProduct(TileProduct tile) async {
    final text = formatShareCaption(tile);

    if (!kIsWeb && tile.imageUrls.isNotEmpty) {
      final primaryUrl = tile.imageUrls.first;
      final uri = Uri.tryParse(primaryUrl);
      if (uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http')) {
        try {
          final resp = await http
              .get(uri)
              .timeout(const Duration(seconds: 6));
          if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
            final dir = await getTemporaryDirectory();
            final ext = primaryUrl.toLowerCase().contains('.png')
                ? 'png'
                : 'jpg';
            final file = File(
              '${dir.path}/share_${tile.sku.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}.$ext',
            );
            await file.writeAsBytes(resp.bodyBytes);
            await SharePlus.instance.share(
              ShareParams(
                text: text,
                subject: '${tile.name} (${tile.sku})',
                files: [XFile(file.path)],
              ),
            );
            return;
          }
        } catch (_) {
          // Fall back seamlessly to text + URL share if image download fails.
        }
      }
    }

    final fallbackText = tile.imageUrls.isNotEmpty
        ? '$text\nPhoto: ${tile.imageUrls.first}'
        : text;
    await SharePlus.instance.share(
      ShareParams(
        text: fallbackText,
        subject: '${tile.name} (${tile.sku})',
      ),
    );
  }
}
