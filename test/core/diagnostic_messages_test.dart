import 'package:challenger/core/utils/diagnostic_messages.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maps known diagnostic code to Arabic message', () {
    final message = diagnosticMessageAr('[DB_OFFLINE] some detail');

    expect(message, 'فشل التحقق: لا يوجد اتصال بقاعدة البيانات.');
  });

  test('falls back to generic message for unknown code', () {
    const raw = '[UNKNOWN_CODE] details';
    final message = diagnosticMessageAr(raw);

    expect(message, contains(raw));
  });
}
