import 'dart:async';

import 'package:flutter/material.dart';

import 'data/visit_database.dart';
import 'screens/today_visits_screen.dart';
import 'sync/sync_manager.dart';
import 'sync/sync_service.dart';

void main() {
  runApp(const VisitLoggerApp());
}

class VisitLoggerApp extends StatefulWidget {
  const VisitLoggerApp({super.key, this.database, this.syncService});

  final VisitDatabase? database;
  final SyncService? syncService;

  @override
  State<VisitLoggerApp> createState() => _VisitLoggerAppState();
}

class _VisitLoggerAppState extends State<VisitLoggerApp>
    with WidgetsBindingObserver {
  late final VisitDatabase _database;
  late final SyncService _syncService;
  late final SyncManager _syncManager;
  late final Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _database = widget.database ?? VisitDatabase();
    _syncService = widget.syncService ?? FakeSyncService();
    _syncManager = SyncManager(database: _database, service: _syncService);
    _initialization = _initialize();
  }

  Future<void> _initialize() async {
    await _syncManager.recoverInterruptedSyncs();
    unawaited(_syncManager.syncNow());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncManager.syncNow());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _syncManager.dispose();
    unawaited(_database.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Visit Logger',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF155E5A),
          surface: const Color(0xFFF7F8F5),
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F8F5),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: FutureBuilder<void>(
        future: _initialization,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Text('Could not open visit storage: ${snapshot.error}'),
              ),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return TodayVisitsScreen(
            database: _database,
            syncManager: _syncManager,
            syncService: _syncService,
          );
        },
      ),
    );
  }
}
