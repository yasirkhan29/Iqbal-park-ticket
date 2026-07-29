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
