import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static String formatDate(DateTime date) {
    return DateFormat.yMMMd().format(date);
  }

  static String formatTime(DateTime date) {
    return DateFormat.jm().format(date);
  }

  static String formatMonthYear(DateTime date) {
    return DateFormat.yMMMM().format(date);
  }

  static String formatRelativeDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final aDate = DateTime(date.year, date.month, date.day);

    if (aDate == today) {
      return 'Today';
    } else if (aDate == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    } else {
      final difference = today.difference(aDate).inDays;
      if (difference < 7) {
        return '$difference days ago';
      }
      return formatDate(date);
    }
  }
}
