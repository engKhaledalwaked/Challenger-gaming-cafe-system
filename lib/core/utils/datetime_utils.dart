import 'package:intl/intl.dart';

class DateTimeUtils {
  static final DateFormat _time12 = DateFormat('hh:mm a', 'en_US');
  static final DateFormat _dateTime12 = DateFormat(
    'yyyy-MM-dd hh:mm a',
    'en_US',
  );

  // Keep AM/PM chunks stable when rendered inside RTL Arabic text.
  static const String _ltrStart = '\u2066';
  static const String _ltrEnd = '\u2069';

  static String formatTime12(DateTime value) =>
      '$_ltrStart${_time12.format(value)}$_ltrEnd';

  static String formatDateTime12(DateTime value) =>
      '$_ltrStart${_dateTime12.format(value)}$_ltrEnd';
}
