String formatShortDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
}

String formatDateTime(DateTime date) {
  final String hour =
      (date.hour % 12 == 0 ? 12 : date.hour % 12).toString().padLeft(2, '0');
  final String minute = date.minute.toString().padLeft(2, '0');
  final String suffix = date.hour >= 12 ? 'PM' : 'AM';
  return '${formatShortDate(date)} $hour:$minute $suffix';
}

/// Single-line table/PDF timestamp, e.g. `03-08-26 07:24PM`.
String formatDateTimeCompact(DateTime date) {
  final String day = date.day.toString().padLeft(2, '0');
  final String month = date.month.toString().padLeft(2, '0');
  final String year = (date.year % 100).toString().padLeft(2, '0');
  final String hour =
      (date.hour % 12 == 0 ? 12 : date.hour % 12).toString().padLeft(2, '0');
  final String minute = date.minute.toString().padLeft(2, '0');
  final String suffix = date.hour >= 12 ? 'PM' : 'AM';
  return '$day-$month-$year $hour:$minute$suffix';
}

/// Compact receipt timestamp, e.g. `Aug 01, 2026 08:37 AM`.
String formatReceiptDateTime(DateTime date) {
  const List<String> months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final String hour =
      (date.hour % 12 == 0 ? 12 : date.hour % 12).toString().padLeft(2, '0');
  final String minute = date.minute.toString().padLeft(2, '0');
  final String suffix = date.hour >= 12 ? 'PM' : 'AM';
  final String day = date.day.toString().padLeft(2, '0');
  return '${months[date.month - 1]} $day, ${date.year} $hour:$minute $suffix';
}

/// Thermal / PDF money — omit `.00` so amounts fit 58 mm paper, e.g. `Rs 1,000`.
String formatReceiptMoney(double value) {
  final bool whole = (value - value.roundToDouble()).abs() < 0.005;
  final String fixed =
      whole ? value.round().toString() : value.toStringAsFixed(2);
  final List<String> parts = fixed.split('.');
  final String withCommas = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (Match m) => '${m[1]},',
  );
  if (parts.length > 1) return 'Rs $withCommas.${parts[1]}';
  return 'Rs $withCommas';
}

/// Drop a duplicated variant suffix so `Swinger (Swinger)` prints as `Swinger`.
String compactSlipTitle(String title) {
  final String t = title.trim();
  final int open = t.lastIndexOf(' (');
  if (open <= 0 || !t.endsWith(')')) return t;
  final String main = t.substring(0, open).trim();
  final String inner = t.substring(open + 2, t.length - 1).trim();
  if (main.toLowerCase() == inner.toLowerCase()) return main;
  return t;
}

/// Compact qty line for 58 mm paper, e.g. `150 x 1`.
String compactSlipQtyPrice(double unitPrice, int quantity) {
  final bool whole = (unitPrice - unitPrice.roundToDouble()).abs() < 0.005;
  final String price =
      whole ? unitPrice.round().toString() : unitPrice.toStringAsFixed(2);
  return '$price x $quantity';
}
