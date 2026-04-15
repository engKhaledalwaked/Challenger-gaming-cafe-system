import 'package:challenger/core/models/app_models.dart';
import 'package:challenger/state/app_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppStore _createStore() {
  final store = AppStore();
  addTearDown(store.dispose);
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(const <String, Object>{});

  test('estimateTimedBookingTotal applies extra controller rate rule', () {
    final store = _createStore();

    final total = store.estimateTimedBookingTotal(
      type: ConsoleType.ps5,
      controllers: 4,
      hours: 1,
      minutes: 0,
    );

    expect(total, 3.0);
  });

  test('estimateTimedBookingTotal rounds to quarter', () {
    final store = _createStore();

    final total = store.estimateTimedBookingTotal(
      type: ConsoleType.ps4,
      controllers: 3,
      hours: 0,
      minutes: 20,
    );

    expect(total, 0.75);
  });

  test('addWithdrawal enforces max two withdrawals', () {
    final store = _createStore();

    expect(store.addWithdrawal('w1', 1), isTrue);
    expect(store.addWithdrawal('w2', 2), isTrue);
    expect(store.addWithdrawal('w3', 3), isFalse);
  });
}
