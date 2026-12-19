import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:visit_logger/data/visit_database.dart';
import 'package:visit_logger/models/visit.dart';

void main() {
  late Directory tempDirectory;
  late String databasePath;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('visit_logger_test');
    databasePath = p.join(tempDirectory.path, 'visits.db');
  });

  tearDown(() async {
    await tempDirectory.delete(recursive: true);
  });

  test('persists visits and recovers unsynced visits across local days', () async {
    final firstDatabase = VisitDatabase(
      factory: databaseFactoryFfi,
      databasePath: databasePath,
    );
    final now = DateTime(2026, 12, 19, 12);
    final todayVisit = Visit(
      id: 'today',
      shopName: 'Corner Shop',
      outcome: VisitOutcome.sale,
      note: 'Restock requested',
      createdAt: now,
      syncStatus: VisitSyncStatus.syncing,
    );
    final earlierVisit = Visit(
      id: 'earlier',
      shopName: 'Market Shop',
      outcome: VisitOutcome.followUp,
      note: 'Call next week',
      createdAt: now.subtract(const Duration(days: 1)),
    );

    await firstDatabase.insert(todayVisit);
    await firstDatabase.insert(earlierVisit);
    await firstDatabase.close();

    final reopenedDatabase = VisitDatabase(
      factory: databaseFactoryFfi,
      databasePath: databasePath,
    );
    expect(
      (await reopenedDatabase.getTodayVisits(now: now)).map((visit) => visit.id),
      ['today'],
    );
    expect(
      (await reopenedDatabase.getUnsyncedVisits()).map((visit) => visit.id),
      ['earlier', 'today'],
    );

    await reopenedDatabase.resetInterruptedSyncs();
    final recovered = await reopenedDatabase.getUnsyncedVisits();
    expect(
      recovered.firstWhere((visit) => visit.id == 'today').syncStatus,
      VisitSyncStatus.pending,
    );

    await reopenedDatabase.close();
  });
}
