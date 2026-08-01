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
