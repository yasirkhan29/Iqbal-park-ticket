enum SyncStatus {
  pending,
  synchronized,
  syncFailed,
  pushFailed,
  conflictPending,
}

enum SyncEntityType {
  foodOrder,
  order,
  booking,
  ride,
  closing,
  report,
  ticketVerify,
}

extension SyncEntityTypeX on SyncEntityType {
  /// Rows that must reach the online POS database (`save_order` / cash close).
  bool get needsCloud =>
      this == SyncEntityType.foodOrder || this == SyncEntityType.closing;
}

/// Outbox row: local write waiting for LAN server PC and/or online POS.
class SyncEnvelope {
  const SyncEnvelope({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.payload,
    required this.createdAt,
    required this.status,
    this.error,
    this.attempts = 0,
    this.syncedLan = false,
    this.syncedCloud = false,
  });

  factory SyncEnvelope.fromJson(Map<String, dynamic> json) {
    return SyncEnvelope(
      id: (json['id'] ?? '').toString(),
      entityType: SyncEntityType.values.firstWhere(
        (SyncEntityType type) =>
            type.name == (json['entityType'] ?? '').toString(),
        orElse: () => SyncEntityType.order,
      ),
      entityId: (json['entityId'] ?? '').toString(),
      payload: Map<String, dynamic>.from(
        (json['payload'] as Map?) ?? const <String, dynamic>{},
      ),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      status: SyncStatus.values.firstWhere(
        (SyncStatus status) =>
            status.name == (json['status'] ?? '').toString(),
        orElse: () => SyncStatus.pending,
      ),
      error: json['error']?.toString(),
      attempts: int.tryParse((json['attempts'] ?? '0').toString()) ?? 0,
      syncedLan: json['syncedLan'] == true,
      syncedCloud: json['syncedCloud'] == true,
    );
  }

  final String id;
  final SyncEntityType entityType;
  final String entityId;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final SyncStatus status;
  final String? error;
  final int attempts;
  final bool syncedLan;
  final bool syncedCloud;

  bool get isFullySynced => syncedLan && syncedCloud;

  bool get isPending => !isFullySynced;

  SyncEnvelope copyWith({
    SyncStatus? status,
    String? error,
    int? attempts,
    bool? syncedLan,
    bool? syncedCloud,
    Map<String, dynamic>? payload,
  }) {
    return SyncEnvelope(
      id: id,
      entityType: entityType,
      entityId: entityId,
      payload: payload ?? this.payload,
      createdAt: createdAt,
      status: status ?? this.status,
      error: error,
      attempts: attempts ?? this.attempts,
      syncedLan: syncedLan ?? this.syncedLan,
      syncedCloud: syncedCloud ?? this.syncedCloud,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'entityType': entityType.name,
      'entityId': entityId,
      'payload': payload,
      'createdAt': createdAt.toIso8601String(),
      'status': status.name,
      'error': error,
      'attempts': attempts,
      'syncedLan': syncedLan,
      'syncedCloud': syncedCloud,
    };
  }
}
