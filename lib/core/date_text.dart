/// Turns a date into short text, e.g. "5 Jan 2026, 3:07 PM".
/// Gives "Just now" when the date is null (the server time is not back yet).
String dateText(DateTime? date) {
  if (date == null) return 'Just now';

  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  final d = date.toLocal();
  int hour = d.hour % 12;
  if (hour == 0) hour = 12;
  final String minute = d.minute.toString().padLeft(2, '0');
  final String amPm = d.hour < 12 ? 'AM' : 'PM';

  return '${d.day} ${months[d.month - 1]} ${d.year}, $hour:$minute $amPm';
}
