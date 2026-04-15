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

  test('safe operations do not throw for missing ids', () {
    final store = _createStore();

    expect(() => store.toggleBookingPause('missing'), returnsNormally);
    expect(
      () =>
          store.editBooking(bookingId: 'missing', controllers: 2, addHours: 1),
      returnsNormally,
    );
    expect(
      () => store.updateProduct(
        productId: 'missing',
        name: 'x',
        price: 1,
        quantity: 1,
      ),
      returnsNormally,
    );
    expect(() => store.increaseCart('missing'), returnsNormally);
    expect(() => store.decreaseCart('missing'), returnsNormally);
  });

  test('deleteBooking returns null when booking is missing', () {
    final store = _createStore();

    expect(store.deleteBooking('missing'), isNull);
  });

  test('deleteBooking returns invoice for existing booking', () {
    final store = _createStore();
    final GamingDevice device = store.devices.first;

    store.createBooking(
      device: device,
      mode: BookingMode.open,
      controllers: 2,
      hours: 0,
      minutes: 0,
    );

    final booking = store.bookingForDevice(device.id);
    expect(booking, isNotNull);

    final invoice = store.deleteBooking(booking!.id);
    expect(invoice, isNotNull);
    expect(store.bookingForDevice(device.id), isNull);
  });
}
