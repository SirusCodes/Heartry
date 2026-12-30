import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'sync_service.dart';

typedef ImageCompressor = Future<Uint8List> Function(
  Uint8List bytes, {
  required int maxWidth,
  required int maxHeight,
  required int quality,
});

class AssetSyncService {
  AssetSyncService({required this._syncService, Future<Directory> Function()? baseDirProvider, this._compressor})
    : _baseDirProvider = baseDirProvider ?? getApplicationDocumentsDirectory;

  static const int maxAssetBytes = 5 * 1024 * 1024; // 5 MiB
  static const int avatarMaxWidth = 512;
  static const int avatarMaxHeight = 512;
  static const int templateMaxWidth = 1080;
  static const int templateMaxHeight = 1920;
  static const int compressionQuality = 80;

  static final RegExp _assetIdPattern = RegExp(r'^[a-f0-9]{64}$');

  final SyncService _syncService;
  final Future<Directory> Function() _baseDirProvider;
  final ImageCompressor? _compressor;
  final Set<String> _uploadedAssets = <String>{};

  void clearUploadedCache() {
    _uploadedAssets.clear();
  }

  static bool isValidAssetId(String assetId) => _assetIdPattern.hasMatch(assetId);

  Future<Directory> _getCacheDir() async {
    final base = await _baseDirProvider();
    final dir = Directory(p.join(base.path, 'sync_assets'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  File _resolveContainedFile(Directory dir, String filename) {
    final dirPath = p.normalize(dir.absolute.path);
    final filePath = p.normalize(File(p.join(dirPath, filename)).absolute.path);
    if (!p.isWithin(dirPath, filePath)) {
      throw ArgumentError('Resolved asset path escapes base directory');
    }
    return File(filePath);
  }

  String _hashBytes(Uint8List bytes) => sha256.convert(bytes).toString();

  /// Detects PNG, JPEG, or WebP from magic bytes. Returns null for unknown formats.
  String? _detectMimeType(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }
    if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return null;
  }

  String? _extensionForMimeType(String? mimeType) => switch (mimeType) {
    'image/png' => 'png',
    'image/jpeg' => 'jpg',
    'image/webp' => 'webp',
    _ => null,
  };

  CompressFormat _compressFormatForMimeType(String? mimeType) => switch (mimeType) {
    'image/png' => CompressFormat.png,
    'image/webp' => CompressFormat.webp,
    _ => CompressFormat.jpeg,
  };

  Future<Uint8List> _defaultCompress(
    Uint8List bytes, {
    required int maxWidth,
    required int maxHeight,
    required int quality,
  }) async {
    final mimeType = _detectMimeType(bytes);
    if (mimeType == null) return bytes;
    try {
      return await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: maxWidth,
        minHeight: maxHeight,
        quality: quality,
        format: _compressFormatForMimeType(mimeType),
      );
    } catch (e) {
      log('Image compression failed, using original bytes: $e', name: 'AssetSyncService');
      return bytes;
    }
  }

  Future<Uint8List> _maybeCompress(Uint8List bytes, {required int maxWidth, required int maxHeight}) async {
    final compressor = _compressor ?? _defaultCompress;
    final compressed = await compressor(bytes, maxWidth: maxWidth, maxHeight: maxHeight, quality: compressionQuality);
    if (compressed.isEmpty || compressed.length >= bytes.length) {
      return bytes;
    }
    return compressed;
  }

  Future<String> extractTemplateAssets(String dataJson, {bool uploadToServer = true}) async {
    final decoded = jsonDecode(dataJson);
    final transformed = await _extractNode(decoded, uploadToServer: uploadToServer);
    return jsonEncode(transformed);
  }

  Future<dynamic> _extractNode(dynamic node, {required bool uploadToServer}) async {
    if (node is List) {
      final result = <dynamic>[];
      for (final item in node) {
        result.add(await _extractNode(item, uploadToServer: uploadToServer));
      }
      return result;
    }
    if (node is! Map) {
      return node;
    }

    final map = Map<String, dynamic>.from(node);
    final base64Str = map['image_base64'];
    if (base64Str is String && base64Str.isNotEmpty) {
      Uint8List rawBytes;
      try {
        rawBytes = Uint8List.fromList(base64Decode(base64Str));
      } on FormatException catch (e) {
        log('Skipping invalid base64 template asset: $e', name: 'AssetSyncService');
        rawBytes = Uint8List(0);
      }

      if (rawBytes.isNotEmpty) {
        final bytes = await _maybeCompress(rawBytes, maxWidth: templateMaxWidth, maxHeight: templateMaxHeight);
        if (bytes.length > maxAssetBytes) {
          throw StateError('Template image exceeds maximum allowed size of 5 MiB');
        }
        final mimeType = _detectMimeType(bytes);
        if (mimeType == null) {
          throw const FormatException('Unsupported template image format (expected PNG, JPEG, or WebP)');
        }
        final assetId = _hashBytes(bytes);
        final cacheDir = await _getCacheDir();
        final cacheFile = _resolveContainedFile(cacheDir, assetId);
        if (!cacheFile.existsSync()) {
          await cacheFile.writeAsBytes(bytes, flush: true);
        }
        if (uploadToServer && !_uploadedAssets.contains(assetId)) {
          await _syncService.uploadAsset(assetId: assetId, bytes: bytes, contentType: mimeType, kind: 'template_bg');
          _uploadedAssets.add(assetId);
        }
        map['image_asset_id'] = assetId;
        map['image_base64'] = null;
      }
    }

    for (final key in map.keys.toList()) {
      if (key == 'image_base64' || key == 'image_asset_id') continue;
      map[key] = await _extractNode(map[key], uploadToServer: uploadToServer);
    }
    return map;
  }

  Future<String> hydrateTemplateAssets(String dataJson, {bool downloadMissing = true}) async {
    final decoded = jsonDecode(dataJson);
    final transformed = await _hydrateNode(decoded, downloadMissing: downloadMissing);
    return jsonEncode(transformed);
  }

  Future<dynamic> _hydrateNode(dynamic node, {required bool downloadMissing}) async {
    if (node is List) {
      final result = <dynamic>[];
      for (final item in node) {
        result.add(await _hydrateNode(item, downloadMissing: downloadMissing));
      }
      return result;
    }
    if (node is! Map) {
      return node;
    }

    final map = Map<String, dynamic>.from(node);
    final assetId = map['image_asset_id'];
    if (assetId is String && isValidAssetId(assetId)) {
      final bytes = await ensureAssetCached(assetId, downloadMissing: downloadMissing);
      if (bytes != null) {
        map['image_base64'] = base64Encode(bytes);
      }
    }

    for (final key in map.keys.toList()) {
      if (key == 'image_base64' || key == 'image_asset_id') continue;
      map[key] = await _hydrateNode(map[key], downloadMissing: downloadMissing);
    }
    return map;
  }

  Future<Uint8List?> ensureAssetCached(String assetId, {bool downloadMissing = true}) async {
    if (!isValidAssetId(assetId)) {
      throw ArgumentError.value(assetId, 'assetId', 'Must be a 64-character lowercase hex SHA-256 hash');
    }

    final cacheDir = await _getCacheDir();
    final cacheFile = _resolveContainedFile(cacheDir, assetId);
    if (cacheFile.existsSync()) {
      return cacheFile.readAsBytes();
    }
    if (!downloadMissing) return null;

    final bytes = await _syncService.downloadAsset(assetId);
    final actualHash = _hashBytes(bytes);
    if (actualHash != assetId) {
      throw StateError('Downloaded asset hash mismatch for $assetId (got $actualHash)');
    }

    final tmpFile = _resolveContainedFile(cacheDir, '$assetId.tmp');
    try {
      await tmpFile.writeAsBytes(bytes, flush: true);
      await tmpFile.rename(cacheFile.path);
    } catch (_) {
      if (tmpFile.existsSync()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
    return bytes;
  }

  Future<String?> computeProfileAssetId(String? localPath) async {
    if (localPath == null || localPath.isEmpty) return null;
    final file = File(localPath);
    if (!file.existsSync()) return null;
    final rawBytes = await file.readAsBytes();
    final bytes = await _maybeCompress(rawBytes, maxWidth: avatarMaxWidth, maxHeight: avatarMaxHeight);
    return _hashBytes(bytes);
  }

  Future<String?> uploadProfileAvatar(String? localPath) async {
    if (localPath == null || localPath.isEmpty) return null;
    final file = File(localPath);
    if (!file.existsSync()) return null;

    final rawBytes = await file.readAsBytes();
    final bytes = await _maybeCompress(rawBytes, maxWidth: avatarMaxWidth, maxHeight: avatarMaxHeight);
    if (bytes.length > maxAssetBytes) {
      throw StateError('Profile avatar exceeds maximum allowed size of 5 MiB');
    }
    final mimeType = _detectMimeType(bytes);
    if (mimeType == null) {
      throw const FormatException('Unsupported profile image format (expected PNG, JPEG, or WebP)');
    }

    final assetId = _hashBytes(bytes);
    if (!_uploadedAssets.contains(assetId)) {
      await _syncService.uploadAsset(assetId: assetId, bytes: bytes, contentType: mimeType, kind: 'profile');
      _uploadedAssets.add(assetId);
    }
    return assetId;
  }

  Future<String?> downloadProfileAvatar(String? assetId) async {
    if (assetId == null || !isValidAssetId(assetId)) return null;
    final bytes = await ensureAssetCached(assetId);
    if (bytes == null) return null;

    final mimeType = _detectMimeType(bytes);
    final ext = _extensionForMimeType(mimeType);
    if (ext == null) {
      throw const FormatException('Downloaded profile avatar has unsupported image format');
    }

    final base = await _baseDirProvider();
    final file = _resolveContainedFile(base, 'profile_$assetId.$ext');
    if (!file.existsSync()) {
      await file.writeAsBytes(bytes, flush: true);
    }
    return file.path;
  }
}
