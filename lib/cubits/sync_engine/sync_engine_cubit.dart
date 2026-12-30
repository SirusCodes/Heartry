import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../database/database.dart';
import '../../init_get_it.dart';
import '../../services/sync_engine.dart';
import '../../utils/app_logger.dart';
import '../safe_emit_extension.dart';
import 'sync_engine_state.dart';

class SyncEngineCubit extends Cubit<SyncEngineState> {
  SyncEngineCubit({required SyncEngine syncEngine, this._debounceDuration = const Duration(seconds: 5)})
    : _engine = syncEngine,
      _db = locator<Database>(),
      super(const SyncEngineDisabled());

  final SyncEngine _engine;
  final Database _db;
  final Duration _debounceDuration;

  StreamSubscription<SyncStatusSnapshot>? _statusSub;
  StreamSubscription<List<SyncConflictModel>>? _conflictsSub;
  StreamSubscription<void>? _localChangesSub;
  Timer? _debounceTimer;

  void start() {
    if (isClosed) return;

    _statusSub ??= _engine.statusStream.listen((snapshot) {
      final lastSyncedAt = snapshot.lastSyncedAt ?? state.lastSyncedAt;
      final pendingConflicts = state.pendingConflicts;
      safeEmit(switch (snapshot.status) {
        SyncStatusKind.disabled => SyncEngineDisabled(lastSyncedAt: lastSyncedAt, pendingConflicts: pendingConflicts),
        SyncStatusKind.idle => SyncEngineIdle(lastSyncedAt: lastSyncedAt, pendingConflicts: pendingConflicts),
        SyncStatusKind.syncing => SyncEngineSyncing(lastSyncedAt: lastSyncedAt, pendingConflicts: pendingConflicts),
        // TODO: Notify users immediately if a sync conflict occurs while they are
        // actively editing (e.g. non-blocking banner/snackbar linking to conflict resolution).
        SyncStatusKind.hasConflicts => SyncEngineHasConflicts(
          lastSyncedAt: lastSyncedAt,
          pendingConflicts: pendingConflicts,
        ),
        // TODO: Surface actionable sync errors (e.g. >5 MiB template/avatar assets,
        // >1.5 MiB poem/template rows, or >4 KiB prefs) proactively via snackbar/banner
        // with structured error types and the offending item name, instead of exposing
        // raw `e.toString()` only when the user opens a sync screen.
        SyncStatusKind.error => SyncEngineError(
          message: snapshot.errorMessage ?? 'Sync error',
          lastSyncedAt: lastSyncedAt,
          pendingConflicts: pendingConflicts,
        ),
      });
    });

    _conflictsSub ??= _db.watchConflicts().listen((conflicts) {
      final lastSyncedAt = state.lastSyncedAt;
      safeEmit(switch (state) {
        SyncEngineSyncing() => SyncEngineSyncing(lastSyncedAt: lastSyncedAt, pendingConflicts: conflicts),
        SyncEngineDisabled() => SyncEngineDisabled(lastSyncedAt: lastSyncedAt, pendingConflicts: conflicts),
        SyncEngineError(:final message) => SyncEngineError(
          message: message,
          lastSyncedAt: lastSyncedAt,
          pendingConflicts: conflicts,
        ),
        SyncEngineIdle() || SyncEngineHasConflicts() =>
          conflicts.isNotEmpty
              ? SyncEngineHasConflicts(lastSyncedAt: lastSyncedAt, pendingConflicts: conflicts)
              : SyncEngineIdle(lastSyncedAt: lastSyncedAt, pendingConflicts: conflicts),
      });
    });

    _localChangesSub ??= _db.localChanges.listen((_) => onLocalDataChanged());
  }

  void onLocalDataChanged() {
    if (isClosed || state is SyncEngineDisabled) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, () {
      if (!isClosed && state is! SyncEngineDisabled) {
        unawaited(syncNow());
      }
    });
  }

  void resetForSignOut() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    safeEmit(SyncEngineDisabled(lastSyncedAt: state.lastSyncedAt, pendingConflicts: state.pendingConflicts));
  }

  Future<void> setSyncEnabled(bool enabled) async {
    final isCurrentlyDisabled = state is SyncEngineDisabled;
    if (isCurrentlyDisabled != enabled) return;
    await _engine.setSyncEnabled(enabled);
    if (enabled) {
      await syncNow();
    } else {
      _debounceTimer?.cancel();
    }
  }

  Future<void> syncNow() async {
    try {
      await _engine.syncNow();
    } catch (_) {
      // Error already emitted via statusStream
    }
  }

  Future<void> resolveConflict(int conflictId, ConflictResolution resolution) async {
    if (state is SyncEngineError) {
      final conflicts = state.pendingConflicts;
      final lastSyncedAt = state.lastSyncedAt;
      safeEmit(
        conflicts.isNotEmpty
            ? SyncEngineHasConflicts(lastSyncedAt: lastSyncedAt, pendingConflicts: conflicts)
            : SyncEngineIdle(lastSyncedAt: lastSyncedAt, pendingConflicts: conflicts),
      );
    }
    try {
      final conflict = await _db.getConflictById(conflictId);
      if (conflict == null) {
        safeEmit(
          SyncEngineError(
            message: 'Conflict not found',
            lastSyncedAt: state.lastSyncedAt,
            pendingConflicts: state.pendingConflicts,
          ),
        );
        return;
      }
      await _engine.resolveConflict(conflict, resolution);
    } catch (e, st) {
      AppLogger.instance.error('Failed to resolve sync conflict', error: e, stackTrace: st);
      safeEmit(
        SyncEngineError(
          message: e.toString(),
          lastSyncedAt: state.lastSyncedAt,
          pendingConflicts: state.pendingConflicts,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    _debounceTimer?.cancel();
    await _statusSub?.cancel();
    await _conflictsSub?.cancel();
    await _localChangesSub?.cancel();
    await super.close();
  }
}
