import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'sync_models.g.dart';

DateTime _epochMillisToUtc(num value) => DateTime.fromMillisecondsSinceEpoch(value.toInt(), isUtc: true);

DateTime _nullableEpochMillisToUtc(num? value) =>
    DateTime.fromMillisecondsSinceEpoch((value ?? 0).toInt(), isUtc: true);

Object? _readLastSyncedSeq(Map<dynamic, dynamic> json, String key) => json['lastSyncedSeq'] ?? json['last_synced_seq'];

Object? _readLastSeenAt(Map<dynamic, dynamic> json, String key) => json['lastSeenAt'] ?? json['last_seen_at'];

bool _toBool(Object? value) => value == true || value == 1;

@JsonSerializable(createFactory: false, includeIfNull: false)
class SyncDeviceInput extends Equatable {
  const SyncDeviceInput({required this.id, required this.name, required this.platform, this.appVersion});

  final String id;
  final String name;
  final String platform;
  final String? appVersion;

  Map<String, dynamic> toJson() => _$SyncDeviceInputToJson(this);

  @override
  List<Object?> get props => [id, name, platform, appVersion];
}

@JsonSerializable(createFactory: false, explicitToJson: true)
class SyncLoginRequest extends Equatable {
  const SyncLoginRequest({required this.idToken, required this.device});

  final String idToken;
  final SyncDeviceInput device;

  Map<String, dynamic> toJson() => _$SyncLoginRequestToJson(this);

  @override
  List<Object?> get props => [idToken, device];
}

@JsonSerializable(createFactory: false)
class SyncRefreshRequest extends Equatable {
  const SyncRefreshRequest({required this.refreshToken});

  final String refreshToken;

  Map<String, dynamic> toJson() => _$SyncRefreshRequestToJson(this);

  @override
  List<Object?> get props => [refreshToken];
}

@JsonSerializable(createToJson: false)
class SyncRefreshResponse {
  const SyncRefreshResponse({required this.accessToken, required this.refreshToken, required this.expiresIn});

  final String accessToken;
  final String refreshToken;
  final int expiresIn;

  factory SyncRefreshResponse.fromJson(Map<String, dynamic> json) => _$SyncRefreshResponseFromJson(json);
}

@JsonSerializable(createFactory: false)
class SyncLinkAccountRequest extends Equatable {
  const SyncLinkAccountRequest({required this.idToken});

  final String idToken;

  Map<String, dynamic> toJson() => _$SyncLinkAccountRequestToJson(this);

  @override
  List<Object?> get props => [idToken];
}

@JsonSerializable(createToJson: false)
class SyncLinkAccountResponse {
  const SyncLinkAccountResponse({required this.account});

  final SyncAuthAccount account;

  factory SyncLinkAccountResponse.fromJson(Map<String, dynamic> json) => _$SyncLinkAccountResponseFromJson(json);
}

@JsonSerializable(createToJson: false)
class SyncAuthAccountsResponse {
  const SyncAuthAccountsResponse({required this.accounts});

  final List<SyncAuthAccount> accounts;

  factory SyncAuthAccountsResponse.fromJson(Map<String, dynamic> json) => _$SyncAuthAccountsResponseFromJson(json);
}

@JsonSerializable(createFactory: false, includeIfNull: false)
class UpdateBackupSettingsRequest extends Equatable {
  const UpdateBackupSettingsRequest({
    this.cloudSyncEnabled,
    this.driveBackupEnabled,
    this.backupDeviceId,
    this.updateBackupDeviceId = false,
  });

  final bool? cloudSyncEnabled;
  final bool? driveBackupEnabled;
  @JsonKey(includeToJson: false)
  final String? backupDeviceId;
  @JsonKey(includeToJson: false)
  final bool updateBackupDeviceId;

  Map<String, dynamic> toJson() => {
    ..._$UpdateBackupSettingsRequestToJson(this),
    if (updateBackupDeviceId) 'backupDeviceId': backupDeviceId,
  };

  @override
  List<Object?> get props => [cloudSyncEnabled, driveBackupEnabled, backupDeviceId, updateBackupDeviceId];
}

@JsonSerializable(createToJson: false)
class SyncBackupSettingsResponse {
  const SyncBackupSettingsResponse({required this.backupSettings});

  final SyncBackupSettings backupSettings;

  factory SyncBackupSettingsResponse.fromJson(Map<String, dynamic> json) => _$SyncBackupSettingsResponseFromJson(json);
}

@JsonSerializable()
class SyncPoemPushItem extends Equatable {
  const SyncPoemPushItem({
    required this.syncId,
    required this.baseVersion,
    required this.title,
    required this.poem,
    required this.poemRichJson,
    this.createdAt,
    this.lastEdit,
    this.deletedAt,
    this.isHardDeleted = false,
    this.updatedAt,
  });

  final String syncId;
  final int baseVersion;
  @JsonKey(defaultValue: '')
  final String title;
  @JsonKey(defaultValue: '')
  final String poem;
  @JsonKey(defaultValue: '[]')
  final String poemRichJson;
  final int? createdAt;
  final int? lastEdit;
  final int? deletedAt;
  @JsonKey(fromJson: _toBool, defaultValue: false)
  final bool isHardDeleted;
  final int? updatedAt;

  factory SyncPoemPushItem.fromJson(Map<String, dynamic> json) => _$SyncPoemPushItemFromJson(json);

  Map<String, dynamic> toJson() => _$SyncPoemPushItemToJson(this);

  @override
  List<Object?> get props => [
    syncId,
    baseVersion,
    title,
    poem,
    poemRichJson,
    createdAt,
    lastEdit,
    deletedAt,
    isHardDeleted,
    updatedAt,
  ];
}

@JsonSerializable()
class SyncTemplatePushItem extends Equatable {
  const SyncTemplatePushItem({
    required this.syncId,
    required this.baseVersion,
    required this.name,
    required this.dataJson,
    this.isDefault = false,
    this.deletedAt,
    this.updatedAt,
  });

  final String syncId;
  final int baseVersion;
  @JsonKey(defaultValue: '')
  final String name;
  @JsonKey(defaultValue: '{}')
  final String dataJson;
  @JsonKey(fromJson: _toBool, defaultValue: false)
  final bool isDefault;
  final int? deletedAt;
  final int? updatedAt;

  factory SyncTemplatePushItem.fromJson(Map<String, dynamic> json) => _$SyncTemplatePushItemFromJson(json);

  Map<String, dynamic> toJson() => _$SyncTemplatePushItemToJson(this);

  @override
  List<Object?> get props => [syncId, baseVersion, name, dataJson, isDefault, deletedAt, updatedAt];
}

@JsonSerializable()
class SyncPrefsPushItem extends Equatable {
  const SyncPrefsPushItem({
    required this.baseVersion,
    this.name,
    this.profileAssetId,
    this.theme = 'System Default',
    this.accentColor,
    this.updatedAt,
  });

  final int baseVersion;
  final String? name;
  final String? profileAssetId;
  @JsonKey(defaultValue: 'System Default')
  final String theme;
  final int? accentColor;
  final int? updatedAt;

  factory SyncPrefsPushItem.fromJson(Map<String, dynamic> json) => _$SyncPrefsPushItemFromJson(json);

  Map<String, dynamic> toJson() => _$SyncPrefsPushItemToJson(this);

  @override
  List<Object?> get props => [baseVersion, name, profileAssetId, theme, accentColor, updatedAt];
}

@JsonSerializable(createFactory: false, explicitToJson: true, includeIfNull: false)
class SyncPushRequest extends Equatable {
  const SyncPushRequest({this.poems = const [], this.templates = const [], this.prefs});

  final List<SyncPoemPushItem> poems;
  final List<SyncTemplatePushItem> templates;
  final SyncPrefsPushItem? prefs;

  Map<String, dynamic> toJson() => _$SyncPushRequestToJson(this);

  @override
  List<Object?> get props => [poems, templates, prefs];
}

@JsonSerializable()
class SyncPoemRecord extends Equatable {
  const SyncPoemRecord({
    required this.syncId,
    this.title = '',
    this.poem = '',
    this.poemRichJson = '[]',
    this.createdAt,
    this.lastEdit,
    this.deletedAt,
    this.isHardDeleted = false,
    this.updatedAt,
    this.version = 0,
    this.syncSeq = 0,
  });

  final String syncId;
  @JsonKey(defaultValue: '')
  final String title;
  @JsonKey(defaultValue: '')
  final String poem;
  @JsonKey(defaultValue: '[]')
  final String poemRichJson;
  final int? createdAt;
  final int? lastEdit;
  final int? deletedAt;
  @JsonKey(fromJson: _toBool, defaultValue: false)
  final bool isHardDeleted;
  final int? updatedAt;
  @JsonKey(defaultValue: 0)
  final int version;
  @JsonKey(defaultValue: 0)
  final int syncSeq;

  factory SyncPoemRecord.fromJson(Map<String, dynamic> json) => _$SyncPoemRecordFromJson(json);

  Map<String, dynamic> toJson() => _$SyncPoemRecordToJson(this);

  @override
  List<Object?> get props => [
    syncId,
    title,
    poem,
    poemRichJson,
    createdAt,
    lastEdit,
    deletedAt,
    isHardDeleted,
    updatedAt,
    version,
    syncSeq,
  ];
}

@JsonSerializable()
class SyncTemplateRecord extends Equatable {
  const SyncTemplateRecord({
    required this.syncId,
    this.name = '',
    this.dataJson = '{}',
    this.isDefault = false,
    this.deletedAt,
    this.updatedAt,
    this.version = 0,
    this.syncSeq = 0,
  });

  final String syncId;
  @JsonKey(defaultValue: '')
  final String name;
  @JsonKey(defaultValue: '{}')
  final String dataJson;
  @JsonKey(fromJson: _toBool, defaultValue: false)
  final bool isDefault;
  final int? deletedAt;
  final int? updatedAt;
  @JsonKey(defaultValue: 0)
  final int version;
  @JsonKey(defaultValue: 0)
  final int syncSeq;

  factory SyncTemplateRecord.fromJson(Map<String, dynamic> json) => _$SyncTemplateRecordFromJson(json);

  Map<String, dynamic> toJson() => _$SyncTemplateRecordToJson(this);

  @override
  List<Object?> get props => [syncId, name, dataJson, isDefault, deletedAt, updatedAt, version, syncSeq];
}

@JsonSerializable()
class SyncPrefsRecord extends Equatable {
  const SyncPrefsRecord({
    this.name,
    this.profileAssetId,
    this.theme = 'System Default',
    this.accentColor,
    this.updatedAt,
    this.version = 0,
    this.syncSeq = 0,
  });

  final String? name;
  final String? profileAssetId;
  @JsonKey(defaultValue: 'System Default')
  final String theme;
  final int? accentColor;
  final int? updatedAt;
  @JsonKey(defaultValue: 0)
  final int version;
  @JsonKey(defaultValue: 0)
  final int syncSeq;

  factory SyncPrefsRecord.fromJson(Map<String, dynamic> json) => _$SyncPrefsRecordFromJson(json);

  Map<String, dynamic> toJson() => _$SyncPrefsRecordToJson(this);

  @override
  List<Object?> get props => [name, profileAssetId, theme, accentColor, updatedAt, version, syncSeq];
}

@JsonSerializable(createToJson: false)
class SyncUser extends Equatable {
  const SyncUser({required this.id, required this.primaryEmail, this.displayName, this.avatarUrl});

  final String id;
  final String primaryEmail;
  final String? displayName;
  final String? avatarUrl;

  factory SyncUser.fromJson(Map<String, dynamic> json) => _$SyncUserFromJson(json);

  @override
  List<Object?> get props => [id, primaryEmail, displayName, avatarUrl];
}

@JsonSerializable(createToJson: false)
class SyncAuthAccount extends Equatable {
  const SyncAuthAccount({required this.id, required this.provider, this.email, required this.createdAt});

  final String id;
  final String provider;
  final String? email;
  @JsonKey(fromJson: _epochMillisToUtc)
  final DateTime createdAt;

  factory SyncAuthAccount.fromJson(Map<String, dynamic> json) => _$SyncAuthAccountFromJson(json);

  @override
  List<Object?> get props => [id, provider, email, createdAt];
}

@JsonSerializable(createToJson: false)
class SyncDevice extends Equatable {
  const SyncDevice({
    required this.id,
    required this.name,
    required this.platform,
    this.appVersion,
    required this.lastSyncedSeq,
    required this.lastSeenAt,
  });

  final String id;
  final String name;
  final String platform;
  final String? appVersion;
  @JsonKey(readValue: _readLastSyncedSeq, defaultValue: 0)
  final int lastSyncedSeq;
  @JsonKey(readValue: _readLastSeenAt, fromJson: _nullableEpochMillisToUtc)
  final DateTime lastSeenAt;

  factory SyncDevice.fromJson(Map<String, dynamic> json) => _$SyncDeviceFromJson(json);

  @override
  List<Object?> get props => [id, name, platform, appVersion, lastSyncedSeq, lastSeenAt];
}

@JsonSerializable()
class SyncBackupSettings extends Equatable {
  const SyncBackupSettings({this.cloudSyncEnabled = false, this.driveBackupEnabled = false, this.backupDeviceId});

  @JsonKey(defaultValue: false)
  final bool cloudSyncEnabled;
  @JsonKey(defaultValue: false)
  final bool driveBackupEnabled;
  final String? backupDeviceId;

  factory SyncBackupSettings.fromJson(Map<String, dynamic> json) => _$SyncBackupSettingsFromJson(json);

  Map<String, dynamic> toJson() => _$SyncBackupSettingsToJson(this);

  @override
  List<Object?> get props => [cloudSyncEnabled, driveBackupEnabled, backupDeviceId];
}

@JsonSerializable(createToJson: false)
class SyncLoginResult {
  const SyncLoginResult({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    required this.user,
    required this.device,
    required this.backupSettings,
  });

  final String accessToken;
  final String refreshToken;
  final int expiresIn;
  final SyncUser user;
  final SyncDevice device;
  final SyncBackupSettings backupSettings;

  factory SyncLoginResult.fromJson(Map<String, dynamic> json) => _$SyncLoginResultFromJson(json);
}

@JsonSerializable(createToJson: false)
class SyncMeResult {
  const SyncMeResult({
    required this.user,
    required this.authAccounts,
    required this.device,
    required this.backupSettings,
  });

  final SyncUser user;
  final List<SyncAuthAccount> authAccounts;
  final SyncDevice device;
  final SyncBackupSettings backupSettings;

  factory SyncMeResult.fromJson(Map<String, dynamic> json) => _$SyncMeResultFromJson(json);
}

@JsonSerializable(createToJson: false)
class SyncDevicesResult {
  const SyncDevicesResult({required this.devices, required this.backupSettings});

  final List<SyncDevice> devices;
  final SyncBackupSettings backupSettings;

  factory SyncDevicesResult.fromJson(Map<String, dynamic> json) => _$SyncDevicesResultFromJson(json);
}

@JsonSerializable(createToJson: false)
class SyncAcceptedItem {
  const SyncAcceptedItem({
    required this.entityType,
    required this.syncId,
    required this.version,
    required this.syncSeq,
  });

  final String entityType;
  final String syncId;
  final int version;
  final int syncSeq;

  factory SyncAcceptedItem.fromJson(Map<String, dynamic> json) => _$SyncAcceptedItemFromJson(json);
}

@JsonSerializable(createToJson: false)
class SyncConflictItem {
  const SyncConflictItem({required this.entityType, required this.syncId, this.serverRecord, this.status});

  final String entityType;
  final String syncId;
  final Map<String, dynamic>? serverRecord;
  final String? status;

  factory SyncConflictItem.fromJson(Map<String, dynamic> json) => _$SyncConflictItemFromJson(json);
}

@JsonSerializable(createToJson: false)
class SyncPushResponse {
  const SyncPushResponse({required this.accepted, required this.conflicts, required this.serverSeq});

  final List<SyncAcceptedItem> accepted;
  final List<SyncConflictItem> conflicts;
  final int serverSeq;

  factory SyncPushResponse.fromJson(Map<String, dynamic> json) => _$SyncPushResponseFromJson(json);
}

@JsonSerializable(createToJson: false)
class SyncPullResponse {
  const SyncPullResponse({
    required this.resetRequired,
    required this.poems,
    required this.templates,
    this.prefs,
    required this.nextCursor,
    required this.hasMore,
    required this.serverSeq,
    required this.backupSettings,
  });

  @JsonKey(defaultValue: false)
  final bool resetRequired;
  final List<SyncPoemRecord> poems;
  final List<SyncTemplateRecord> templates;
  final SyncPrefsRecord? prefs;
  final int nextCursor;
  @JsonKey(defaultValue: false)
  final bool hasMore;
  final int serverSeq;
  final SyncBackupSettings backupSettings;

  factory SyncPullResponse.fromJson(Map<String, dynamic> json) => _$SyncPullResponseFromJson(json);
}

String computePoemContentHash({
  required String title,
  required String poem,
  required String poemRichJson,
  DateTime? deletedAt,
  bool isHardDeleted = false,
}) {
  final deletedAtSec = deletedAt != null ? deletedAt.toUtc().millisecondsSinceEpoch ~/ 1000 : null;
  final canonical = jsonEncode({'t': title, 'p': poem, 'r': poemRichJson, 'd': deletedAtSec, 'h': isHardDeleted});
  return sha256.convert(utf8.encode(canonical)).toString();
}

String computeTemplateContentHash({
  required String name,
  required String dataJson,
  required bool isDefault,
  DateTime? deletedAt,
}) {
  final deletedAtSec = deletedAt != null ? deletedAt.toUtc().millisecondsSinceEpoch ~/ 1000 : null;
  final canonical = jsonEncode({'n': name, 'd': dataJson, 'def': isDefault, 'del': deletedAtSec});
  return sha256.convert(utf8.encode(canonical)).toString();
}
