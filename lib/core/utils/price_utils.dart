import 'dart:math' as math;

class PriceUtils {
  static double roundMoney(double value) {
    return double.parse(value.toStringAsFixed(2));
  }

  static double roundToQuarter(double value) {
    // Keep quarter-midpoint values (ex: 0.125) stable before rounding.
    final normalized = double.parse(value.toStringAsFixed(3));
    final units = (normalized / 0.25).round();
    return double.parse((units * 0.25).toStringAsFixed(2));
  }

  static double floorToQuarter(double value) {
    final quarter = (value * 4).floor() / 4;
    return double.parse(quarter.toStringAsFixed(2));
  }

  static double ceilToQuarter(double value) {
    final quarter = (value * 4).ceil() / 4;
    return double.parse(quarter.toStringAsFixed(2));
  }

  static String formatJod(double value) {
    final sign = value < 0 ? '-' : '';
    final absValue = value.abs().toStringAsFixed(2);
    return '\u2066$sign$absValue JOD\u2069';
  }

  static double hoursBetween(DateTime start, DateTime end) {
    final secs = end.difference(start).inSeconds;
    return math.max(secs, 0) / 3600.0;
  }
}
