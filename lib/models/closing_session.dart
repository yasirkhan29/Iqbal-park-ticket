import 'denomination.dart';

/// A cash closing session captured when the operator checks out.
///
/// Deliberately does NOT include the system's expected total — the operator
/// only enters counted cash. The variance can be computed later in reports.
class ClosingSession {
  const ClosingSession({
    required this.id,
    required this.userId,
    required this.userName,
    required this.branchId,
    required this.openedAt,
    required this.closedAt,
    required this.counts,
    required this.notes,
    this.otherAmounts = const <OtherAmount>[],
    this.saleAmount = 0.0,
  });

  final String id;
  final String userId;
  final String userName;
  final String branchId;
  final DateTime openedAt;
  final DateTime closedAt;
  final List<DenominationCount> counts;

  /// Free-form "Other" cash amounts entered at closing (coins, vouchers, etc.).
  final List<OtherAmount> otherAmounts;
  final String notes;
  final double saleAmount;

  double get otherTotal => otherAmounts.fold<double>(
        0,
        (double sum, OtherAmount a) => sum + a.amount,
      );

  double get countedTotal =>
      counts.fold<double>(0, (double sum, DenominationCount c) => sum + c.total) +
      otherTotal;

  int get totalNoteCount =>
      counts.fold<int>(0, (int sum, DenominationCount c) => sum + c.count);
}
