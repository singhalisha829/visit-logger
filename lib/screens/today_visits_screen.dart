import 'dart:async';

import 'package:flutter/material.dart';

import '../data/visit_database.dart';
import '../models/visit.dart';
import '../sync/sync_manager.dart';
import '../sync/sync_service.dart';
import 'log_visit_screen.dart';

class TodayVisitsScreen extends StatefulWidget {
  const TodayVisitsScreen({
    super.key,
    required this.database,
    required this.syncManager,
    required this.syncService,
  });

  final VisitDatabase database;
  final SyncManager syncManager;
  final SyncService syncService;

  @override
  State<TodayVisitsScreen> createState() => _TodayVisitsScreenState();
}

class _TodayVisitsScreenState extends State<TodayVisitsScreen> {
  List<Visit> _todayVisits = [];
  int _unsyncedCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    widget.syncManager.addListener(_refresh);
    _loadVisits();
  }

  @override
  void dispose() {
    widget.syncManager.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => _loadVisits();

  Future<void> _loadVisits() async {
    final now = DateTime.now();
    final visits = await widget.database.getTodayVisits(now: now);
    final unsynced = await widget.database.getUnsyncedVisits();
    if (!mounted) return;
    setState(() {
      _todayVisits = visits;
      _unsyncedCount = unsynced.length;
      _loading = false;
    });
  }

  Future<void> _openLogForm() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => LogVisitScreen(database: widget.database),
      ),
    );
    await _loadVisits();
    unawaited(widget.syncManager.syncNow());
  }

  void _setOffline(bool offline) {
    if (widget.syncService is! FakeSyncService) return;
    (widget.syncService as FakeSyncService).simulateOffline = offline;
    setState(() {});
    // Turning offline on demonstrates failure; turning it off retries at once.
    unawaited(widget.syncManager.syncNow());
  }

  bool get _isOffline =>
      widget.syncService is FakeSyncService &&
      (widget.syncService as FakeSyncService).simulateOffline;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Field visits'),
        actions: [
          IconButton(
            tooltip: 'Retry sync now',
            onPressed: widget.syncManager.isSyncing
                ? null
                : () => unawaited(widget.syncManager.syncNow()),
            icon: const Icon(Icons.sync),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openLogForm,
        icon: const Icon(Icons.add),
        label: const Text('Log visit'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: widget.syncManager.syncNow,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              Text(
                'Today',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _formattedToday(DateTime.now()),
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                child: SwitchListTile.adaptive(
                  value: _isOffline,
                  onChanged: _setOffline,
                  secondary: Icon(
                    _isOffline ? Icons.cloud_off_outlined : Icons.cloud_queue,
                    color: _isOffline ? colors.error : colors.primary,
                  ),
                  title: const Text('Simulate offline'),
                  subtitle: Text(
                    _isOffline
                        ? 'Sync attempts will fail until switched off.'
                        : 'Turn on to demonstrate saved visits and retries.',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _SyncSummary(
                count: _unsyncedCount,
                isSyncing: widget.syncManager.isSyncing,
                offline: _isOffline,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Visits',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${_todayVisits.length}',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(36),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_todayVisits.isEmpty)
                _EmptyVisits(onLogVisit: _openLogForm)
              else
                ..._todayVisits.map(
                  (visit) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _VisitCard(
                      visit: visit,
                      onRetry: () => unawaited(widget.syncManager.syncNow()),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SyncSummary extends StatelessWidget {
  const _SyncSummary({
    required this.count,
    required this.isSyncing,
    required this.offline,
  });

  final int count;
  final bool isSyncing;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = offline
        ? colors.error
        : count > 0
        ? colors.tertiary
        : colors.primary;
    final text = offline
        ? 'Offline simulation is on'
        : isSyncing
        ? 'Syncing visits…'
        : count > 0
        ? '$count visit${count == 1 ? '' : 's'} waiting to sync'
        : 'All visits are synced';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          if (isSyncing && !offline)
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else
            Icon(
              offline
                  ? Icons.cloud_off_outlined
                  : count > 0
                  ? Icons.cloud_queue
                  : Icons.cloud_done_outlined,
              color: color,
              size: 20,
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}

class _EmptyVisits extends StatelessWidget {
  const _EmptyVisits({required this.onLogVisit});

  final VoidCallback onLogVisit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.storefront_outlined, size: 44, color: colors.primary),
            const SizedBox(height: 10),
            Text(
              'No visits yet today',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 5),
            const Text('Log your first shop visit to get started.'),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onLogVisit,
              icon: const Icon(Icons.add),
              label: const Text('Log a visit'),
            ),
          ],
        ),
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.visit, required this.onRetry});

  final Visit visit;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = _statusInfo(visit.syncStatus);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    visit.shopName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _formattedTime(visit.createdAt),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(_outcomeLabel(visit.outcome)),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(status.icon, size: 16, color: status.color(colors)),
                    const SizedBox(width: 4),
                    Text(
                      status.label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: status.color(colors),
                      ),
                    ),
                  ],
                ),
                if (visit.syncStatus == VisitSyncStatus.failed)
                  TextButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
            if (visit.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(visit.note),
            ],
          ],
        ),
      ),
    );
  }
}

({String label, IconData icon, Color Function(ColorScheme) color}) _statusInfo(
  VisitSyncStatus status,
) => switch (status) {
  VisitSyncStatus.pending => (
    label: 'Waiting to sync',
    icon: Icons.schedule,
    color: (colors) => colors.tertiary,
  ),
  VisitSyncStatus.syncing => (
    label: 'Syncing',
    icon: Icons.sync,
    color: (colors) => colors.primary,
  ),
  VisitSyncStatus.synced => (
    label: 'Synced',
    icon: Icons.cloud_done_outlined,
    color: (colors) => colors.primary,
  ),
  VisitSyncStatus.failed => (
    label: 'Sync failed',
    icon: Icons.error_outline,
    color: (colors) => colors.error,
  ),
};

String _outcomeLabel(VisitOutcome outcome) => switch (outcome) {
  VisitOutcome.sale => 'Sale made',
  VisitOutcome.followUp => 'Follow-up needed',
  VisitOutcome.noSale => 'No sale',
};

String _formattedToday(DateTime date) =>
    '${_weekday(date.weekday)}, ${_month(date.month)} ${date.day}';

String _formattedTime(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
}

String _weekday(int day) => const [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
][day - 1];

String _month(int month) => const [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
][month - 1];
