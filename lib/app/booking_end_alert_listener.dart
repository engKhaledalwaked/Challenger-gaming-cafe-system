import 'package:challenger/core/utils/datetime_utils.dart';
import 'package:challenger/core/utils/price_utils.dart';
import 'package:challenger/routing/app_router.dart';
import 'package:challenger/state/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BookingEndAlertListener extends ConsumerStatefulWidget {
  const BookingEndAlertListener({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<BookingEndAlertListener> createState() =>
      _BookingEndAlertListenerState();
}

class _BookingEndAlertListenerState
    extends ConsumerState<BookingEndAlertListener> {
  bool _dialogOpen = false;
  ProviderSubscription<int>? _alertsSub;

  @override
  void initState() {
    super.initState();

    _alertsSub = ref.listenManual<int>(
      appStoreProvider.select((s) => s.bookingEndAlerts.length),
      (_, next) {
        if (next > 0) {
          Future(_showNextAlert);
        }
      },
      fireImmediately: true,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(appStoreProvider).bookingEndAlerts.isNotEmpty) {
        _showNextAlert();
      }
    });
  }

  void _showNextAlert() {
    if (!mounted || _dialogOpen) return;

    final alerts = ref.read(appStoreProvider).bookingEndAlerts;
    if (alerts.isEmpty) return;

    final navContext = rootNavigatorKey.currentContext;
    if (navContext == null) return;

    final alert = alerts.first;
    _dialogOpen = true;

    showDialog<void>(
      context: navContext,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('انتهى وقت الحجز'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('الجهاز: ${alert.deviceName}'),
              Text('النوع: ${alert.consoleType.name.toUpperCase()}'),
              Text('عدد الايادي: ${alert.controllers}'),
              Text('بدأ: ${DateTimeUtils.formatTime12(alert.startedAt)}'),
              Text('انتهى: ${DateTimeUtils.formatTime12(alert.endedAt)}'),
              const SizedBox(height: 8),
              Text('اجمالي الحجز: ${PriceUtils.formatJod(alert.total)}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                ref
                    .read(appStoreProvider)
                    .dismissBookingEndAlert(alert.bookingId);
                Navigator.pop(ctx);
              },
              child: const Text('اغلاق'),
            ),
            FilledButton(
              onPressed: () {
                final store = ref.read(appStoreProvider);
                final exists = store.bookings.any(
                  (b) => b.id == alert.bookingId,
                );
                if (exists) {
                  store.deleteBooking(alert.bookingId);
                }
                store.dismissBookingEndAlert(alert.bookingId);
                Navigator.pop(ctx);
              },
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      _dialogOpen = false;
      if (!mounted) return;
      if (ref.read(appStoreProvider).bookingEndAlerts.isNotEmpty) {
        Future(_showNextAlert);
      }
    });
  }

  @override
  void dispose() {
    _alertsSub?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
