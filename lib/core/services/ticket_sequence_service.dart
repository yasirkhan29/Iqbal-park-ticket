import 'dart:async';

import '../utils/pakistan_time.dart';

/// Persisted integer seeds used by [TicketSequenceService].
abstract class TicketSeedStore {
  int readSeed(String key, int fallback);
  Future<void> writeSeed(String key, int value);
}

/// One issued ticket number from [TicketSequenceService.allocate].
class AllocatedTicketNumber {
  const AllocatedTicketNumber({
    required this.sequenceNo,
    required this.ticketId,
  });

  factory AllocatedTicketNumber.fromJson(Map<String, dynamic> json) {
    return AllocatedTicketNumber(
      sequenceNo: int.tryParse((json['sequenceNo'] ?? '0').toString()) ?? 0,
      ticketId: (json['ticketId'] ?? '').toString(),
    );
  }

  final int sequenceNo;
  final String ticketId;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'sequenceNo': sequenceNo,
        'ticketId': ticketId,
      };
}

/// Daily token numbers (1, 2, 3…) in Pakistan time, per branch.
///
/// Shared by the LAN server HTTP handler and the local till so every client
/// PC draws from the same counter. A mutex prevents two requests from getting
/// the same number.
class TicketSequenceService {
  TicketSequenceService(this._store);

  final TicketSeedStore _store;

  Future<void> _tail = Future<void>.value();
  final Map<String, int> _nextByBranch = <String, int>{};
  final Map<String, int> _dateByBranch = <String, int>{};

  static String seedKey(String branchId) => 'ticket_seed_$branchId';
  static String dateKey(String branchId) => 'ticket_seed_date_$branchId';

  /// Short printable prefix for a branch (stable across display-name renames).
  static String branchTicketPrefix(String branchId) {
    final String raw = branchId.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (raw.isEmpty) return 'B';
    return raw.length <= 6
        ? raw.toUpperCase()
        : raw.substring(0, 6).toUpperCase();
  }

  /// Next sequence that would be issued for [branchId] today (Pakistan).
  int peek(String branchId) {
    final int today = PakistanTime.dateKey();
    final int storedDate = _dateByBranch[branchId] ??
        _store.readSeed(dateKey(branchId), 0);
    if (storedDate != today) return 1;
    final int next = _nextByBranch[branchId] ??
        _store.readSeed(seedKey(branchId), 1);
    return next < 1 ? 1 : next;
  }

  Future<List<AllocatedTicketNumber>> allocate({
    required String branchId,
    required int count,
    int minNext = 1,
  }) {
    final Completer<List<AllocatedTicketNumber>> done =
        Completer<List<AllocatedTicketNumber>>();
    _tail = _tail.then((_) async {
      try {
        done.complete(
          await _allocateUnlocked(
            branchId: branchId,
            count: count,
            minNext: minNext,
          ),
        );
      } catch (error, stackTrace) {
        done.completeError(error, stackTrace);
      }
    });
    return done.future;
  }

  /// Raises the next token so we never re-issue a number already printed today.
  Future<void> ensureAtLeast({
    required String branchId,
    required int nextSequence,
  }) {
    if (nextSequence <= 1) return Future<void>.value();
    return allocate(branchId: branchId, count: 0, minNext: nextSequence);
  }

  Future<List<AllocatedTicketNumber>> _allocateUnlocked({
    required String branchId,
    required int count,
    int minNext = 1,
  }) async {
    final int today = PakistanTime.dateKey();
    final String nextMeta = seedKey(branchId);
    final String dateMeta = dateKey(branchId);

    int storedDate =
        _dateByBranch[branchId] ?? _store.readSeed(dateMeta, 0);
    int next = _nextByBranch[branchId] ?? _store.readSeed(nextMeta, 1);

    if (storedDate != today) {
      next = 1;
      storedDate = today;
    }
    if (next < 1) next = 1;
    if (minNext > next) next = minNext;

    if (count <= 0) {
      _nextByBranch[branchId] = next;
      _dateByBranch[branchId] = storedDate;
      await _store.writeSeed(nextMeta, next);
      await _store.writeSeed(dateMeta, storedDate);
      return const <AllocatedTicketNumber>[];
    }

    final String prefix = branchTicketPrefix(branchId);
    final List<AllocatedTicketNumber> allocated =
        List<AllocatedTicketNumber>.generate(count, (int i) {
      final int seq = next + i;
      return AllocatedTicketNumber(
        sequenceNo: seq,
        ticketId: '$prefix-$today-${seq.toString().padLeft(5, '0')}',
      );
    });

    next += count;
    _nextByBranch[branchId] = next;
    _dateByBranch[branchId] = storedDate;
    // Persist before returning so a crash mid-print does not reuse numbers.
    await _store.writeSeed(nextMeta, next);
    await _store.writeSeed(dateMeta, storedDate);
    return allocated;
  }
}
