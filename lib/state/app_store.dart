import 'dart:async';
import 'dart:convert';

import 'package:challenger/core/models/app_models.dart';
import 'package:challenger/core/supabase/supabase_bootstrap.dart';
import 'package:challenger/core/theme/app_theme.dart';
import 'package:challenger/core/utils/price_utils.dart';
import 'package:challenger/core/utils/value_parsers.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

const Duration _kNowTickInterval = Duration(seconds: 1);
const Duration _kRealtimeDebounce = Duration(milliseconds: 120);
const Duration _kDbTimeout = Duration(seconds: 8);
const int _kControllersIncludedInBaseRate = 2;
const double _kExtraControllerRatePerHour = 0.5;
const int _kMaxWithdrawals = 2;

final appStoreProvider = ChangeNotifierProvider<AppStore>((ref) {
  return AppStore();
});

final nowTickProvider = StreamProvider<DateTime>((ref) {
  return Stream<DateTime>.periodic(_kNowTickInterval, (_) => DateTime.now());
});

class BookingEndAlert {
  BookingEndAlert({
    required this.bookingId,
    required this.deviceName,
    required this.consoleType,
    required this.controllers,
    required this.startedAt,
    required this.endedAt,
    required this.total,
  });

  final String bookingId;
  final String deviceName;
  final ConsoleType consoleType;
  final int controllers;
  final DateTime startedAt;
  final DateTime endedAt;
  final double total;
}

class AppStore extends ChangeNotifier {
  final _uuid = const Uuid();
  Timer? _bookingWatchTimer;
  Timer? _realtimeRefreshDebounce;
  RealtimeChannel? _realtimeChannel;
  bool _isRealtimeRefreshing = false;

  static const String _themeLocalKey = 'app_theme_type';

  static const Set<String> _realtimeTables = {
    'app_settings',
    'devices',
    'bookings',
    'products',
    'cart_lines',
    'invoices',
    'expenses',
    'withdrawals',
    'report_snapshots',
  };

  static const String _settingsSelectBase =
      'id, ps4_hourly_price, ps5_hourly_price, zero_cash';
  static const String _settingsSelectWithTheme =
      '$_settingsSelectBase, theme_type';

  AppStore() {
    _initRealtimeSync();
    _runDetached(_loadThemeFromLocal(), 'load theme from local');
    _runDetached(_loadFromDatabase(), 'initial database load');
    _bookingWatchTimer = Timer.periodic(
      _kNowTickInterval,
      (_) => _scanForFinishedBookings(),
    );
  }

  Future<void> _loadThemeFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeStr = prefs.getString(_themeLocalKey);
      if (themeStr == 'gaming') {
        currentTheme = AppThemeType.gaming;
      } else {
        currentTheme = AppThemeType.standard;
      }
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to load theme from local: $e');
      }
    }
  }

  Future<void> _saveThemeToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _themeLocalKey,
        currentTheme == AppThemeType.gaming ? 'gaming' : 'standard',
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to save theme to local: $e');
      }
    }
  }

  void _initRealtimeSync() {
    final client = _client;
    if (client == null) return;

    final channel = client.channel('public:app_store_sync');
    for (final table in _realtimeTables) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => _scheduleRealtimeRefresh(),
      );
    }

    channel.subscribe((status, _) {
      if (kDebugMode) {
        debugPrint('Realtime app_store_sync: $status');
      }
      if (status == RealtimeSubscribeStatus.subscribed) {
        _scheduleRealtimeRefresh();
      }
    });

    _realtimeChannel = channel;
  }

  void _scheduleRealtimeRefresh() {
    _realtimeRefreshDebounce?.cancel();
    _realtimeRefreshDebounce = Timer(_kRealtimeDebounce, () {
      _runDetached(_refreshFromRealtime(), 'realtime refresh');
    });
  }

  Future<void> _refreshFromRealtime() async {
    if (_isRealtimeRefreshing) return;
    _isRealtimeRefreshing = true;
    try {
      await _loadFromDatabase();
    } finally {
      _isRealtimeRefreshing = false;
    }
  }

  Future<void> _syncCartToDb() async {
    final client = _client;
    if (client == null) return;

    await _safeDb(() async {
      await client
          .from('cart_lines')
          .delete()
          .gt('updated_at', '1900-01-01T00:00:00Z');

      if (cart.isEmpty) return;

      await client
          .from('cart_lines')
          .insert(
            cart
                .map(
                  (line) => {
                    'id': _uuid.v4(),
                    'product_id': line.productId,
                    'quantity': line.quantity,
                    'updated_at': _toDbTimestamp(DateTime.now()),
                  },
                )
                .toList(),
          );
    }, 'sync cart');
  }

  double ps4HourlyPrice = 1.5;
  double ps5HourlyPrice = 2.0;
  double zeroCash = 0;
  AppThemeType currentTheme = AppThemeType.standard;

  final List<GamingDevice> devices = List.generate(
    8,
    (i) => GamingDevice(
      id: const Uuid().v4(),
      name: 'جهاز ${i + 1}',
      type: ConsoleType.ps5,
    ),
  );

  final List<Booking> bookings = [];
  final List<Product> products = [];
  final List<CartLine> cart = [];

  final List<SalesInvoice> bookingInvoices = [];
  final List<SalesInvoice> cashierInvoices = [];
  final List<SalesInvoice> deletedInvoices = [];

  final List<ExpenseItem> expenses = [];
  final List<WithdrawalItem> withdrawals = [];
  final List<ReportSnapshot> snapshots = [];
  final List<BookingEndAlert> bookingEndAlerts = [];

  final Set<String> _notifiedEndedBookingIds = <String>{};

  int _bookingInvoiceCounter = 1;
  int _cashierInvoiceCounter = 1;

  SupabaseClient? get _client {
    if (!SupabaseBootstrap.isInitialized) return null;
    return Supabase.instance.client;
  }

  double _asDouble(dynamic value) {
    return parseDouble(value);
  }

  int _asInt(dynamic value) {
    return parseInt(value);
  }

  DateTime _asDate(dynamic value, {DateTime? fallback}) {
    return parseDateTimeLocal(value, fallback: fallback);
  }

  String _toDbTimestamp(DateTime value) => value.toUtc().toIso8601String();

  void _applySettingsRow(Map<String, dynamic> settings) {
    ps4HourlyPrice = PriceUtils.roundToQuarter(
      _asDouble(settings['ps4_hourly_price']),
    );
    ps5HourlyPrice = PriceUtils.roundToQuarter(
      _asDouble(settings['ps5_hourly_price']),
    );
    zeroCash = PriceUtils.roundMoney(_asDouble(settings['zero_cash']));
    // Load theme preference
    final themeStr = settings['theme_type'] as String?;
    if (themeStr == 'gaming') {
      currentTheme = AppThemeType.gaming;
    } else {
      currentTheme = AppThemeType.standard;
    }
  }

  Map<String, dynamic>? _decodeSettingsPayload(dynamic payload) {
    if (payload is Map) {
      return Map<String, dynamic>.from(payload);
    }
    if (payload is List && payload.isNotEmpty && payload.first is Map) {
      return Map<String, dynamic>.from(payload.first as Map);
    }
    if (payload is String) {
      try {
        final decoded = jsonDecode(payload);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        // Ignore invalid JSON payloads and let fallback handle it.
      }
    }
    return null;
  }

  bool _isMissingThemeTypeColumn(Object error) {
    if (error is! PostgrestException) return false;
    final msg = error.message.toLowerCase();
    return msg.contains('column app_settings.theme_type does not exist') ||
        msg.contains("could not find the 'theme_type' column");
  }

  Future<Map<String, dynamic>?> _refreshSettingsDirect(
    SupabaseClient client,
  ) async {
    try {
      final settings = await client
          .from('app_settings')
          .select(_settingsSelectWithTheme)
          .limit(1)
          .maybeSingle()
          .timeout(_kDbTimeout);
      if (settings == null) return null;
      return Map<String, dynamic>.from(settings);
    } on PostgrestException catch (e) {
      if (!_isMissingThemeTypeColumn(e)) rethrow;

      final legacySettings = await client
          .from('app_settings')
          .select(_settingsSelectBase)
          .limit(1)
          .maybeSingle()
          .timeout(_kDbTimeout);
      if (legacySettings == null) return null;

      final map = Map<String, dynamic>.from(legacySettings);
      map['theme_type'] = currentTheme == AppThemeType.gaming
          ? 'gaming'
          : 'standard';
      return map;
    }
  }

  Future<Map<String, dynamic>?> _updatePricesDirect(
    SupabaseClient client, {
    required double ps4,
    required double ps5,
  }) async {
    final existing = await client
        .from('app_settings')
        .select('id')
        .limit(1)
        .maybeSingle()
        .timeout(_kDbTimeout);

    final data = {
      'ps4_hourly_price': ps4,
      'ps5_hourly_price': ps5,
      'zero_cash': zeroCash,
      'updated_at': _toDbTimestamp(DateTime.now()),
    };

    if (existing == null) {
      await client.from('app_settings').insert(data).timeout(_kDbTimeout);
    } else {
      await client
          .from('app_settings')
          .update(data)
          .eq('id', existing['id'] as String)
          .timeout(_kDbTimeout);
    }

    return _refreshSettingsDirect(client);
  }

  Future<String?> refreshSettingsFromDatabase() async {
    final client = _client;
    if (client == null) return '[DB_OFFLINE] قاعدة البيانات غير متصلة حاليا.';

    try {
      final rpcPayload = await client
          .rpc('get_app_settings_json')
          .timeout(_kDbTimeout);

      final map = _decodeSettingsPayload(rpcPayload);
      if (map == null ||
          !map.containsKey('ps4_hourly_price') ||
          !map.containsKey('ps5_hourly_price')) {
        final direct = await _refreshSettingsDirect(client);
        if (direct == null) {
          return '[SETTINGS_MISSING] لا يوجد سجل اعدادات في قاعدة البيانات.';
        }
        _applySettingsRow(direct);
        notifyListeners();
        return null;
      }

      _applySettingsRow(map);
      notifyListeners();
      return null;
    } on TimeoutException {
      return '[DB_TIMEOUT] انتهت مهلة الاتصال بقاعدة البيانات.';
    } on PostgrestException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('get_app_settings_json') &&
          msg.contains('does not exist')) {
        try {
          final direct = await _refreshSettingsDirect(client);
          if (direct == null) {
            return '[SETTINGS_MISSING] لا يوجد سجل اعدادات في قاعدة البيانات.';
          }
          _applySettingsRow(direct);
          notifyListeners();
          return null;
        } catch (_) {
          return '[RPC_MISSING] دالة جلب الاعدادات غير موجودة في قاعدة البيانات.';
        }
      }
      return '[SETTINGS_READ_ERROR:${e.code}] ${e.message}';
    } catch (e) {
      return '[SETTINGS_READ_ERROR:${e.runtimeType}] تعذر تحميل الاعدادات.';
    }
  }

  Future<String?> updatePricesInDatabase({
    required double ps4,
    required double ps5,
  }) async {
    final client = _client;
    if (client == null) return '[DB_OFFLINE] قاعدة البيانات غير متصلة حاليا.';

    try {
      final roundedPs4 = PriceUtils.roundToQuarter(ps4);
      final roundedPs5 = PriceUtils.roundToQuarter(ps5);
      final result = await client
          .rpc(
            'set_hourly_prices_json',
            params: {'p_ps4': roundedPs4, 'p_ps5': roundedPs5},
          )
          .timeout(_kDbTimeout);

      final map = _decodeSettingsPayload(result);
      if (map == null) {
        final direct = await _updatePricesDirect(
          client,
          ps4: roundedPs4,
          ps5: roundedPs5,
        );
        if (direct == null) {
          return '[SETTINGS_WRITE_ERROR] تعذر قراءة نتيجة حفظ الاسعار من قاعدة البيانات.';
        }
        _applySettingsRow(direct);
        notifyListeners();
        return null;
      }

      _applySettingsRow(map);
      notifyListeners();
      return null;
    } on TimeoutException {
      return '[DB_TIMEOUT] انتهت مهلة الاتصال بقاعدة البيانات.';
    } on PostgrestException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('set_hourly_prices_json') &&
          msg.contains('does not exist')) {
        try {
          final direct = await _updatePricesDirect(
            client,
            ps4: PriceUtils.roundToQuarter(ps4),
            ps5: PriceUtils.roundToQuarter(ps5),
          );
          if (direct == null) {
            return '[SETTINGS_MISSING] لا يوجد سجل اعدادات في قاعدة البيانات.';
          }
          _applySettingsRow(direct);
          notifyListeners();
          return null;
        } catch (_) {
          return '[RPC_MISSING] دالة حفظ الاعدادات غير موجودة في قاعدة البيانات.';
        }
      }
      return '[SETTINGS_WRITE_ERROR:${e.code}] ${e.message}';
    } catch (e) {
      return '[SETTINGS_WRITE_ERROR:${e.runtimeType}] تعذر حفظ السعر.';
    }
  }

  String? _verifyHashLocally({
    required String enteredHash,
    required String storedHash,
  }) {
    if (storedHash.isEmpty) {
      return '[NO_PASSWORD] لا توجد كلمة سر مضبوطة في قاعدة البيانات.';
    }
    if (!_constantTimeEquals(enteredHash, storedHash)) {
      return '[WRONG_PASSWORD] كلمة السر غير صحيحة.';
    }
    return null;
  }

  bool _constantTimeEquals(String left, String right) {
    if (left.length != right.length) return false;
    var diff = 0;
    for (var i = 0; i < left.length; i++) {
      diff |= left.codeUnitAt(i) ^ right.codeUnitAt(i);
    }
    return diff == 0;
  }

  String _joinedPostgrestError(PostgrestException e) {
    final msg = e.message.toLowerCase();
    final details = (e.details?.toString() ?? '').toLowerCase();
    final hint = (e.hint?.toString() ?? '').toLowerCase();
    return '$msg | $details | $hint';
  }

  bool _isPasswordRpcMissing(String joinedError) {
    return joinedError.contains('validate_admin_password_hash') &&
        (joinedError.contains('does not exist') ||
            joinedError.contains('42883'));
  }

  bool _isPermissionIssue(String joinedError) {
    return joinedError.contains('permission denied') ||
        joinedError.contains('rls') ||
        joinedError.contains('row-level security');
  }

  Future<String?> _handlePasswordPostgrestError(
    SupabaseClient client,
    String enteredHash,
    PostgrestException e,
  ) async {
    final joinedError = _joinedPostgrestError(e);

    if (joinedError.contains('admin_password_hash')) {
      return '[COLUMN_MISSING] عمود كلمة السر غير موجود في قاعدة البيانات.';
    }
    if (joinedError.contains('updated_at')) {
      return '[SCHEMA_MISMATCH] مخطط app_settings قديم ويحتاج مزامنة migrations.';
    }
    if (_isPasswordRpcMissing(joinedError)) {
      return _validateAdminPasswordViaTableRead(client, enteredHash);
    }
    if (_isPermissionIssue(joinedError)) {
      return '[DB_PERMISSION] لا توجد صلاحية كافية للتحقق من كلمة السر بالمفتاح الحالي.';
    }

    try {
      return await _validateAdminPasswordViaTableRead(client, enteredHash);
    } catch (_) {
      return '[VERIFY_ERROR_POSTGREST:${e.code}] ${e.message}';
    }
  }

  Future<String?> _validateAdminPasswordViaTableRead(
    SupabaseClient client,
    String enteredHash,
  ) async {
    final rows = await client
        .from('app_settings')
        .select('admin_password_hash')
        .limit(30)
        .timeout(_kDbTimeout);

    if (rows.isEmpty) {
      return '[NO_PASSWORD] لا توجد كلمة سر مخزنة في قاعدة البيانات.';
    }

    String storedHash = '';
    for (final row in rows) {
      final map = Map<String, dynamic>.from(row);
      final candidate = map['admin_password_hash']?.toString() ?? '';
      if (candidate.isNotEmpty) {
        storedHash = candidate;
        break;
      }
    }

    return _verifyHashLocally(enteredHash: enteredHash, storedHash: storedHash);
  }

  Future<String?> validateAdminPassword(String password) async {
    final client = _client;
    if (client == null) return '[DB_OFFLINE] قاعدة البيانات غير متصلة حاليا.';
    String enteredHash = '';

    try {
      if (password.isEmpty) return '[EMPTY_INPUT] ادخل كلمة السر.';
      enteredHash = sha256.convert(utf8.encode(password)).toString();

      final rpcResult = await client
          .rpc(
            'validate_admin_password_hash',
            params: {'input_hash': enteredHash},
          )
          .timeout(_kDbTimeout);

      if (rpcResult is bool) {
        if (!rpcResult) {
          return '[WRONG_PASSWORD] كلمة السر غير صحيحة.';
        }
        return null;
      }

      // Some PostgREST setups may wrap scalar RPC output; fallback safely.
      return await _validateAdminPasswordViaTableRead(client, enteredHash);
    } on TimeoutException {
      return '[DB_TIMEOUT] انتهت مهلة الاتصال بقاعدة البيانات. حاول مرة اخرى.';
    } on PostgrestException catch (e) {
      return _handlePasswordPostgrestError(client, enteredHash, e);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Password verify failed: $e');
      }
      if (e.toString().contains('admin_password_hash')) {
        return '[COLUMN_MISSING] عمود كلمة السر غير موجود في قاعدة البيانات.';
      }
      return '[VERIFY_ERROR:${e.runtimeType}] تعذر التحقق من كلمة السر حاليا.';
    }
  }

  Future<void> _loadFromDatabase() async {
    final client = _client;
    if (client == null) return;

    try {
      final settings = await _refreshSettingsDirect(client);

      if (settings != null) {
        _applySettingsRow(settings);
      }

      final deviceRows = await client
          .from('devices')
          .select('id, name, type, sort_no')
          .order('sort_no', ascending: true);

      if (deviceRows.isEmpty) {
        await _persistDevices();
      } else {
        devices
          ..clear()
          ..addAll(
            deviceRows.map(
              (row) => GamingDevice(
                id: row['id'] as String,
                name: row['name'] as String,
                type: (row['type'] as String) == 'ps4'
                    ? ConsoleType.ps4
                    : ConsoleType.ps5,
              ),
            ),
          );
      }

      final productsRows = await client
          .from('products')
          .select('id, name, price_jod, initial_qty, current_qty')
          .order('updated_at', ascending: true);
      products
        ..clear()
        ..addAll(
          productsRows.map(
            (row) => Product(
              id: row['id'] as String,
              name: row['name'] as String,
              price: _asDouble(row['price_jod']),
              initialQuantity: _asInt(row['initial_qty']),
              currentQuantity: _asInt(row['current_qty']),
            ),
          ),
        );

      final cartRows = await client
          .from('cart_lines')
          .select('product_id, quantity')
          .order('updated_at', ascending: true);

      final productById = {for (final p in products) p.id: p};
      cart
        ..clear()
        ..addAll(
          cartRows
              .where((row) => productById.containsKey(row['product_id']))
              .map((row) {
                final product = productById[row['product_id']]!;
                return CartLine(
                  productId: product.id,
                  name: product.name,
                  unitPrice: product.price,
                  quantity: _asInt(row['quantity']),
                );
              }),
        );

      final deviceTypeById = {for (final d in devices) d.id: d.type};
      final localNow = DateTime.now();
      final zoneOffset = localNow.timeZoneOffset;
      final bookingsRows = await client
          .from('bookings')
          .select(
            'id, device_id, mode, controllers_count, started_at, planned_end_at, is_paused, accrued_jod, projected_jod_raw, last_rate_settle_at, status',
          )
          .eq('status', 'active')
          .order('started_at', ascending: true);

      bookings
        ..clear()
        ..addAll(
          bookingsRows.map((row) {
            final deviceId = row['device_id'] as String;
            var startedAt = _asDate(row['started_at']);
            var plannedEndAt = row['planned_end_at'] == null
                ? null
                : _asDate(row['planned_end_at']);
            var lastRateSettleAt = _asDate(row['last_rate_settle_at']);

            // Auto-correct older rows saved without timezone (shifted to future).
            if (startedAt.isAfter(localNow.add(const Duration(minutes: 5)))) {
              startedAt = startedAt.subtract(zoneOffset);
              plannedEndAt = plannedEndAt?.subtract(zoneOffset);
              lastRateSettleAt = lastRateSettleAt.subtract(zoneOffset);
            }

            return Booking(
              id: row['id'] as String,
              deviceId: deviceId,
              consoleType: deviceTypeById[deviceId] ?? ConsoleType.ps5,
              controllers: _asInt(row['controllers_count']),
              mode: (row['mode'] as String) == 'open'
                  ? BookingMode.open
                  : BookingMode.timed,
              startedAt: startedAt,
              plannedEndAt: plannedEndAt,
              hourlyRateAtStart: _rateFor(
                deviceTypeById[deviceId] ?? ConsoleType.ps5,
                _asInt(row['controllers_count']),
              ),
              accruedJod: _asDouble(row['accrued_jod']),
              projectedJodRaw: row['projected_jod_raw'] == null
                  ? null
                  : _asDouble(row['projected_jod_raw']),
              lastRateSettleAt: lastRateSettleAt,
              isPaused: row['is_paused'] == true,
            );
          }),
        );

      final invoicesRows = await client
          .from('invoices')
          .select(
            'id, invoice_no, type, title, details, total_jod, is_deleted, created_at',
          )
          .order('created_at', ascending: true);

      bookingInvoices.clear();
      cashierInvoices.clear();
      deletedInvoices.clear();

      for (final row in invoicesRows) {
        final invoice = SalesInvoice(
          id: row['id'] as String,
          number: _asInt(row['invoice_no']),
          type: row['type'] as String,
          createdAt: _asDate(row['created_at']),
          total: _asDouble(row['total_jod']),
          title: row['title'] as String,
          details: (row['details'] ?? '') as String,
        );

        if (row['is_deleted'] == true) {
          deletedInvoices.add(invoice);
        } else if (invoice.type == 'cashier') {
          cashierInvoices.add(invoice);
        } else {
          bookingInvoices.add(invoice);
        }
      }

      _bookingInvoiceCounter =
          (bookingInvoices
              .map((e) => e.number)
              .fold<int>(0, (a, b) => a > b ? a : b)) +
          1;
      _cashierInvoiceCounter =
          (cashierInvoices
              .map((e) => e.number)
              .fold<int>(0, (a, b) => a > b ? a : b)) +
          1;

      final expenseRows = await client
          .from('expenses')
          .select('id, name, amount_jod, created_at')
          .order('created_at', ascending: true);
      expenses
        ..clear()
        ..addAll(
          expenseRows.map(
            (row) => ExpenseItem(
              id: row['id'] as String,
              name: row['name'] as String,
              amount: _asDouble(row['amount_jod']),
              createdAt: _asDate(row['created_at']),
            ),
          ),
        );

      final withdrawalRows = await client
          .from('withdrawals')
          .select('id, name, amount_jod, created_at')
          .order('created_at', ascending: true);
      withdrawals
        ..clear()
        ..addAll(
          withdrawalRows.map(
            (row) => WithdrawalItem(
              id: row['id'] as String,
              name: row['name'] as String,
              amount: _asDouble(row['amount_jod']),
              createdAt: _asDate(row['created_at']),
            ),
          ),
        );

      try {
        final snapshotRows = await client
            .from('report_snapshots')
            .select('id, name, saved_at, payload')
            .order('saved_at', ascending: true);

        snapshots
          ..clear()
          ..addAll(
            snapshotRows.map(
              (row) => ReportSnapshot(
                id: row['id'] as String,
                name: row['name'] as String,
                savedAt: _asDate(row['saved_at']),
                payload: Map<String, dynamic>.from(
                  (row['payload'] as Map?) ?? const {},
                ),
              ),
            ),
          );
      } catch (_) {
        // Keep snapshots local when table is not yet migrated.
      }

      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to load Supabase data: $e');
      }
    }
  }

  Future<void> _upsertSettings() async {
    final client = _client;
    if (client == null) return;

    try {
      final existing = await client
          .from('app_settings')
          .select('id')
          .limit(1)
          .maybeSingle();

      final data = {
        'ps4_hourly_price': ps4HourlyPrice,
        'ps5_hourly_price': ps5HourlyPrice,
        'zero_cash': zeroCash,
        'theme_type': currentTheme == AppThemeType.gaming
            ? 'gaming'
            : 'standard',
        'updated_at': _toDbTimestamp(DateTime.now()),
      };

      Future<void> save(Map<String, Object?> payload) async {
        if (existing == null) {
          await client.from('app_settings').insert(payload);
        } else {
          await client
              .from('app_settings')
              .update(payload)
              .eq('id', existing['id'] as String);
        }
      }

      try {
        await save(data);
      } on PostgrestException catch (e) {
        if (!_isMissingThemeTypeColumn(e)) rethrow;

        final legacyData = Map<String, Object?>.from(data)
          ..remove('theme_type');
        await save(legacyData);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to upsert settings: $e');
      }
    }
  }

  Future<void> _persistDevices() async {
    final client = _client;
    if (client == null) return;

    try {
      await client.from('devices').delete().gt('sort_no', 0);
      if (devices.isEmpty) return;

      await client
          .from('devices')
          .insert(
            List.generate(
              devices.length,
              (index) => {
                'id': devices[index].id,
                'sort_no': index + 1,
                'name': devices[index].name,
                'type': devices[index].type == ConsoleType.ps4 ? 'ps4' : 'ps5',
                'is_active': true,
              },
            ),
          );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to persist devices: $e');
      }
    }
  }

  Future<void> _upsertProduct(Product p) async {
    final client = _client;
    if (client == null) return;

    try {
      await client.from('products').upsert({
        'id': p.id,
        'name': p.name,
        'price_jod': p.price,
        'initial_qty': p.initialQuantity,
        'current_qty': p.currentQuantity,
        'updated_at': _toDbTimestamp(DateTime.now()),
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to upsert product: $e');
      }
    }
  }

  Future<void> _upsertBooking(
    Booking booking, {
    String status = 'active',
  }) async {
    final client = _client;
    if (client == null) return;

    try {
      await client.from('bookings').upsert({
        'id': booking.id,
        'device_id': booking.deviceId,
        'mode': booking.mode == BookingMode.open ? 'open' : 'timed',
        'controllers_count': booking.controllers,
        'started_at': _toDbTimestamp(booking.startedAt),
        'planned_end_at': booking.plannedEndAt == null
            ? null
            : _toDbTimestamp(booking.plannedEndAt!),
        'is_paused': booking.isPaused,
        'accrued_jod': booking.accruedJod,
        'projected_jod_raw': booking.projectedJodRaw,
        'last_rate_settle_at': _toDbTimestamp(booking.lastRateSettleAt),
        'status': status,
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to upsert booking: $e');
      }
    }
  }

  Future<void> _insertInvoice(
    SalesInvoice invoice, {
    bool isDeleted = false,
  }) async {
    final client = _client;
    if (client == null) return;

    try {
      await client.from('invoices').upsert({
        'id': invoice.id,
        'invoice_no': invoice.number,
        'type': invoice.type,
        'title': invoice.title,
        'details': invoice.details,
        'total_jod': invoice.total,
        'is_deleted': isDeleted,
        'created_at': _toDbTimestamp(invoice.createdAt),
        'deleted_at': isDeleted ? _toDbTimestamp(DateTime.now()) : null,
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to insert invoice: $e');
      }
    }
  }

  Future<void> _safeDb(Future<void> Function() action, String label) async {
    try {
      await action();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Supabase $label failed: $e');
      }
    }
  }

  void _runDetached(Future<void> operation, String label) {
    unawaited(
      operation.catchError((Object error, StackTrace stackTrace) {
        if (kDebugMode) {
          debugPrint('Detached operation failed ($label): $error');
        }
      }),
    );
  }

  String _deviceNameById(String deviceId) {
    for (final d in devices) {
      if (d.id == deviceId) return d.name;
    }
    return deviceId;
  }

  Booking? _bookingById(String bookingId) {
    for (final booking in bookings) {
      if (booking.id == bookingId) return booking;
    }
    return null;
  }

  Product? _productById(String productId) {
    for (final product in products) {
      if (product.id == productId) return product;
    }
    return null;
  }

  CartLine? _cartLineByProductId(String productId) {
    for (final line in cart) {
      if (line.productId == productId) return line;
    }
    return null;
  }

  void _scanForFinishedBookings() {
    if (bookings.isEmpty) return;

    final now = DateTime.now();
    var changed = false;

    for (final booking in bookings) {
      if (booking.mode != BookingMode.timed || booking.plannedEndAt == null) {
        continue;
      }
      if (booking.isPaused) continue;
      if (now.isBefore(booking.plannedEndAt!)) continue;
      if (_notifiedEndedBookingIds.contains(booking.id)) continue;

      _settleAccrued(booking, now: booking.plannedEndAt);
      final total = bookingCurrentTotal(booking, booking.plannedEndAt!);

      bookingEndAlerts.insert(
        0,
        BookingEndAlert(
          bookingId: booking.id,
          deviceName: _deviceNameById(booking.deviceId),
          consoleType: booking.consoleType,
          controllers: booking.controllers,
          startedAt: booking.startedAt,
          endedAt: booking.plannedEndAt!,
          total: total,
        ),
      );

      _notifiedEndedBookingIds.add(booking.id);
      changed = true;
    }

    if (changed) {
      notifyListeners();
      for (final booking in bookings.where(
        (b) => _notifiedEndedBookingIds.contains(b.id),
      )) {
        _runDetached(_upsertBooking(booking), 'sync finished booking');
      }
    }
  }

  void dismissBookingEndAlert(String bookingId) {
    bookingEndAlerts.removeWhere((a) => a.bookingId == bookingId);
    notifyListeners();
  }

  @override
  void dispose() {
    _bookingWatchTimer?.cancel();
    _realtimeRefreshDebounce?.cancel();
    final channel = _realtimeChannel;
    if (channel != null && SupabaseBootstrap.isInitialized) {
      _runDetached(
        Supabase.instance.client.removeChannel(channel),
        'remove realtime channel',
      );
    }
    super.dispose();
  }

  double _deviceBasePrice(ConsoleType type) {
    return type == ConsoleType.ps5 ? ps5HourlyPrice : ps4HourlyPrice;
  }

  double _rateFor(ConsoleType type, int controllers) {
    final extra = controllers > _kControllersIncludedInBaseRate
        ? (controllers - _kControllersIncludedInBaseRate) *
              _kExtraControllerRatePerHour
        : 0.0;
    return _deviceBasePrice(type) + extra;
  }

  double estimateTimedBookingTotal({
    required ConsoleType type,
    required int controllers,
    required int hours,
    required int minutes,
  }) {
    final durationHours = hours + (minutes / 60.0);
    return PriceUtils.roundToQuarter(
      durationHours * _rateFor(type, controllers),
    );
  }

  Booking? bookingForDevice(String deviceId) {
    for (final booking in bookings) {
      if (booking.deviceId == deviceId) {
        return booking;
      }
    }
    return null;
  }

  Future<String?> updatePrices({required double ps4, required double ps5}) {
    return updatePricesInDatabase(ps4: ps4, ps5: ps5);
  }

  void updateDevices(List<ConsoleType> types) {
    final next = List.generate(
      types.length,
      (index) => GamingDevice(
        id: index < devices.length ? devices[index].id : _uuid.v4(),
        name: 'جهاز ${index + 1}',
        type: types[index],
      ),
    );

    devices
      ..clear()
      ..addAll(next);
    final removedIds = bookings
        .where((b) => devices.every((d) => d.id != b.deviceId))
        .map((b) => b.id)
        .toList();
    bookings.removeWhere((b) => removedIds.contains(b.id));
    bookingEndAlerts.removeWhere((a) => removedIds.contains(a.bookingId));
    _notifiedEndedBookingIds.removeAll(removedIds);
    _runDetached(_persistDevices(), 'persist devices');
    notifyListeners();
  }

  void createBooking({
    required GamingDevice device,
    required BookingMode mode,
    required int controllers,
    required int hours,
    required int minutes,
  }) {
    if (bookingForDevice(device.id) != null) return;

    final now = DateTime.now();
    final booking = Booking(
      id: _uuid.v4(),
      deviceId: device.id,
      consoleType: device.type,
      controllers: controllers,
      mode: mode,
      startedAt: now,
      plannedEndAt: mode == BookingMode.timed
          ? now.add(Duration(hours: hours, minutes: minutes))
          : null,
      hourlyRateAtStart: _rateFor(device.type, controllers),
    );

    bookings.add(booking);
    _runDetached(_upsertBooking(booking), 'create booking upsert');
    notifyListeners();
  }

  void _settleAccrued(Booking booking, {DateTime? now}) {
    if (booking.isPaused) return;
    final current = now ?? DateTime.now();

    final effectiveCurrent =
        booking.mode == BookingMode.timed &&
            booking.plannedEndAt != null &&
            current.isAfter(booking.plannedEndAt!)
        ? booking.plannedEndAt!
        : current;

    if (effectiveCurrent.isBefore(booking.lastRateSettleAt)) return;

    final hours = PriceUtils.hoursBetween(
      booking.lastRateSettleAt,
      effectiveCurrent,
    );
    if (hours <= 0) return;

    final rate = _rateFor(booking.consoleType, booking.controllers);
    booking.accruedJod = booking.accruedJod + (hours * rate);
    booking.lastRateSettleAt = effectiveCurrent;
  }

  double _bookingCurrentRawTotal(Booking booking, DateTime now) {
    final settled = booking.accruedJod;
    if (booking.isPaused) return settled;

    final effectiveNow =
        booking.mode == BookingMode.timed &&
            booking.plannedEndAt != null &&
            now.isAfter(booking.plannedEndAt!)
        ? booking.plannedEndAt!
        : now;

    final hours = PriceUtils.hoursBetween(
      booking.lastRateSettleAt,
      effectiveNow,
    );
    final rate = _rateFor(booking.consoleType, booking.controllers);
    return settled + (hours * rate);
  }

  double _bookingProjectedRawFromSettled(Booking booking) {
    if (booking.mode == BookingMode.open || booking.plannedEndAt == null) {
      return booking.accruedJod;
    }

    final start = booking.lastRateSettleAt;
    final end = booking.plannedEndAt!;
    if (start.isAfter(end)) return booking.accruedJod;

    final remainingToEnd = PriceUtils.hoursBetween(start, end);
    final rate = _rateFor(booking.consoleType, booking.controllers);
    return booking.accruedJod + (remainingToEnd * rate);
  }

  void toggleBookingPause(String bookingId) {
    final booking = _bookingById(bookingId);
    if (booking == null) return;
    final now = DateTime.now();

    if (booking.isPaused) {
      final pausedFor = now.difference(booking.lastRateSettleAt);
      if (booking.mode == BookingMode.timed && booking.plannedEndAt != null) {
        booking.plannedEndAt = booking.plannedEndAt!.add(pausedFor);
      }
      if (booking.mode == BookingMode.open) {
        booking.startedAt = booking.startedAt.add(pausedFor);
      }
      booking.isPaused = false;
      booking.projectedJodRaw = null;
      booking.lastRateSettleAt = now;
    } else {
      // Freeze internal raw value (non-quarter-rounded) at pause moment.
      booking.accruedJod = _bookingCurrentRawTotal(booking, now);
      booking.lastRateSettleAt = now;
      booking.projectedJodRaw = _bookingProjectedRawFromSettled(booking);
      booking.isPaused = true;
    }

    _runDetached(_upsertBooking(booking), 'toggle booking pause');
    notifyListeners();
  }

  void editBooking({
    required String bookingId,
    required int controllers,
    required int addHours,
  }) {
    final booking = _bookingById(bookingId);
    if (booking == null) return;
    final now = DateTime.now();

    // Lock in the already elapsed time cost using the old rate before any edit.
    _settleAccrued(booking, now: now);

    booking.controllers = controllers;
    if (booking.mode == BookingMode.timed &&
        booking.plannedEndAt != null &&
        addHours > 0) {
      booking.plannedEndAt = booking.plannedEndAt!.add(
        Duration(hours: addHours),
      );
    }

    // If paused, keep pause anchor intact and refresh paused projection.
    // If active, start new rate from now.
    if (booking.isPaused) {
      booking.projectedJodRaw = _bookingProjectedRawFromSettled(booking);
    } else {
      booking.lastRateSettleAt = now;
      booking.projectedJodRaw = null;
    }

    _runDetached(_upsertBooking(booking), 'edit booking');
    notifyListeners();
  }

  double bookingCurrentTotal(Booking booking, DateTime now) {
    return PriceUtils.roundToQuarter(_bookingCurrentRawTotal(booking, now));
  }

  double bookingProjectedTotal(Booking booking, DateTime now) {
    if (booking.isPaused && booking.projectedJodRaw != null) {
      return PriceUtils.roundToQuarter(booking.projectedJodRaw!);
    }

    if (booking.mode == BookingMode.open || booking.plannedEndAt == null) {
      return bookingCurrentTotal(booking, now);
    }

    final start = booking.lastRateSettleAt;
    final end = booking.plannedEndAt!;
    if (start.isAfter(end)) return bookingCurrentTotal(booking, now);

    final projectedRaw = _bookingProjectedRawFromSettled(booking);
    return PriceUtils.roundToQuarter(projectedRaw);
  }

  String bookingStatus(Booking booking, DateTime now) {
    if (booking.mode == BookingMode.open || booking.plannedEndAt == null) {
      return booking.isPaused ? 'موقوف' : 'مفتوح';
    }

    if (booking.isPaused) return 'موقوف';

    final remaining = booking.plannedEndAt!.difference(now);
    if (remaining.isNegative) return 'منتهي';

    final totalSecs = booking.plannedEndAt!
        .difference(booking.startedAt)
        .inSeconds;
    final remainSecs = remaining.inSeconds;
    final ratio = totalSecs == 0 ? 0 : remainSecs / totalSecs;

    if (ratio <= 0.15) return 'قريب الانتهاء';
    return booking.isPaused ? 'موقوف' : 'نشط';
  }

  void completeTimedBookingIfFinished(Booking booking, DateTime now) {
    if (booking.mode != BookingMode.timed || booking.plannedEndAt == null) {
      return;
    }
    if (now.isBefore(booking.plannedEndAt!)) return;

    // Ended timed bookings stay visible until manually deleted.
    // Invoice generation is delete-only via deleteBooking().
    _settleAccrued(booking, now: booking.plannedEndAt);
    _runDetached(
      _upsertBooking(booking, status: 'active'),
      'complete timed booking',
    );
    notifyListeners();
  }

  SalesInvoice? deleteBooking(String bookingId) {
    final booking = _bookingById(bookingId);
    if (booking == null) return null;
    _settleAccrued(booking);
    final now = DateTime.now();
    final total = booking.mode == BookingMode.timed
        ? bookingProjectedTotal(booking, now)
        : bookingCurrentTotal(booking, now);

    final invoice = SalesInvoice(
      id: _uuid.v4(),
      number: _bookingInvoiceCounter++,
      type: 'booking',
      createdAt: DateTime.now(),
      total: total,
      title: 'فاتورة حجز ${booking.deviceId}',
      details:
          'نوع: ${booking.consoleType.name.toUpperCase()} | ايادي: ${booking.controllers}',
    );

    bookingInvoices.add(invoice);
    _runDetached(_insertInvoice(invoice), 'insert booking invoice');
    _runDetached(_upsertBooking(booking, status: 'closed'), 'close booking');
    bookings.removeWhere((b) => b.id == bookingId);
    bookingEndAlerts.removeWhere((a) => a.bookingId == bookingId);
    _notifiedEndedBookingIds.remove(bookingId);
    notifyListeners();
    return invoice;
  }

  void addProduct({
    required String name,
    required double price,
    required int quantity,
  }) {
    products.add(
      Product(
        id: _uuid.v4(),
        name: name,
        price: PriceUtils.roundMoney(price),
        initialQuantity: quantity,
        currentQuantity: quantity,
      ),
    );
    _runDetached(_upsertProduct(products.last), 'add product');
    notifyListeners();
  }

  void updateProduct({
    required String productId,
    required String name,
    required double price,
    required int quantity,
  }) {
    final p = _productById(productId);
    if (p == null) return;
    p.name = name;
    p.price = PriceUtils.roundMoney(price);
    p.initialQuantity = quantity;
    p.currentQuantity = quantity;
    _runDetached(_upsertProduct(p), 'update product');
    notifyListeners();
  }

  void removeProduct(String productId) {
    products.removeWhere((p) => p.id == productId);
    cart.removeWhere((c) => c.productId == productId);

    final client = _client;
    if (client != null) {
      _runDetached(
        _safeDb(() async {
          await client.from('products').delete().eq('id', productId);
        }, 'delete product'),
        'delete product',
      );
      _runDetached(_syncCartToDb(), 'sync cart after product delete');
    }

    notifyListeners();
  }

  void addToCart(Product product) {
    if (product.currentQuantity <= 0) return;

    final idx = cart.indexWhere((c) => c.productId == product.id);
    if (idx == -1) {
      cart.add(
        CartLine(
          productId: product.id,
          name: product.name,
          unitPrice: product.price,
          quantity: 1,
        ),
      );
    } else {
      cart[idx].quantity += 1;
    }

    product.currentQuantity -= 1;
    _runDetached(
      _upsertProduct(product),
      'decrease product stock on addToCart',
    );
    _runDetached(_syncCartToDb(), 'sync cart after addToCart');
    notifyListeners();
  }

  void increaseCart(String productId) {
    final product = _productById(productId);
    if (product == null) return;
    if (product.currentQuantity <= 0) return;

    final line = _cartLineByProductId(productId);
    if (line == null) return;
    line.quantity += 1;
    product.currentQuantity -= 1;
    _runDetached(_upsertProduct(product), 'increase cart upsert product');
    _runDetached(_syncCartToDb(), 'sync cart after increase');
    notifyListeners();
  }

  void decreaseCart(String productId) {
    final line = _cartLineByProductId(productId);
    if (line == null) return;
    final product = _productById(productId);
    if (product == null) return;

    line.quantity -= 1;
    product.currentQuantity += 1;

    if (line.quantity <= 0) {
      cart.removeWhere((c) => c.productId == productId);
    }
    _runDetached(_upsertProduct(product), 'decrease cart upsert product');
    _runDetached(_syncCartToDb(), 'sync cart after decrease');
    notifyListeners();
  }

  double get cartTotal {
    final total = cart.fold<double>(0, (sum, e) => sum + e.total);
    return PriceUtils.roundMoney(total);
  }

  int get cartItemsCount => cart.fold<int>(0, (sum, e) => sum + e.quantity);

  void confirmSale() {
    if (cart.isEmpty) return;

    final details = cart
        .map(
          (e) => '${e.name} x${e.quantity} = ${PriceUtils.formatJod(e.total)}',
        )
        .join(' | ');

    cashierInvoices.add(
      SalesInvoice(
        id: _uuid.v4(),
        number: _cashierInvoiceCounter++,
        type: 'cashier',
        createdAt: DateTime.now(),
        total: cartTotal,
        title: 'فاتورة كاشير',
        details: details,
      ),
    );

    _runDetached(
      _insertInvoice(cashierInvoices.last),
      'insert cashier invoice',
    );
    cart.clear();
    _runDetached(_syncCartToDb(), 'sync cart after confirm sale');
    notifyListeners();
  }

  void deleteInvoice(SalesInvoice invoice) {
    if (invoice.type == 'cashier') {
      cashierInvoices.removeWhere((i) => i.id == invoice.id);
    } else {
      bookingInvoices.removeWhere((i) => i.id == invoice.id);
    }
    deletedInvoices.add(invoice);
    _runDetached(_insertInvoice(invoice, isDeleted: true), 'delete invoice');
    notifyListeners();
  }

  void restoreDeletedInvoice(SalesInvoice invoice) {
    deletedInvoices.removeWhere((i) => i.id == invoice.id);
    if (invoice.type == 'cashier') {
      cashierInvoices.add(invoice);
    } else {
      bookingInvoices.add(invoice);
    }
    _runDetached(_insertInvoice(invoice, isDeleted: false), 'restore invoice');
    notifyListeners();
  }

  void addExpense(String name, double amount) {
    expenses.add(
      ExpenseItem(
        id: _uuid.v4(),
        name: name,
        amount: PriceUtils.roundMoney(amount),
        createdAt: DateTime.now(),
      ),
    );
    final item = expenses.last;
    final client = _client;
    if (client != null) {
      _runDetached(
        _safeDb(() async {
          await client.from('expenses').insert({
            'id': item.id,
            'name': item.name,
            'amount_jod': item.amount,
            'created_at': _toDbTimestamp(item.createdAt),
          });
        }, 'insert expense'),
        'insert expense',
      );
    }
    notifyListeners();
  }

  void removeExpense(String id) {
    expenses.removeWhere((e) => e.id == id);
    final client = _client;
    if (client != null) {
      _runDetached(
        _safeDb(() async {
          await client.from('expenses').delete().eq('id', id);
        }, 'delete expense'),
        'delete expense',
      );
    }
    notifyListeners();
  }

  bool addWithdrawal(String name, double amount) {
    if (withdrawals.length >= _kMaxWithdrawals) return false;
    withdrawals.add(
      WithdrawalItem(
        id: _uuid.v4(),
        name: name,
        amount: PriceUtils.roundMoney(amount),
        createdAt: DateTime.now(),
      ),
    );
    final item = withdrawals.last;
    final client = _client;
    if (client != null) {
      _runDetached(
        _safeDb(() async {
          await client.from('withdrawals').insert({
            'id': item.id,
            'name': item.name,
            'amount_jod': item.amount,
            'created_at': _toDbTimestamp(item.createdAt),
          });
        }, 'insert withdrawal'),
        'insert withdrawal',
      );
    }
    notifyListeners();
    return true;
  }

  void removeWithdrawal(String id) {
    withdrawals.removeWhere((w) => w.id == id);
    final client = _client;
    if (client != null) {
      _runDetached(
        _safeDb(() async {
          await client.from('withdrawals').delete().eq('id', id);
        }, 'delete withdrawal'),
        'delete withdrawal',
      );
    }
    notifyListeners();
  }

  double get cashierRevenue => PriceUtils.roundMoney(
    cashierInvoices.fold<double>(0, (s, e) => s + e.total),
  );

  double get bookingRevenue => PriceUtils.roundMoney(
    bookingInvoices.fold<double>(0, (s, e) => s + e.total),
  );

  double get deletedValue => PriceUtils.roundMoney(
    deletedInvoices.fold<double>(0, (s, e) => s + e.total),
  );

  double get expensesTotal =>
      PriceUtils.roundMoney(expenses.fold<double>(0, (s, e) => s + e.amount));

  double get withdrawalsTotal => PriceUtils.roundMoney(
    withdrawals.fold<double>(0, (s, e) => s + e.amount),
  );

  double get totalRevenue => PriceUtils.roundMoney(
    bookingRevenue + cashierRevenue - expensesTotal - withdrawalsTotal,
  );

  void updateZeroCash(double value) {
    zeroCash = PriceUtils.roundMoney(value);
    _runDetached(_upsertSettings(), 'update zero cash settings');
    notifyListeners();
  }

  void setTheme(AppThemeType theme) {
    currentTheme = theme;
    _runDetached(_upsertSettings(), 'persist theme in settings');
    _runDetached(_saveThemeToLocal(), 'save theme locally');
    notifyListeners();
  }

  void saveSnapshot(String name) {
    snapshots.add(
      ReportSnapshot(
        id: _uuid.v4(),
        name: name,
        savedAt: DateTime.now(),
        payload: {
          'totalRevenue': totalRevenue,
          'bookingRevenue': bookingRevenue,
          'cashierRevenue': cashierRevenue,
          'deletedValue': deletedValue,
          'expensesTotal': expensesTotal,
          'withdrawalsTotal': withdrawalsTotal,
          'zeroCash': zeroCash,
          'cashierCount': cashierInvoices.length,
          'bookingCount': bookingInvoices.length,
          'cashierInvoices': cashierInvoices
              .map(
                (i) => {
                  'id': i.id,
                  'number': i.number,
                  'type': i.type,
                  'createdAt': _toDbTimestamp(i.createdAt),
                  'total': i.total,
                  'title': i.title,
                  'details': i.details,
                },
              )
              .toList(),
          'bookingInvoices': bookingInvoices
              .map(
                (i) => {
                  'id': i.id,
                  'number': i.number,
                  'type': i.type,
                  'createdAt': _toDbTimestamp(i.createdAt),
                  'total': i.total,
                  'title': i.title,
                  'details': i.details,
                },
              )
              .toList(),
          'deletedInvoices': deletedInvoices
              .map(
                (i) => {
                  'id': i.id,
                  'number': i.number,
                  'type': i.type,
                  'createdAt': _toDbTimestamp(i.createdAt),
                  'total': i.total,
                  'title': i.title,
                  'details': i.details,
                },
              )
              .toList(),
          'expenses': expenses
              .map(
                (e) => {
                  'id': e.id,
                  'name': e.name,
                  'amount': e.amount,
                  'createdAt': _toDbTimestamp(e.createdAt),
                },
              )
              .toList(),
          'withdrawals': withdrawals
              .map(
                (w) => {
                  'id': w.id,
                  'name': w.name,
                  'amount': w.amount,
                  'createdAt': _toDbTimestamp(w.createdAt),
                },
              )
              .toList(),
        },
      ),
    );
    final snap = snapshots.last;
    final client = _client;
    if (client != null) {
      _runDetached(
        _safeDb(() async {
          await client.from('report_snapshots').upsert({
            'id': snap.id,
            'name': snap.name,
            'saved_at': _toDbTimestamp(snap.savedAt),
            'payload': snap.payload,
          });
        }, 'upsert snapshot'),
        'upsert snapshot',
      );
    }
    notifyListeners();
  }

  void deleteSnapshot(String id) {
    snapshots.removeWhere((s) => s.id == id);
    final client = _client;
    if (client != null) {
      _runDetached(
        _safeDb(() async {
          await client.from('report_snapshots').delete().eq('id', id);
        }, 'delete snapshot'),
        'delete snapshot',
      );
    }
    notifyListeners();
  }

  void clearReportsData() {
    cashierInvoices.clear();
    bookingInvoices.clear();
    _cashierInvoiceCounter = 1;
    _bookingInvoiceCounter = 1;
    deletedInvoices.clear();
    expenses.clear();
    withdrawals.clear();
    snapshots.clear();
    zeroCash = 0;
    _runDetached(_upsertSettings(), 'clear reports settings sync');
    final client = _client;
    if (client != null) {
      _runDetached(
        _safeDb(() async {
          await client.from('invoices').delete().gt('invoice_no', 0);
        }, 'clear invoices'),
        'clear invoices',
      );
      _runDetached(
        _safeDb(() async {
          await client
              .from('expenses')
              .delete()
              .gt('created_at', '1900-01-01T00:00:00Z');
        }, 'clear expenses'),
        'clear expenses',
      );
      _runDetached(
        _safeDb(() async {
          await client
              .from('withdrawals')
              .delete()
              .gt('created_at', '1900-01-01T00:00:00Z');
        }, 'clear withdrawals'),
        'clear withdrawals',
      );
      _runDetached(
        _safeDb(() async {
          await client
              .from('report_snapshots')
              .delete()
              .gt('saved_at', '1900-01-01T00:00:00Z');
        }, 'clear snapshots'),
        'clear snapshots',
      );
    }
    notifyListeners();
  }
}
