import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:visit_logger/data/visit_database.dart';
import 'package:visit_logger/models/visit.dart';
import 'package:visit_logger/sync/sync_manager.dart';
import 'package:visit_logger/sync/sync_service.dart';

class ControlledSyncService implements SyncService {
  final firstStarted = Completer<void>();
  final secondStarted = Completer<void>();
  final releaseFirst = Completer<void>();
  int activeCalls = 0;
  int maxActiveCalls = 0;

  @override
  Future<void> syncVisit(Visit visit) async {
    activeCalls++;
    if (activeCalls > maxActiveCalls) maxActiveCalls = activeCalls;
    try {
      if (visit.id == 'first') {
        firstStarted.complete();
        await releaseFirst.future;
      } else if (visit.id == 'second') {
        secondStarted.complete();
      }
    } finally {
      activeCalls--;
    }
  }
}

void main() {
  late Directory tempDirectory;
  late VisitDatabase database;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('visit_sync_test');
    database = VisitDatabase(
      factory: databaseFactoryFfi,
      databasePath: p.join(tempDirectory.path, 'visits.db'),
    );
  });

  tearDown(() async {
    await database.close();
    await tempDirectory.delete(recursive: true);
  });

  Visit visit(String id) => Visit(
    id: id,
    shopName: 'Shop $id',
    outcome: VisitOutcome.sale,
    note: '',
    createdAt: DateTime(2026, 12, 19),
  );

  test('syncs each unsynced visit and marks it synced', () async {
    final item = visit('one');
    await database.insert(item);
    final service = FakeSyncService();
    final manager = SyncManager(database: database, service: service);
    addTearDown(manager.dispose);

    await manager.syncNow();

    expect((await database.getUnsyncedVisits()), isEmpty);
    expect(service.acceptedVisitCount, 1);
  });

  test('retries a failed visit automatically with the same ID', () async {
    final item = visit('retry');
    await database.insert(item);
    final service = FakeSyncService()..simulateOffline = true;
    final manager = SyncManager(
      database: database,
      service: service,
      retryIntervals: const [Duration(milliseconds: 20)],
    );
    addTearDown(manager.dispose);

    await manager.syncNow();
    expect(
      (await database.getUnsyncedVisits()).single.syncStatus,
      VisitSyncStatus.failed,
    );

    service.simulateOffline = false;
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(await database.getUnsyncedVisits(), isEmpty);
    expect(service.acceptedVisitCount, 1);
  });

  test('queues a visit saved during sync and runs only one sync at a time', () async {
    await database.insert(visit('first'));
    final service = ControlledSyncService();
    final manager = SyncManager(database: database, service: service);
    addTearDown(manager.dispose);

    manager.syncNow();
    await service.firstStarted.future;
    await database.insert(visit('second'));
    manager.syncNow();
    service.releaseFirst.complete();
    await service.secondStarted.future;
    await Future<void>.delayed(Duration.zero);

    expect(service.maxActiveCalls, 1);
    expect(await database.getUnsyncedVisits(), isEmpty);
  });
}
