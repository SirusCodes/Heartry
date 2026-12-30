import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartry/services/asset_sync_service.dart';
import 'package:heartry/services/sync_service.dart';

import 'helpers/fake_sync_service.dart';

final Uint8List _pngBytes = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 42, 43, 44, 45]);
final Uint8List _jpegBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46]);
final Uint8List _webpBytes = Uint8List.fromList([
  0x52, 0x49, 0x46, 0x46, // RIFF
  0x10, 0x00, 0x00, 0x00, // size
  0x57, 0x45, 0x42, 0x50, // WEBP
  0x56, 0x50, 0x38, 0x20,
]);

void main() {
  late Directory tempDir;
  late FakeSyncService api;
  late AssetSyncService service;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('heartry_asset_test_');
    api = FakeSyncService();
    service = AssetSyncService(
      syncService: api,
      baseDirProvider: () async => tempDir,
      compressor: (bytes, {required maxWidth, required maxHeight, required quality}) async => bytes,
    );
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('extracts inline image_base64 recursively and hydrates back', () async {
    final b64 = base64Encode(_pngBytes);
    final treeJson = jsonEncode({
      'type': 'image_background',
      'image_base64': b64,
      'next': {
        'type': 'blur_overlay',
        'blur': 5.0,
        'next': {'type': 'text'},
      },
    });

    final extracted = await service.extractTemplateAssets(treeJson);
    final extractedMap = jsonDecode(extracted) as Map<String, dynamic>;
    expect(extractedMap['image_base64'], isNull);
    expect(extractedMap['image_asset_id'], isA<String>());
    expect((extractedMap['image_asset_id'] as String).length, 64);
    expect(api.uploadAssetCount, 1);

    final cacheDir = Directory('${tempDir.path}/sync_assets');
    if (cacheDir.existsSync()) await cacheDir.delete(recursive: true);

    final hydrated = await service.hydrateTemplateAssets(extracted);
    final hydratedMap = jsonDecode(hydrated) as Map<String, dynamic>;
    expect(hydratedMap['image_base64'], b64);
    expect(api.downloadAssetCount, 1);
  });

  test('clearUploadedCache forces re-upload of previously uploaded asset', () async {
    final treeJson = jsonEncode({'type': 'image_background', 'image_base64': base64Encode(_pngBytes)});

    await service.extractTemplateAssets(treeJson);
    expect(api.uploadAssetCount, 1);

    // Deduped in memory
    await service.extractTemplateAssets(treeJson);
    expect(api.uploadAssetCount, 1);

    service.clearUploadedCache();
    await service.extractTemplateAssets(treeJson);
    expect(api.uploadAssetCount, 2);
  });

  test('uploadToServer: false caches locally without uploading', () async {
    final treeJson = jsonEncode({'type': 'image_background', 'image_base64': base64Encode(_pngBytes)});

    final extracted = await service.extractTemplateAssets(treeJson, uploadToServer: false);
    final map = jsonDecode(extracted) as Map<String, dynamic>;
    expect(map['image_asset_id'], sha256.convert(_pngBytes).toString());
    expect(api.uploadAssetCount, 0);

    final cached = await service.ensureAssetCached(map['image_asset_id'] as String, downloadMissing: false);
    expect(cached, _pngBytes);
  });

  test('rejects invalid assetId and path traversal attempts', () async {
    await expectLater(() => service.ensureAssetCached('not-a-hash'), throwsArgumentError);
    await expectLater(() => service.ensureAssetCached('../etc/passwd'), throwsArgumentError);
    await expectLater(() => service.ensureAssetCached('A' * 64), throwsArgumentError);
    await expectLater(() => service.ensureAssetCached('a' * 63), throwsArgumentError);

    expect(await service.downloadProfileAvatar('../escape'), isNull);
    expect(await service.downloadProfileAvatar('not-valid'), isNull);
  });

  test('compressor runs before hashing and skips output >= input', () async {
    final smaller = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 1]);
    final larger = Uint8List.fromList([..._pngBytes, 1, 2, 3, 4, 5, 6]);
    var compressorCalls = 0;

    final compressingService = AssetSyncService(
      syncService: api,
      baseDirProvider: () async => tempDir,
      compressor: (bytes, {required maxWidth, required maxHeight, required quality}) async {
        compressorCalls++;
        return smaller;
      },
    );

    final extractedSmaller = await compressingService.extractTemplateAssets(
      jsonEncode({'image_base64': base64Encode(_pngBytes)}),
    );
    expect(compressorCalls, 1);
    final smallerId = (jsonDecode(extractedSmaller) as Map<String, dynamic>)['image_asset_id'] as String;
    expect(smallerId, sha256.convert(smaller).toString());
    expect(api.assetStore[smallerId], smaller);

    final skippingService = AssetSyncService(
      syncService: api,
      baseDirProvider: () async => tempDir,
      compressor: (bytes, {required maxWidth, required maxHeight, required quality}) async => larger,
    );

    final extractedOriginal = await skippingService.extractTemplateAssets(
      jsonEncode({'image_base64': base64Encode(_pngBytes)}),
    );
    final originalId = (jsonDecode(extractedOriginal) as Map<String, dynamic>)['image_asset_id'] as String;
    expect(originalId, sha256.convert(_pngBytes).toString());
  });

  test('downloads via .tmp, verifies SHA-256, and leaves no .tmp on hash mismatch', () async {
    final validId = sha256.convert(_pngBytes).toString();
    api.assetStore[validId] = _pngBytes;

    final downloaded = await service.ensureAssetCached(validId);
    expect(downloaded, _pngBytes);
    final cacheDir = Directory('${tempDir.path}/sync_assets');
    expect(File('${cacheDir.path}/$validId.tmp').existsSync(), isFalse);
    expect(File('${cacheDir.path}/$validId').existsSync(), isTrue);

    // Corrupt server bytes -> hash mismatch throws and does not write final file
    final badId = sha256.convert(_jpegBytes).toString();
    api.assetStore[badId] = Uint8List.fromList([1, 2, 3, 4]);
    await expectLater(() => service.ensureAssetCached(badId), throwsA(isA<StateError>()));
    expect(File('${cacheDir.path}/$badId').existsSync(), isFalse);
    expect(File('${cacheDir.path}/$badId.tmp').existsSync(), isFalse);
  });

  test('enforces 5 MiB size cap on template assets and profile avatars', () async {
    final oversized = Uint8List(AssetSyncService.maxAssetBytes + 1);
    oversized.setRange(0, _pngBytes.length, _pngBytes);

    await expectLater(
      () => service.extractTemplateAssets(jsonEncode({'image_base64': base64Encode(oversized)})),
      throwsA(isA<StateError>()),
    );

    final avatarFile = File('${tempDir.path}/big.png');
    await avatarFile.writeAsBytes(oversized);
    await expectLater(() => service.uploadProfileAvatar(avatarFile.path), throwsA(isA<StateError>()));
  });

  test('uploads and downloads WebP profile avatar with .webp extension', () async {
    final avatarFile = File('${tempDir.path}/avatar.webp');
    await avatarFile.writeAsBytes(_webpBytes);

    final assetId = await service.uploadProfileAvatar(avatarFile.path);
    expect(assetId, sha256.convert(_webpBytes).toString());
    expect(api.uploadedAssetContentTypes.last, 'image/webp');
    expect(api.uploadedAssetKinds.last, 'profile');

    final downloadedPath = await service.downloadProfileAvatar(assetId);
    expect(downloadedPath, isNotNull);
    expect(downloadedPath!, endsWith('.webp'));
    expect(File(downloadedPath).existsSync(), isTrue);
  });

  test('malformed base64 is skipped without crashing extraction', () async {
    final treeJson = jsonEncode({'type': 'image_background', 'image_base64': '%%%NOT-VALID-BASE64%%%'});
    final extracted = await service.extractTemplateAssets(treeJson);
    final map = jsonDecode(extracted) as Map<String, dynamic>;
    expect(map['image_asset_id'], isNull);
    expect(api.uploadAssetCount, 0);
  });

  test('downloadAsset 404 propagates SyncApiException', () async {
    final missingId = sha256.convert(Uint8List.fromList([9, 9, 9])).toString();
    await expectLater(() => service.ensureAssetCached(missingId), throwsA(isA<SyncApiException>()));
  });
}
