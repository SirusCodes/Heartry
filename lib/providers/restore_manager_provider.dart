import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/backup_model/backup_model.dart';
import '../utils/app_logger.dart';
import 'backup_restore_manager_provider.dart';

final restoreManagerProvider = NotifierProvider<RestoreManagerProvider, RestoreState>(RestoreManagerProvider.new);

class RestoreManagerProvider extends Notifier<RestoreState> {
  List<(String id, DateTime dateTime)> _cachedBackups = [];
  int _previewRequestId = 0;

  Future<void> checkBackup() async {
    state = const SearchingBackupRestoreState();
    try {
      final backups = await ref.read(backupRestoreManagerProvider).getAllBackups();

      if (backups == null || backups.isEmpty) {
        state = const NotFoundBackupRestoreState();
        return;
      }

      _cachedBackups = backups;
      state = FoundBackupsRestoreState(backups: backups, selectedBackupId: backups.first.$1);
    } catch (e, st) {
      AppLogger.instance.error('Failed to check Drive backups', error: e, stackTrace: st);
      state = ErrorRestoreState(e);
    }
  }

  void selectBackup(String backupId) {
    if (state is FoundBackupsRestoreState) {
      state = FoundBackupsRestoreState(backups: _cachedBackups, selectedBackupId: backupId);
    }
  }

  Future<void> selectBackupForPreview(String backupId) async {
    final requestId = ++_previewRequestId;
    final backupTuple = _cachedBackups.firstWhere((b) => b.$1 == backupId, orElse: () => (backupId, DateTime.now()));

    state = PreviewBackupRestoreState(backupId: backupId, dateTime: backupTuple.$2, isLoading: true);

    try {
      final backupModel = await ref.read(backupRestoreManagerProvider).getBackupModel(backupId);
      if (requestId != _previewRequestId) return;

      state = PreviewBackupRestoreState(
        backupId: backupId,
        dateTime: backupTuple.$2,
        backupModel: backupModel,
        isLoading: false,
      );
    } catch (e, st) {
      AppLogger.instance.error('Failed to preview Drive backup', error: e, stackTrace: st);
      if (requestId != _previewRequestId) return;
      state = PreviewBackupRestoreState(backupId: backupId, dateTime: backupTuple.$2, isLoading: false, error: e);
    }
  }

  void backToBackupList() {
    _previewRequestId++;
    if (_cachedBackups.isNotEmpty) {
      String? selectedId;
      if (state is PreviewBackupRestoreState) {
        selectedId = (state as PreviewBackupRestoreState).backupId;
      }
      state = FoundBackupsRestoreState(
        backups: _cachedBackups,
        selectedBackupId: selectedId ?? _cachedBackups.first.$1,
      );
    } else {
      state = const IdleRestoreState();
    }
  }

  Future<void> restore(String backupId) async {
    state = const RestoringRestoreState();
    try {
      await ref.read(backupRestoreManagerProvider).restore(backupId);
      state = const SuccessRestoreState();
    } catch (e, st) {
      AppLogger.instance.error('Failed to restore Drive backup', error: e, stackTrace: st);
      state = ErrorRestoreState(e);
    }
  }

  @override
  RestoreState build() {
    return const IdleRestoreState();
  }
}

sealed class RestoreState {
  const RestoreState();

  String localizedMessage(AppLocalizations l10n, String localeTag);
}

class IdleRestoreState extends RestoreState {
  const IdleRestoreState();

  @override
  String localizedMessage(AppLocalizations l10n, String localeTag) => l10n.restoreIdleMessage;
}

class SearchingBackupRestoreState extends RestoreState {
  const SearchingBackupRestoreState();

  @override
  String localizedMessage(AppLocalizations l10n, String localeTag) => l10n.restoreSearchingMessage;
}

class FoundBackupsRestoreState extends RestoreState {
  const FoundBackupsRestoreState({required this.backups, this.selectedBackupId});

  final List<(String id, DateTime dateTime)> backups;
  final String? selectedBackupId;

  @override
  String localizedMessage(AppLocalizations l10n, String localeTag) => l10n.restoreFoundBackups(backups.length);
}

class PreviewBackupRestoreState extends RestoreState {
  const PreviewBackupRestoreState({
    required this.backupId,
    required this.dateTime,
    this.backupModel,
    this.isLoading = false,
    this.error,
  });

  final String backupId;
  final DateTime dateTime;
  final BackupModel? backupModel;
  final bool isLoading;
  final Object? error;

  @override
  String localizedMessage(AppLocalizations l10n, String localeTag) =>
      l10n.restorePreviewMessage(DateFormat.yMMMEd(localeTag).format(dateTime));
}

class NotFoundBackupRestoreState extends RestoreState {
  const NotFoundBackupRestoreState();

  @override
  String localizedMessage(AppLocalizations l10n, String localeTag) => l10n.restoreNotFoundMessage;
}

class RestoringRestoreState extends RestoreState {
  const RestoringRestoreState();

  @override
  String localizedMessage(AppLocalizations l10n, String localeTag) => l10n.restoreRestoringMessage;
}

class SuccessRestoreState extends RestoreState {
  const SuccessRestoreState();

  @override
  String localizedMessage(AppLocalizations l10n, String localeTag) => l10n.restoreSuccessMessage;
}

class ErrorRestoreState extends RestoreState {
  const ErrorRestoreState(this.error);

  final Object error;

  @override
  String localizedMessage(AppLocalizations l10n, String localeTag) => l10n.restoreErrorMessage(error.toString());
}
