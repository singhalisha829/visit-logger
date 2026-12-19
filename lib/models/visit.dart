enum VisitSyncStatus { pending, syncing, synced, failed }

enum VisitOutcome { sale, followUp, noSale }

class Visit {
  const Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    required this.note,
    required this.createdAt,
    this.syncStatus = VisitSyncStatus.pending,
  });

  final String id;
  final String shopName;
  final VisitOutcome outcome;
  final String note;
  final DateTime createdAt;
  final VisitSyncStatus syncStatus;

  Visit copyWith({VisitSyncStatus? syncStatus}) => Visit(
    id: id,
    shopName: shopName,
    outcome: outcome,
    note: note,
    createdAt: createdAt,
    syncStatus: syncStatus ?? this.syncStatus,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'shop_name': shopName,
    'outcome': outcome.name,
    'note': note,
    'created_at': createdAt.millisecondsSinceEpoch,
    'sync_status': syncStatus.name,
  };

  factory Visit.fromMap(Map<String, Object?> map) => Visit(
    id: map['id']! as String,
    shopName: map['shop_name']! as String,
    outcome: VisitOutcome.values.byName(map['outcome']! as String),
    note: map['note']! as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      map['created_at']! as int,
    ),
    syncStatus: VisitSyncStatus.values.byName(map['sync_status']! as String),
  );
}
