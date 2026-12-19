import '../models/visit.dart';

abstract interface class SyncService {
  Future<void> syncVisit(Visit visit);
}

class FakeSyncService implements SyncService {
  final Set<String> _receivedIds = {};

  bool simulateOffline = false;

  int get acceptedVisitCount => _receivedIds.length;

  @override
  Future<void> syncVisit(Visit visit) async {
    if (simulateOffline) {
      throw const SyncException('Simulated offline');
    }

    // Repeated requests with the same visit ID are accepted only once.
    _receivedIds.add(visit.id);
  }
}

class SyncException implements Exception {
  const SyncException(this.message);

  final String message;

  @override
  String toString() => message;
}
