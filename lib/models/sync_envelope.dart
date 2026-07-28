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

/// Outbox row: local write waiting to reach the LAN/server DB.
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

  bool get isPending =>
      status == SyncStatus.pending ||
      status == SyncStatus.pushFailed ||
      status == SyncStatus.syncFailed;

  SyncEnvelope copyWith({
    SyncStatus? status,
    String? error,
    int? attempts,
  }) {
    return SyncEnvelope(
      id: id,
      entityType: entityType,
      entityId: entityId,
      payload: payload,
      createdAt: createdAt,
      status: status ?? this.status,
      error: error,
      attempts: attempts ?? this.attempts,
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
    };
  }
}
