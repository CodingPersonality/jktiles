import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/terra_format.dart';
import '../domain/tile_product.dart';

/// Handles tile product multi-image picking, cloud upload (Firebase Storage when
/// enabled, with automatic free Firestore `tile_media` fallback on Spark plans),
/// decoded byte caching, and WhatsApp product sharing across Android & iOS.
class TileMediaService {
  TileMediaService({
    ImagePicker? picker,
    this.storage,
    this.firestore,
  }) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  final FirebaseStorage? storage;
  final FirebaseFirestore? firestore;

  static const String firestoreMediaPrefix = 'fsmedia://';
  static const int _maxRawImageBytes = 680000;
  static final Map<String, Uint8List> _byteCache = {};

  Future<List<XFile>> pickGalleryImages() async {
    try {
      return await _picker.pickMultiImage(
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 74,
      );
    } catch (e) {
      throw UnexpectedException('Could not open photo gallery.', cause: e);
    }
  }

  Future<XFile?> pickCameraImage() async {
    try {
      return await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 74,
      );
    } catch (e) {
      throw UnexpectedException('Could not open camera.', cause: e);
    }
  }

  /// Uploads an image to Firebase Storage if a bucket is enabled; otherwise
  /// seamlessly persists compressed bytes into Cloud Firestore (`tile_media`)
  /// so gallery/camera uploads work at ₹0 on the free Spark plan too.
  Future<String> uploadTileImage({
    required String tileId,
    required XFile file,
    String? uploaderUid,
  }) async {
    final bytes = await file.readAsBytes();
    final safeTileId = tileId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final rawName = file.name.isEmpty ? 'tile.jpg' : file.name;
    final safeName = rawName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final lower = safeName.toLowerCase();
    final contentType = lower.endsWith('.png')
        ? 'image/png'
        : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');

    try {
      final resolvedStorage = storage ?? FirebaseStorage.instance;
      final ref = resolvedStorage.ref().child(
        'tiles/$safeTileId/${DateTime.now().millisecondsSinceEpoch}_$safeName',
      );
      await ref.putData(bytes, SettableMetadata(contentType: contentType));
      return await ref.getDownloadURL();
    } on FirebaseException catch (e) {
      final bucketMissing =
          e.code == 'object-not-found' ||
          e.code == 'bucket-not-found' ||
          e.code == 'unknown' ||
          e.code == 'unimplemented';
      if (!bucketMissing) {
        if (e.code == 'unauthorized' || e.code == 'permission-denied') {
          throw NetworkException(
            'Admin sign-in required to upload product images.',
            cause: e,
          );
        }
        throw NetworkException(
          e.message ?? 'Image upload failed. Try again or add an Image URL.',
          cause: e,
        );
      }
    }

    // Free Spark-plan fallback: store compressed image inside `tile_media/{id}`.
    if (bytes.length > _maxRawImageBytes) {
      throw const UnexpectedException(
        'Image file is too large without Cloud Storage enabled. Choose a smaller photo (under 650 KB) or add an Image URL.',
      );
    }

    final db = firestore ?? FirebaseFirestore.instance;
    final uid = (uploaderUid ?? '').trim();
    if (uid.isEmpty) {
      throw const NetworkException(
        'Please sign in with your Admin account before uploading photos.',
      );
    }

    try {
      final docRef = db.collection('tile_media').doc();
      final mediaRef = '$firestoreMediaPrefix${docRef.id}';
      await docRef.set({
        'tileId': safeTileId.isEmpty ? 'tile' : safeTileId,
        'dataBase64': base64Encode(bytes),
        'contentType': contentType,
        'createdByUid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      _byteCache[mediaRef] = bytes;
      return mediaRef;
    } on FirebaseException catch (e) {
      throw NetworkException(
        e.code == 'permission-denied'
            ? 'Admin permission required to upload tile photos.'
            : (e.message ?? 'Could not save photo to cloud catalog.'),
        cause: e,
      );
    }
  }

  /// Resolves `fsmedia://`, `data:image/...`, or cached bytes for display/share.
  static Future<Uint8List?> resolveMediaBytes(
    String reference, {
    FirebaseFirestore? firestore,
  }) async {
    final trimmed = reference.trim();
    if (trimmed.isEmpty) return null;

    final cached = _byteCache[trimmed];
    if (cached != null) return cached;

    if (trimmed.startsWith('data:image/')) {
      final commaIdx = trimmed.indexOf(',');
      if (commaIdx > 0 && commaIdx + 1 < trimmed.length) {
        try {
          final bytes = base64Decode(trimmed.substring(commaIdx + 1));
          _byteCache[trimmed] = bytes;
          return bytes;
        } catch (_) {
          return null;
        }
      }
      return null;
    }

    if (trimmed.startsWith(firestoreMediaPrefix)) {
      final mediaId = trimmed.substring(firestoreMediaPrefix.length).trim();
      if (mediaId.isEmpty) return null;
      try {
        final db = firestore ?? FirebaseFirestore.instance;
        final snap = await db.collection('tile_media').doc(mediaId).get();
        final b64 = snap.data()?['dataBase64'] as String?;
        if (b64 != null && b64.isNotEmpty) {
          final bytes = base64Decode(b64);
          _byteCache[trimmed] = bytes;
          return bytes;
        }
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  /// Formats a spacious, scannable WhatsApp product card for a [TileProduct].
  ///
  /// Uses WhatsApp-native formatting:
  /// - Highlighted block-quote + bold tile name + tinted SKU badge + underline
  /// - Bold labels & values for Tile Name, Size, and Category
  /// - Blank empty lines separating every field for clean readability
  static String formatShareCaption(TileProduct tile) {
    final thicknessSuffix =
        tile.thicknessMm != null && tile.thicknessMm! > 0
        ? ' (${tile.thicknessMm!.toStringAsFixed(tile.thicknessMm! == tile.thicknessMm!.roundToDouble() ? 0 : 1)} mm)'
        : '';
    final sizeText =
        '${TerraFormat.dimensionsMm(tile.widthMm, tile.heightMm)}$thicknessSuffix';

    final buf = StringBuffer()
      ..writeln('*JK TRADING CO.*')
      ..writeln()
      ..writeln('> *${tile.name}*  `${tile.sku}`')
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln()
      ..writeln('*Size:* *$sizeText*')
      ..writeln()
      ..writeln('*Category:* *${tile.effectiveCategoryLabel}*')
      ..writeln()
      ..writeln('*Finish:* ${tile.effectiveFinishLabel}')
      ..writeln()
      ..writeln(
        '*Packing:* ${tile.tilesPerBox} pcs/box · ${TerraFormat.sqFt(tile.coverageSqFtPerBox)}/box',
      )
      ..writeln()
      ..writeln('*Availability:* ${tile.stockStatusLabel}');

    if (tile.brand.trim().isNotEmpty) {
      buf
        ..writeln()
        ..writeln('*Brand:* ${tile.brand.trim()}');
    }
    if (tile.ratePerSqFt > 0) {
      buf
        ..writeln()
        ..writeln('*Rate:* ${TerraFormat.inr(tile.ratePerSqFt)} / sq.ft');
    }
    if (tile.effectiveRoomLabels.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('*Recommended Rooms:* ${tile.effectiveRoomLabels.join(', ')}');
    }
    for (final opt in tile.customOptions) {
      if (opt.label.trim().isNotEmpty && opt.values.isNotEmpty) {
        buf
          ..writeln()
          ..writeln('*${opt.label.trim()}:* ${opt.values.join(', ')}');
      }
    }
    if (tile.description.trim().isNotEmpty) {
      buf
        ..writeln()
        ..writeln('*Product Overview:*')
        ..writeln(tile.description.trim());
    }
    return buf.toString().trim();
  }

  static Future<Uint8List?> _resolveAnyImageBytes(
    String reference, {
    FirebaseFirestore? firestore,
  }) async {
    final direct = await resolveMediaBytes(reference, firestore: firestore);
    if (direct != null && direct.isNotEmpty) return direct;

    final uri = Uri.tryParse(reference.trim());
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
      try {
        final resp = await http.get(uri).timeout(const Duration(seconds: 6));
        if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
          return resp.bodyBytes;
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// Resolves and writes all attached product photos to temporary files so
  /// WhatsApp / OS Share Sheet attaches every image together.
  static Future<List<XFile>> prepareShareFiles(
    TileProduct tile, {
    Directory? outputDir,
    FirebaseFirestore? firestore,
  }) async {
    if (kIsWeb || tile.imageUrls.isEmpty) return const [];
    final resolvedList = await Future.wait<Uint8List?>(
      tile.imageUrls.map(
        (ref) => _resolveAnyImageBytes(ref, firestore: firestore),
      ),
    );
    final dir = outputDir ?? await getTemporaryDirectory();
    final safeSku = tile.sku.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final files = <XFile>[];

    for (var i = 0; i < tile.imageUrls.length; i++) {
      final bytes = resolvedList[i];
      if (bytes == null || bytes.isEmpty) continue;
      final ref = tile.imageUrls[i].toLowerCase();
      final ext = (ref.contains('.png') || ref.contains('image/png'))
          ? 'png'
          : ((ref.contains('.webp') || ref.contains('image/webp'))
                ? 'webp'
                : 'jpg');
      final file = File('${dir.path}/share_${safeSku}_${i + 1}.$ext');
      await file.writeAsBytes(bytes);
      files.add(XFile(file.path));
    }
    return files;
  }

  /// Shares tile details + ALL attached product photos to WhatsApp / Share Sheet.
  static Future<void> shareTileProduct(TileProduct tile) async {
    final text = formatShareCaption(tile);

    if (!kIsWeb && tile.imageUrls.isNotEmpty) {
      try {
        final files = await prepareShareFiles(tile);
        if (files.isNotEmpty) {
          await SharePlus.instance.share(
            ShareParams(
              text: text,
              subject: '${tile.name} (${tile.sku})',
              files: files,
            ),
          );
          return;
        }
      } catch (_) {
        // Fall back seamlessly to text share below.
      }
    }

    final httpUrls = tile.imageUrls
        .where((u) => u.startsWith('http://') || u.startsWith('https://'))
        .toList();
    final fallbackText = httpUrls.isNotEmpty
        ? '$text\n\n${httpUrls.length == 1 ? 'Photo:' : 'Photos:'}\n${httpUrls.join('\n')}'
        : text;
    await SharePlus.instance.share(
      ShareParams(
        text: fallbackText,
        subject: '${tile.name} (${tile.sku})',
      ),
    );
  }
}
