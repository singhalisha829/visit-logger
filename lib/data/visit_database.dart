import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/visit.dart';

class VisitDatabase {
  VisitDatabase({DatabaseFactory? factory, String? databasePath})
    : _factory = factory ?? databaseFactory,
      _databasePath = databasePath;

  static const _databaseName = 'visit_logger.db';
  static const _table = 'visits';

  final DatabaseFactory _factory;
  final String? _databasePath;
  Database? _database;

  Future<Database> get database async {
    if (_database case final database?) return database;

    final path = _databasePath ?? p.join(await getDatabasesPath(), _databaseName);
    final database = await _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE $_table (
              id TEXT PRIMARY KEY,
              shop_name TEXT NOT NULL,
              outcome TEXT NOT NULL,
              note TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              sync_status TEXT NOT NULL
            )
          ''');
          await db.execute(
            'CREATE INDEX visits_created_at ON $_table(created_at)',
          );
          await db.execute(
            'CREATE INDEX visits_sync_status ON $_table(sync_status)',
          );
        },
      ),
    );
    _database = database;
    return database;
  }

  Future<void> insert(Visit visit) async {
    await (await database).insert(
      _table,
      visit.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<List<Visit>> getTodayVisits({required DateTime now}) async {
    final startOfDay = DateTime(now.year, now.month, now.day);
    final startOfTomorrow = DateTime(now.year, now.month, now.day + 1);
    final rows = await (await database).query(
      _table,
      where: 'created_at >= ? AND created_at < ?',
      whereArgs: [
        startOfDay.millisecondsSinceEpoch,
        startOfTomorrow.millisecondsSinceEpoch,
      ],
      orderBy: 'created_at DESC',
    );
    return rows.map(Visit.fromMap).toList();
  }

  Future<List<Visit>> getUnsyncedVisits() async {
    final rows = await (await database).query(
      _table,
      where: 'sync_status != ?',
      whereArgs: [VisitSyncStatus.synced.name],
      orderBy: 'created_at ASC',
    );
    return rows.map(Visit.fromMap).toList();
  }

  Future<void> updateSyncStatus(String id, VisitSyncStatus status) async {
    await (await database).update(
      _table,
      {'sync_status': status.name},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> resetInterruptedSyncs() async {
    await (await database).update(
      _table,
      {'sync_status': VisitSyncStatus.pending.name},
      where: 'sync_status = ?',
      whereArgs: [VisitSyncStatus.syncing.name],
    );
  }

  Future<void> close() async {
    final database = _database;
    _database = null;
    await database?.close();
  }
}
