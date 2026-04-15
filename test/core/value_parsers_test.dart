import 'package:challenger/core/utils/value_parsers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseDouble handles numeric and fallback values', () {
    expect(parseDouble(1), 1.0);
    expect(parseDouble('2.5'), 2.5);
    expect(parseDouble('bad', fallback: 3.0), 3.0);
  });

  test('parseInt handles numeric and fallback values', () {
    expect(parseInt(2.9), 2);
    expect(parseInt('7'), 7);
    expect(parseInt('bad', fallback: 4), 4);
  });

  test('parseDateTimeLocal falls back when invalid', () {
    final fallback = DateTime(2026, 1, 1);
    expect(parseDateTimeLocal('bad', fallback: fallback), fallback);
  });
}
