import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/visit_database.dart';
import '../models/visit.dart';
import 'sync_service.dart';

class SyncManager extends ChangeNotifier {
  SyncManager({
    required VisitDatabase database,
    required SyncService service,
    this.retryIntervals = const [
      Duration(seconds: 3),
      Duration(seconds: 6),
      Duration(seconds: 12),
      Duration(seconds: 24),
      Duration(seconds: 30),
    ],
  }) : _database = database,
       _service = service;

  final VisitDatabase _database;
  final SyncService _service;
  final List<Duration> retryIntervals;

  Future<void>? _activeRun;
  Timer? _retryTimer;
  bool _runRequested = false;
  bool _disposed = false;
  int _retryIndex = 0;

  bool get isSyncing => _activeRun != null;

  Future<void> recoverInterruptedSyncs() async {
    await _database.resetInterruptedSyncs();
    notifyListeners();
  }

  Future<void> syncNow() {
    if (_disposed) return Future<void>.value();

    final activeRun = _activeRun;
    if (activeRun != null) {
      // A save or resume event during a run requests another queue scan.
      _runRequested = true;
      return activeRun;
    }

    _retryTimer?.cancel();
    final run = _runOnce();
    _activeRun = run;
    return run.whenComplete(() {
      _activeRun = null;
      notifyListeners();
      if (_runRequested && !_disposed) {
        _runRequested = false;
        unawaited(syncNow());
      }
    });
  }

  Future<void> _runOnce() async {
    notifyListeners();
    final visits = await _database.getUnsyncedVisits();
    var hadFailure = false;

    for (final visit in visits) {
      if (_disposed) return;
      await _database.updateSyncStatus(visit.id, VisitSyncStatus.syncing);
      notifyListeners();

      try {
        await _service.syncVisit(visit);
        await _database.updateSyncStatus(visit.id, VisitSyncStatus.synced);
        _retryIndex = 0;
      } catch (_) {
        hadFailure = true;
        await _database.updateSyncStatus(visit.id, VisitSyncStatus.failed);
      }
      notifyListeners();
    }

    if (hadFailure) {
      _scheduleRetry();
    } else {
      _retryIndex = 0;
      _retryTimer?.cancel();
    }
  }

  void _scheduleRetry() {
    if (_disposed || retryIntervals.isEmpty) return;
    _retryTimer?.cancel();
    final index = _retryIndex.clamp(0, retryIntervals.length - 1).toInt();
    _retryTimer = Timer(retryIntervals[index], () {
      _retryIndex = (_retryIndex + 1)
          .clamp(0, retryIntervals.length - 1)
          .toInt();
      unawaited(syncNow());
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    super.dispose();
  }
}
