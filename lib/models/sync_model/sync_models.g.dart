// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Map<String, dynamic> _$SyncDeviceInputToJson(SyncDeviceInput instance) => <String, dynamic>{
  'stringify': ?instance.stringify,
  'id': instance.id,
  'name': instance.name,
  'platform': instance.platform,
  'appVersion': ?instance.appVersion,
  'props': instance.props,
};

Map<String, dynamic> _$SyncLoginRequestToJson(SyncLoginRequest instance) => <String, dynamic>{
  'stringify': instance.stringify,
  'idToken': instance.idToken,
  'device': instance.device.toJson(),
  'props': instance.props,
};

Map<String, dynamic> _$SyncRefreshRequestToJson(SyncRefreshRequest instance) => <String, dynamic>{
  'stringify': instance.stringify,
  'refreshToken': instance.refreshToken,
  'props': instance.props,
};

SyncRefreshResponse _$SyncRefreshResponseFromJson(Map<String, dynamic> json) => SyncRefreshResponse(
  accessToken: json['accessToken'] as String,
  refreshToken: json['refreshToken'] as String,
  expiresIn: (json['expiresIn'] as num).toInt(),
);

Map<String, dynamic> _$SyncLinkAccountRequestToJson(SyncLinkAccountRequest instance) => <String, dynamic>{
  'stringify': instance.stringify,
  'idToken': instance.idToken,
  'props': instance.props,
};

SyncLinkAccountResponse _$SyncLinkAccountResponseFromJson(Map<String, dynamic> json) =>
    SyncLinkAccountResponse(account: SyncAuthAccount.fromJson(json['account'] as Map<String, dynamic>));

SyncAuthAccountsResponse _$SyncAuthAccountsResponseFromJson(Map<String, dynamic> json) => SyncAuthAccountsResponse(
  accounts: (json['accounts'] as List<dynamic>)
      .map((e) => SyncAuthAccount.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$UpdateBackupSettingsRequestToJson(UpdateBackupSettingsRequest instance) => <String, dynamic>{
  'stringify': ?instance.stringify,
  'cloudSyncEnabled': ?instance.cloudSyncEnabled,
  'driveBackupEnabled': ?instance.driveBackupEnabled,
  'props': instance.props,
};

SyncBackupSettingsResponse _$SyncBackupSettingsResponseFromJson(Map<String, dynamic> json) =>
    SyncBackupSettingsResponse(
      backupSettings: SyncBackupSettings.fromJson(json['backupSettings'] as Map<String, dynamic>),
    );

SyncPoemPushItem _$SyncPoemPushItemFromJson(Map<String, dynamic> json) => SyncPoemPushItem(
  syncId: json['syncId'] as String,
  baseVersion: (json['baseVersion'] as num).toInt(),
  title: json['title'] as String? ?? '',
  poem: json['poem'] as String? ?? '',
  poemRichJson: json['poemRichJson'] as String? ?? '[]',
  createdAt: (json['createdAt'] as num?)?.toInt(),
  lastEdit: (json['lastEdit'] as num?)?.toInt(),
  deletedAt: (json['deletedAt'] as num?)?.toInt(),
  isHardDeleted: json['isHardDeleted'] == null ? false : _toBool(json['isHardDeleted']),
  updatedAt: (json['updatedAt'] as num?)?.toInt(),
);

Map<String, dynamic> _$SyncPoemPushItemToJson(SyncPoemPushItem instance) => <String, dynamic>{
  'syncId': instance.syncId,
  'baseVersion': instance.baseVersion,
  'title': instance.title,
  'poem': instance.poem,
  'poemRichJson': instance.poemRichJson,
  'createdAt': instance.createdAt,
  'lastEdit': instance.lastEdit,
  'deletedAt': instance.deletedAt,
  'isHardDeleted': instance.isHardDeleted,
  'updatedAt': instance.updatedAt,
};

SyncTemplatePushItem _$SyncTemplatePushItemFromJson(Map<String, dynamic> json) => SyncTemplatePushItem(
  syncId: json['syncId'] as String,
  baseVersion: (json['baseVersion'] as num).toInt(),
  name: json['name'] as String? ?? '',
  dataJson: json['dataJson'] as String? ?? '{}',
  isDefault: json['isDefault'] == null ? false : _toBool(json['isDefault']),
  deletedAt: (json['deletedAt'] as num?)?.toInt(),
  updatedAt: (json['updatedAt'] as num?)?.toInt(),
);

Map<String, dynamic> _$SyncTemplatePushItemToJson(SyncTemplatePushItem instance) => <String, dynamic>{
  'syncId': instance.syncId,
  'baseVersion': instance.baseVersion,
  'name': instance.name,
  'dataJson': instance.dataJson,
  'isDefault': instance.isDefault,
  'deletedAt': instance.deletedAt,
  'updatedAt': instance.updatedAt,
};

SyncPrefsPushItem _$SyncPrefsPushItemFromJson(Map<String, dynamic> json) => SyncPrefsPushItem(
  baseVersion: (json['baseVersion'] as num).toInt(),
  name: json['name'] as String?,
  profileAssetId: json['profileAssetId'] as String?,
  theme: json['theme'] as String? ?? 'System Default',
  accentColor: (json['accentColor'] as num?)?.toInt(),
  updatedAt: (json['updatedAt'] as num?)?.toInt(),
);

Map<String, dynamic> _$SyncPrefsPushItemToJson(SyncPrefsPushItem instance) => <String, dynamic>{
  'baseVersion': instance.baseVersion,
  'name': instance.name,
  'profileAssetId': instance.profileAssetId,
  'theme': instance.theme,
  'accentColor': instance.accentColor,
  'updatedAt': instance.updatedAt,
};

Map<String, dynamic> _$SyncPushRequestToJson(SyncPushRequest instance) => <String, dynamic>{
  'stringify': ?instance.stringify,
  'poems': instance.poems.map((e) => e.toJson()).toList(),
  'templates': instance.templates.map((e) => e.toJson()).toList(),
  'prefs': ?instance.prefs?.toJson(),
  'props': instance.props,
};

SyncPoemRecord _$SyncPoemRecordFromJson(Map<String, dynamic> json) => SyncPoemRecord(
  syncId: json['syncId'] as String,
  title: json['title'] as String? ?? '',
  poem: json['poem'] as String? ?? '',
  poemRichJson: json['poemRichJson'] as String? ?? '[]',
  createdAt: (json['createdAt'] as num?)?.toInt(),
  lastEdit: (json['lastEdit'] as num?)?.toInt(),
  deletedAt: (json['deletedAt'] as num?)?.toInt(),
  isHardDeleted: json['isHardDeleted'] == null ? false : _toBool(json['isHardDeleted']),
  updatedAt: (json['updatedAt'] as num?)?.toInt(),
  version: (json['version'] as num?)?.toInt() ?? 0,
  syncSeq: (json['syncSeq'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$SyncPoemRecordToJson(SyncPoemRecord instance) => <String, dynamic>{
  'syncId': instance.syncId,
  'title': instance.title,
  'poem': instance.poem,
  'poemRichJson': instance.poemRichJson,
  'createdAt': instance.createdAt,
  'lastEdit': instance.lastEdit,
  'deletedAt': instance.deletedAt,
  'isHardDeleted': instance.isHardDeleted,
  'updatedAt': instance.updatedAt,
  'version': instance.version,
  'syncSeq': instance.syncSeq,
};

SyncTemplateRecord _$SyncTemplateRecordFromJson(Map<String, dynamic> json) => SyncTemplateRecord(
  syncId: json['syncId'] as String,
  name: json['name'] as String? ?? '',
  dataJson: json['dataJson'] as String? ?? '{}',
  isDefault: json['isDefault'] == null ? false : _toBool(json['isDefault']),
  deletedAt: (json['deletedAt'] as num?)?.toInt(),
  updatedAt: (json['updatedAt'] as num?)?.toInt(),
  version: (json['version'] as num?)?.toInt() ?? 0,
  syncSeq: (json['syncSeq'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$SyncTemplateRecordToJson(SyncTemplateRecord instance) => <String, dynamic>{
  'syncId': instance.syncId,
  'name': instance.name,
  'dataJson': instance.dataJson,
  'isDefault': instance.isDefault,
  'deletedAt': instance.deletedAt,
  'updatedAt': instance.updatedAt,
  'version': instance.version,
  'syncSeq': instance.syncSeq,
};

SyncPrefsRecord _$SyncPrefsRecordFromJson(Map<String, dynamic> json) => SyncPrefsRecord(
  name: json['name'] as String?,
  profileAssetId: json['profileAssetId'] as String?,
  theme: json['theme'] as String? ?? 'System Default',
  accentColor: (json['accentColor'] as num?)?.toInt(),
  updatedAt: (json['updatedAt'] as num?)?.toInt(),
  version: (json['version'] as num?)?.toInt() ?? 0,
  syncSeq: (json['syncSeq'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$SyncPrefsRecordToJson(SyncPrefsRecord instance) => <String, dynamic>{
  'name': instance.name,
  'profileAssetId': instance.profileAssetId,
  'theme': instance.theme,
  'accentColor': instance.accentColor,
  'updatedAt': instance.updatedAt,
  'version': instance.version,
  'syncSeq': instance.syncSeq,
};

SyncUser _$SyncUserFromJson(Map<String, dynamic> json) => SyncUser(
  id: json['id'] as String,
  primaryEmail: json['primaryEmail'] as String,
  displayName: json['displayName'] as String?,
  avatarUrl: json['avatarUrl'] as String?,
);

SyncAuthAccount _$SyncAuthAccountFromJson(Map<String, dynamic> json) => SyncAuthAccount(
  id: json['id'] as String,
  provider: json['provider'] as String,
  email: json['email'] as String?,
  createdAt: _epochMillisToUtc(json['createdAt'] as num),
);

SyncDevice _$SyncDeviceFromJson(Map<String, dynamic> json) => SyncDevice(
  id: json['id'] as String,
  name: json['name'] as String,
  platform: json['platform'] as String,
  appVersion: json['appVersion'] as String?,
  lastSyncedSeq: (_readLastSyncedSeq(json, 'lastSyncedSeq') as num?)?.toInt() ?? 0,
  lastSeenAt: _nullableEpochMillisToUtc(_readLastSeenAt(json, 'lastSeenAt') as num?),
);

SyncBackupSettings _$SyncBackupSettingsFromJson(Map<String, dynamic> json) => SyncBackupSettings(
  cloudSyncEnabled: json['cloudSyncEnabled'] as bool? ?? false,
  driveBackupEnabled: json['driveBackupEnabled'] as bool? ?? false,
  backupDeviceId: json['backupDeviceId'] as String?,
);

Map<String, dynamic> _$SyncBackupSettingsToJson(SyncBackupSettings instance) => <String, dynamic>{
  'cloudSyncEnabled': instance.cloudSyncEnabled,
  'driveBackupEnabled': instance.driveBackupEnabled,
  'backupDeviceId': instance.backupDeviceId,
};

SyncLoginResult _$SyncLoginResultFromJson(Map<String, dynamic> json) => SyncLoginResult(
  accessToken: json['accessToken'] as String,
  refreshToken: json['refreshToken'] as String,
  expiresIn: (json['expiresIn'] as num).toInt(),
  user: SyncUser.fromJson(json['user'] as Map<String, dynamic>),
  device: SyncDevice.fromJson(json['device'] as Map<String, dynamic>),
  backupSettings: SyncBackupSettings.fromJson(json['backupSettings'] as Map<String, dynamic>),
);

SyncMeResult _$SyncMeResultFromJson(Map<String, dynamic> json) => SyncMeResult(
  user: SyncUser.fromJson(json['user'] as Map<String, dynamic>),
  authAccounts: (json['authAccounts'] as List<dynamic>)
      .map((e) => SyncAuthAccount.fromJson(e as Map<String, dynamic>))
      .toList(),
  device: SyncDevice.fromJson(json['device'] as Map<String, dynamic>),
  backupSettings: SyncBackupSettings.fromJson(json['backupSettings'] as Map<String, dynamic>),
);

SyncDevicesResult _$SyncDevicesResultFromJson(Map<String, dynamic> json) => SyncDevicesResult(
  devices: (json['devices'] as List<dynamic>).map((e) => SyncDevice.fromJson(e as Map<String, dynamic>)).toList(),
  backupSettings: SyncBackupSettings.fromJson(json['backupSettings'] as Map<String, dynamic>),
);

SyncAcceptedItem _$SyncAcceptedItemFromJson(Map<String, dynamic> json) => SyncAcceptedItem(
  entityType: json['entityType'] as String,
  syncId: json['syncId'] as String,
  version: (json['version'] as num).toInt(),
  syncSeq: (json['syncSeq'] as num).toInt(),
);

SyncConflictItem _$SyncConflictItemFromJson(Map<String, dynamic> json) => SyncConflictItem(
  entityType: json['entityType'] as String,
  syncId: json['syncId'] as String,
  serverRecord: json['serverRecord'] as Map<String, dynamic>?,
  status: json['status'] as String?,
);

SyncPushResponse _$SyncPushResponseFromJson(Map<String, dynamic> json) => SyncPushResponse(
  accepted: (json['accepted'] as List<dynamic>)
      .map((e) => SyncAcceptedItem.fromJson(e as Map<String, dynamic>))
      .toList(),
  conflicts: (json['conflicts'] as List<dynamic>)
      .map((e) => SyncConflictItem.fromJson(e as Map<String, dynamic>))
      .toList(),
  serverSeq: (json['serverSeq'] as num).toInt(),
);

SyncPullResponse _$SyncPullResponseFromJson(Map<String, dynamic> json) => SyncPullResponse(
  resetRequired: json['resetRequired'] as bool? ?? false,
  poems: (json['poems'] as List<dynamic>).map((e) => SyncPoemRecord.fromJson(e as Map<String, dynamic>)).toList(),
  templates: (json['templates'] as List<dynamic>)
      .map((e) => SyncTemplateRecord.fromJson(e as Map<String, dynamic>))
      .toList(),
  prefs: json['prefs'] == null ? null : SyncPrefsRecord.fromJson(json['prefs'] as Map<String, dynamic>),
  nextCursor: (json['nextCursor'] as num).toInt(),
  hasMore: json['hasMore'] as bool? ?? false,
  serverSeq: (json['serverSeq'] as num).toInt(),
  backupSettings: SyncBackupSettings.fromJson(json['backupSettings'] as Map<String, dynamic>),
);
