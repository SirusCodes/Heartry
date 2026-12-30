import 'package:equatable/equatable.dart';

import '../../database/database.dart';

sealed class SyncEngineState extends Equatable {
  const SyncEngineState({this.lastSyncedAt, this.pendingConflicts = const []});

  final DateTime? lastSyncedAt;
  final List<SyncConflictModel> pendingConflicts;

  int get conflictCount => pendingConflicts.length;

  @override
  List<Object?> get props => [lastSyncedAt, pendingConflicts];
}

class SyncEngineDisabled extends SyncEngineState {
  const SyncEngineDisabled({super.lastSyncedAt, super.pendingConflicts});
}

class SyncEngineIdle extends SyncEngineState {
  const SyncEngineIdle({super.lastSyncedAt, super.pendingConflicts});
}

class SyncEngineSyncing extends SyncEngineState {
  const SyncEngineSyncing({super.lastSyncedAt, super.pendingConflicts});
}

class SyncEngineHasConflicts extends SyncEngineState {
  const SyncEngineHasConflicts({super.lastSyncedAt, required super.pendingConflicts});
}

class SyncEngineError extends SyncEngineState {
  const SyncEngineError({required this.message, super.lastSyncedAt, super.pendingConflicts});

  final String message;

  @override
  List<Object?> get props => [message, lastSyncedAt, pendingConflicts];
}
