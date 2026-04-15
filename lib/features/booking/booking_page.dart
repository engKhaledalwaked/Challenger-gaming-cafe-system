import 'package:challenger/core/models/app_models.dart';
import 'package:challenger/core/utils/datetime_utils.dart';
import 'package:challenger/core/theme/app_theme.dart';
import 'package:challenger/core/utils/price_utils.dart';
import 'package:challenger/core/utils/theme_utils.dart';
import 'package:challenger/state/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BookingPage extends ConsumerStatefulWidget {
  const BookingPage({super.key});

  @override
  ConsumerState<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends ConsumerState<BookingPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(appStoreProvider);
    final normalizedQuery = _searchQuery.trim().toLowerCase();
    final visibleDevices = normalizedQuery.isEmpty
        ? store.devices
        : store.devices.where((d) {
            final name = d.name.toLowerCase();
            final type = d.type.name.toLowerCase();
            return name.contains(normalizedQuery) ||
                type.contains(normalizedQuery);
          }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('صفحة الحجز')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final crossAxis = constraints.maxWidth > 1000
              ? 4
              : constraints.maxWidth > 700
              ? 3
              : 1;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                      textDirection: TextDirection.rtl,
                      style: Theme.of(context).textTheme.bodyMedium,
                      decoration: InputDecoration(
                        hintText: 'بحث عن جهاز...',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _searchQuery.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                                icon: const Icon(Icons.close, size: 20),
                              ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: visibleDevices.isEmpty
                    ? const Center(child: Text('لا توجد أجهزة مطابقة للبحث'))
                    : GridView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: visibleDevices.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxis,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: constraints.maxWidth > 700
                              ? 1.2
                              : 1.4,
                        ),
                        itemBuilder: (_, index) {
                          final device = visibleDevices[index];
                          final booking = store.bookingForDevice(device.id);
                          if (booking == null) {
                            return _AvailableDeviceCard(device: device);
                          }
                          return _ActiveBookingCard(
                            booking: booking,
                            device: device,
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AvailableDeviceCard extends ConsumerWidget {
  const _AvailableDeviceCard({required this.device});

  final GamingDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isGaming = isGamingTheme(context);

    if (isGaming) {
      return _GamingAvailableCard(
        device: device,
        onBook: () => _openCreateBookingDialog(context, ref, device),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(device.type.name.toUpperCase()),
                  const SizedBox(width: 6),
                  Icon(
                    device.type == ConsoleType.ps5
                        ? Icons.gamepad
                        : Icons.sports_esports,
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  device.name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const Spacer(),
              const SizedBox(height: 6),
              const Text('الحالة: متاح'),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () =>
                      _openCreateBookingDialog(context, ref, device),
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('حجز'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCreateBookingDialog(
    BuildContext context,
    WidgetRef ref,
    GamingDevice device,
  ) async {
    BookingMode mode = BookingMode.timed;
    int controllers = 2;
    String hoursText = '1';
    String minutesText = '0';
    final store = ref.read(appStoreProvider);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setLocal) => AlertDialog(
          title: Text('حجز ${device.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<BookingMode>(
                segments: const [
                  ButtonSegment(
                    value: BookingMode.timed,
                    label: Text('حجز عادي'),
                  ),
                  ButtonSegment(
                    value: BookingMode.open,
                    label: Text('حجز مفتوح'),
                  ),
                ],
                selected: {mode},
                onSelectionChanged: (s) => setLocal(() => mode = s.first),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: controllers,
                items: const [1, 2, 3, 4]
                    .map(
                      (e) =>
                          DropdownMenuItem(value: e, child: Text('$e ايادي')),
                    )
                    .toList(),
                onChanged: (v) => setLocal(() => controllers = v ?? 2),
                decoration: const InputDecoration(labelText: 'عدد الايادي'),
              ),
              const SizedBox(height: 8),
              if (mode == BookingMode.timed) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: hoursText,
                        keyboardType: TextInputType.number,
                        onChanged: (value) {
                          hoursText = value;
                          setLocal(() {});
                        },
                        decoration: const InputDecoration(
                          labelText: 'الساعات',
                          hintText: 'مثال: 2',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        initialValue: minutesText,
                        keyboardType: TextInputType.number,
                        onChanged: (value) {
                          minutesText = value;
                          setLocal(() {});
                        },
                        decoration: const InputDecoration(
                          labelText: 'الدقائق',
                          hintText: '0 - 59',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Builder(
                  builder: (_) {
                    final enteredHours = int.tryParse(hoursText.trim()) ?? 0;
                    final enteredMinutes =
                        int.tryParse(minutesText.trim()) ?? 0;
                    final safeMinutes =
                        enteredMinutes < 0 || enteredMinutes > 59
                        ? 0
                        : enteredMinutes;

                    final bookingPrice = store.estimateTimedBookingTotal(
                      type: device.type,
                      controllers: controllers,
                      hours: enteredHours,
                      minutes: safeMinutes,
                    );

                    return Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'سعر الحجز: ${PriceUtils.formatJod(bookingPrice)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('الغاء'),
            ),
            FilledButton(
              onPressed: () {
                var hours = 1;
                var minutes = 0;
                if (mode == BookingMode.timed) {
                  hours = int.tryParse(hoursText.trim()) ?? 0;
                  minutes = int.tryParse(minutesText.trim()) ?? 0;

                  if (hours < 0 || minutes < 0 || minutes > 59) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('ادخل وقتا صحيحا (الدقائق من 0 الى 59)'),
                      ),
                    );
                    return;
                  }

                  if (hours == 0 && minutes == 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('ادخل مدة حجز اكبر من صفر')),
                    );
                    return;
                  }
                }

                ref
                    .read(appStoreProvider)
                    .createBooking(
                      device: device,
                      mode: mode,
                      controllers: controllers,
                      hours: hours,
                      minutes: minutes,
                    );
                Navigator.pop(ctx);
              },
              child: const Text('تأكيد الحجز'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GamingAvailableCard extends StatelessWidget {
  const _GamingAvailableCard({required this.device, required this.onBook});

  final GamingDevice device;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [
              const Color(0xFF16213E),
              const Color(0xFF1A1A2E).withValues(alpha: 0.95),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: const Color(0xFF00F5FF).withValues(alpha: 0.4),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00F5FF).withValues(alpha: 0.1),
              blurRadius: 15,
              spreadRadius: -5,
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: const Color(0xFF00F5FF).withValues(alpha: 0.15),
                    border: Border.all(
                      color: const Color(0xFF00F5FF).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        device.type == ConsoleType.ps5
                            ? Icons.gamepad
                            : Icons.sports_esports,
                        size: 16,
                        color: const Color(0xFF00F5FF),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        device.type.name.toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xFF00F5FF),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    device.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      shadows: [
                        Shadow(color: Color(0xFF00F5FF), blurRadius: 6),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: const Color(0xFF00F5FF).withValues(alpha: 0.2),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 16,
                        color: Color(0xFF00F5FF),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'متاح',
                        style: TextStyle(
                          color: Color(0xFF00F5FF),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: onBook,
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text('حجز'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00F5FF),
                      foregroundColor: const Color(0xFF0D0D0D),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveBookingCard extends ConsumerWidget {
  const _ActiveBookingCard({required this.booking, required this.device});

  final Booking booking;
  final GamingDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nowAsync = ref.watch(nowTickProvider);
    final now = nowAsync.valueOrNull ?? DateTime.now();
    final store = ref.read(appStoreProvider);
    final status = store.bookingStatus(booking, now);
    final statusColors = Theme.of(context).extension<AppStatusColors>();
    final isOpenBooking = booking.mode == BookingMode.open;
    final colorScheme = Theme.of(context).colorScheme;

    Color glow = statusColors?.normal ?? Colors.teal;
    if (status == 'قريب الانتهاء') glow = statusColors?.warning ?? Colors.amber;
    if (status == 'منتهي') glow = statusColors?.danger ?? Colors.red;

    final borderColor = isOpenBooking
        ? colorScheme.secondary.withValues(alpha: 0.85)
        : glow.withValues(alpha: 0.7);
    final backgroundGradient = isOpenBooking
        ? LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              colorScheme.secondaryContainer.withValues(alpha: 0.75),
              colorScheme.surface,
            ],
          )
        : null;
    final backgroundColor = isOpenBooking
        ? colorScheme.secondaryContainer.withValues(alpha: 0.35)
        : null;

    final current = store.bookingCurrentTotal(booking, now);
    final projected = store.bookingProjectedTotal(booking, now);
    final baseHourly = booking.consoleType == ConsoleType.ps5
        ? store.ps5HourlyPrice
        : store.ps4HourlyPrice;
    final hourlyRate =
        baseHourly +
        (booking.controllers > 2 ? (booking.controllers - 2) * 0.5 : 0.0);

    return Card(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: borderColor,
            width: isOpenBooking ? 1.9 : 1.4,
          ),
          gradient: backgroundGradient,
          color: backgroundColor,
        ),
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, cardConstraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: cardConstraints.maxHeight,
                ),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(booking.consoleType.name.toUpperCase()),
                            const SizedBox(width: 6),
                            Icon(
                              booking.consoleType == ConsoleType.ps5
                                  ? Icons.gamepad
                                  : Icons.sports_esports,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Center(
                                  child: Text(
                                    device.name,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [Chip(label: Text(status))],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'تعديل',
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    _openEditBooking(context, ref, booking),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: booking.isPaused ? 'استئناف' : 'ايقاف',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => ref
                                    .read(appStoreProvider)
                                    .toggleBookingPause(booking.id),
                                icon: Icon(
                                  booking.isPaused
                                      ? Icons.play_arrow_rounded
                                      : Icons.pause_rounded,
                                ),
                              ),
                              IconButton(
                                tooltip: 'حذف',
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  final invoice = ref
                                      .read(appStoreProvider)
                                      .deleteBooking(booking.id);
                                  if (invoice == null) return;
                                  _showDoneDialog(
                                    context,
                                    invoice,
                                    device.name,
                                  );
                                },
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'عدد الايادي: ${booking.controllers}',
                          textAlign: TextAlign.right,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'بدأ: ${DateTimeUtils.formatTime12(booking.startedAt)}',
                          textAlign: TextAlign.right,
                        ),
                      ),
                      if (booking.mode == BookingMode.timed &&
                          booking.plannedEndAt != null)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'ينتهي: ${DateTimeUtils.formatTime12(booking.plannedEndAt!)}',
                            textAlign: TextAlign.right,
                          ),
                        ),
                      const SizedBox(height: 6),
                      _TimerView(booking: booking, now: now),
                      const SizedBox(height: 8),
                      if (booking.mode == BookingMode.open)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'السعر الحالي: ${PriceUtils.formatJod(current)}',
                            textAlign: TextAlign.right,
                          ),
                        ),
                      if (booking.mode == BookingMode.open && booking.isPaused)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'السعر المتوقع: ${PriceUtils.formatJod(projected)}',
                            textAlign: TextAlign.right,
                          ),
                        ),
                      if (booking.mode == BookingMode.timed)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'السعر المتوقع: ${PriceUtils.formatJod(projected)}',
                            textAlign: TextAlign.right,
                          ),
                        ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'سعر الساعة: ${PriceUtils.formatJod(hourlyRate)}',
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openEditBooking(
    BuildContext context,
    WidgetRef ref,
    Booking booking,
  ) async {
    int controllers = booking.controllers;
    int addHours = 0;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setLocal) => AlertDialog(
          title: const Text('تعديل الحجز'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: controllers,
                items: const [1, 2, 3, 4]
                    .map(
                      (e) =>
                          DropdownMenuItem(value: e, child: Text('$e ايادي')),
                    )
                    .toList(),
                onChanged: (v) =>
                    setLocal(() => controllers = v ?? booking.controllers),
                decoration: const InputDecoration(
                  labelText: 'عدد الايادي الحالي',
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                initialValue: addHours,
                items: List.generate(
                  7,
                  (i) => DropdownMenuItem(value: i, child: Text('+ $i ساعة')),
                ),
                onChanged: (v) => setLocal(() => addHours = v ?? 0),
                decoration: const InputDecoration(labelText: 'اضافة وقت'),
              ),
              const SizedBox(height: 8),
              const Text(
                'يتم حفظ تسعير الوقت الذي مر، والتعديل يطبق على الوقت المتبقي.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('الغاء'),
            ),
            FilledButton(
              onPressed: () {
                ref
                    .read(appStoreProvider)
                    .editBooking(
                      bookingId: booking.id,
                      controllers: controllers,
                      addHours: addHours,
                    );
                Navigator.pop(ctx);
              },
              child: const Text('حفظ التعديل'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDoneDialog(
    BuildContext context,
    SalesInvoice invoice,
    String deviceName,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تم انهاء الحجز'),
        content: Text(
          '$deviceName\nرقم الفاتورة: ${invoice.number}\nالمبلغ: ${PriceUtils.formatJod(invoice.total)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('اغلاق'),
          ),
        ],
      ),
    );
  }
}

class _TimerView extends StatelessWidget {
  const _TimerView({required this.booking, required this.now});

  final Booking booking;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    if (booking.mode == BookingMode.open) {
      final timerNow = booking.isPaused ? booking.lastRateSettleAt : now;
      final elapsed = timerNow.difference(booking.startedAt);
      final h = elapsed.inHours;
      final m = elapsed.inMinutes.remainder(60);
      final s = elapsed.inSeconds.remainder(60);
      return Align(
        alignment: Alignment.centerRight,
        child: Text(
          'المؤقت: ${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}',
          textAlign: TextAlign.right,
        ),
      );
    }

    final end = booking.plannedEndAt;
    if (end == null) return const SizedBox.shrink();

    final total = end.difference(booking.startedAt).inSeconds;
    final timerNow = booking.isPaused ? booking.lastRateSettleAt : now;
    final remain = end.difference(timerNow).inSeconds.clamp(0, total);
    final p = total == 0 ? 0.0 : 1 - (remain / total);

    final r = Duration(seconds: remain);
    final h = r.inHours;
    final m = r.inMinutes.remainder(60);
    final s = r.inSeconds.remainder(60);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          'المتبقي: ${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}',
          textAlign: TextAlign.right,
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: p.clamp(0.0, 1.0)),
      ],
    );
  }
}
