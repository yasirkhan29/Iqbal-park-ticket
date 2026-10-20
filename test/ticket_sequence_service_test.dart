import 'package:flutter_test/flutter_test.dart';
import 'package:parkpass/core/services/ticket_sequence_service.dart';

class _MemorySeeds implements TicketSeedStore {
  final Map<String, int> values = <String, int>{};

  @override
  int readSeed(String key, int fallback) => values[key] ?? fallback;

  @override
  Future<void> writeSeed(String key, int value) async {
    values[key] = value;
  }
}

void main() {
  const String branch = 'br-1';

  test('first ticket is 1, next sale is 2, then 3', () async {
    final TicketSequenceService seq = TicketSequenceService(_MemorySeeds());

    final List<AllocatedTicketNumber> first =
        await seq.allocate(branchId: branch, count: 1);
    final List<AllocatedTicketNumber> second =
        await seq.allocate(branchId: branch, count: 1);
    final List<AllocatedTicketNumber> third =
        await seq.allocate(branchId: branch, count: 1);

    expect(first.single.sequenceNo, 1);
    expect(second.single.sequenceNo, 2);
    expect(third.single.sequenceNo, 3);
    expect(seq.peek(branch), 4);
  });

  test('qty 3 on one sale issues 1, 2, 3 then next sale is 4', () async {
    final TicketSequenceService seq = TicketSequenceService(_MemorySeeds());

    final List<AllocatedTicketNumber> batch =
        await seq.allocate(branchId: branch, count: 3);
    final List<AllocatedTicketNumber> next =
        await seq.allocate(branchId: branch, count: 1);

    expect(batch.map((AllocatedTicketNumber t) => t.sequenceNo).toList(),
        <int>[1, 2, 3]);
    expect(next.single.sequenceNo, 4);
  });

  test('restart keeps counting from last persisted seed', () async {
    final _MemorySeeds store = _MemorySeeds();
    final TicketSequenceService firstRun = TicketSequenceService(store);
    await firstRun.allocate(branchId: branch, count: 1);

    final TicketSequenceService afterRestart = TicketSequenceService(store);
    final List<AllocatedTicketNumber> next =
        await afterRestart.allocate(branchId: branch, count: 1);

    expect(next.single.sequenceNo, 2);
  });

  test('ensureAtLeast skips already issued numbers', () async {
    final TicketSequenceService seq = TicketSequenceService(_MemorySeeds());
    await seq.ensureAtLeast(branchId: branch, nextSequence: 6);
    final List<AllocatedTicketNumber> next =
        await seq.allocate(branchId: branch, count: 1);
    expect(next.single.sequenceNo, 6);
  });
}
