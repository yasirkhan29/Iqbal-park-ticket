class ReportEntry {
  const ReportEntry({
    required this.id,
    required this.title,
    required this.type,
    required this.periodLabel,
    required this.totalAmount,
    required this.totalTickets,
    required this.createdAt,
    required this.notes,
  });

  final String id;
  final String title;
  final String type;
  final String periodLabel;
  final double totalAmount;
  final int totalTickets;
  final DateTime createdAt;
  final String notes;
}
