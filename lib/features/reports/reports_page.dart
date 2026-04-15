import 'package:challenger/core/models/app_models.dart';
import 'package:challenger/core/utils/datetime_utils.dart';
import 'package:challenger/core/utils/diagnostic_messages.dart';
import 'package:challenger/core/utils/price_utils.dart';
import 'package:challenger/core/utils/value_parsers.dart';
import 'package:challenger/state/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<bool> _requestAdminPassword(BuildContext context, WidgetRef ref) async {
  final store = ref.read(appStoreProvider);
  var password = '';
  var obscure = true;
  var checking = false;

  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (_, setLocal) => AlertDialog(
        title: const Text('ادخل كلمة السر'),
        content: TextField(
          obscureText: obscure,
          onChanged: (v) => password = v,
          decoration: InputDecoration(
            labelText: 'كلمة السر',
            suffixIcon: IconButton(
              onPressed: () => setLocal(() => obscure = !obscure),
              icon: Icon(
                obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('الغاء'),
          ),
          FilledButton(
            onPressed: checking
                ? null
                : () async {
                    try {
                      setLocal(() => checking = true);
                      final check = await store.validateAdminPassword(password);
                      if (!dialogCtx.mounted || !context.mounted) return;

                      if (check != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(diagnosticMessageAr(check))),
                        );
                        return;
                      }

                      Navigator.pop(dialogCtx, true);
                    } catch (_) {
                      if (!dialogCtx.mounted || !context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('حدث خطأ اثناء التحقق من كلمة السر.'),
                        ),
                      );
                    } finally {
                      if (dialogCtx.mounted) {
                        setLocal(() => checking = false);
                      }
                    }
                  },
            child: Text(checking ? 'جار التحقق...' : 'دخول'),
          ),
        ],
      ),
    ),
  );

  return result ?? false;
}

class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('تقرير المبيعات'),
        actions: [
          IconButton(
            onPressed: () => _clearAll(context, ref),
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'حذف الكل',
          ),
          IconButton(
            onPressed: () => _saveSnapshot(context, ref),
            icon: const Icon(Icons.save_outlined),
            tooltip: 'حفظ',
          ),
          IconButton(
            onPressed: () => _openHistory(context, ref),
            icon: const Icon(Icons.history),
            tooltip: 'السجل',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _TopCards(),
          const SizedBox(height: 12),
          _InvoiceSection(
            title: 'فواتير الكاشير',
            invoices: store.cashierInvoices,
            total: store.cashierRevenue,
            onDelete: (i) async {
              final ok = await _requestAdminPassword(context, ref);
              if (!context.mounted || !ok) return;
              ref.read(appStoreProvider).deleteInvoice(i);
            },
          ),
          const SizedBox(height: 8),
          _InvoiceSection(
            title: 'فواتير الحجز',
            invoices: store.bookingInvoices,
            total: store.bookingRevenue,
            onDelete: (i) async {
              final ok = await _requestAdminPassword(context, ref);
              if (!context.mounted || !ok) return;
              ref.read(appStoreProvider).deleteInvoice(i);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
    final allowed = await _requestAdminPassword(context, ref);
    if (!context.mounted || !allowed) return;

    final ok =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('تأكيد الحذف'),
            content: const Text('سيتم حذف بيانات صفحة التقرير بالكامل.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('الغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('حذف'),
              ),
            ],
          ),
        ) ??
        false;

    if (ok) {
      ref.read(appStoreProvider).clearReportsData();
    }
  }

  Future<void> _saveSnapshot(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حفظ تقرير'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'اسم الحفظ'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('الغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) return;
              ref.read(appStoreProvider).saveSnapshot(ctrl.text.trim());
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _openHistory(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (context, r, _) {
          final snapshots = r
              .watch(appStoreProvider)
              .snapshots
              .reversed
              .toList();
          return AlertDialog(
            title: const Text('سجل التقارير المحفوظة'),
            content: SizedBox(
              width: 520,
              child: snapshots.isEmpty
                  ? const Center(child: Text('لا يوجد سجلات محفوظة'))
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: snapshots.length,
                      itemBuilder: (_, i) {
                        final s = snapshots[i];
                        return ListTile(
                          title: Text(s.name),
                          subtitle: Text(
                            'تاريخ الحفظ: ${DateTimeUtils.formatDateTime12(s.savedAt)}',
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            _openSnapshotPreview(context, s);
                          },
                          trailing: IconButton(
                            onPressed: () async {
                              final ok = await _requestAdminPassword(
                                context,
                                ref,
                              );
                              if (!context.mounted || !ok) return;
                              r.read(appStoreProvider).deleteSnapshot(s.id);
                            },
                            icon: const Icon(Icons.delete_outline),
                          ),
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('اغلاق'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openSnapshotPreview(BuildContext context, ReportSnapshot s) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => _SnapshotReportPage(snapshot: s)));
  }
}

class _SnapshotReportPage extends ConsumerStatefulWidget {
  const _SnapshotReportPage({required this.snapshot});

  final ReportSnapshot snapshot;

  @override
  ConsumerState<_SnapshotReportPage> createState() =>
      _SnapshotReportPageState();
}

class _SnapshotReportPageState extends ConsumerState<_SnapshotReportPage> {
  final List<SalesInvoice> _cashierInvoices = [];
  final List<SalesInvoice> _bookingInvoices = [];
  final List<SalesInvoice> _deletedInvoices = [];
  final List<ExpenseItem> _expenses = [];
  final List<WithdrawalItem> _withdrawals = [];
  double _zeroCash = 0;

  @override
  void initState() {
    super.initState();
    _hydrateFromSnapshot();
  }

  double _asDouble(dynamic value) {
    return parseDouble(value);
  }

  int _asInt(dynamic value) {
    return parseInt(value);
  }

  DateTime _asDate(dynamic value) {
    return parseDateTimeLocal(value, fallback: widget.snapshot.savedAt);
  }

  List<Map<String, dynamic>> _asMapList(String key) {
    final value = widget.snapshot.payload[key];
    if (value is! List) return const [];
    return value
        .map((e) => Map<String, dynamic>.from((e as Map?) ?? const {}))
        .toList();
  }

  SalesInvoice _toInvoice(Map<String, dynamic> row, {required int index}) {
    return SalesInvoice(
      id: (row['id']?.toString().isNotEmpty ?? false)
          ? row['id'].toString()
          : 'archived-$index-${widget.snapshot.id}',
      number: _asInt(row['number']),
      type: row['type']?.toString() ?? 'booking',
      createdAt: _asDate(row['createdAt']),
      total: _asDouble(row['total']),
      title: row['title']?.toString() ?? '',
      details: row['details']?.toString() ?? '',
    );
  }

  void _hydrateFromSnapshot() {
    final cashierRows = _asMapList('cashierInvoices');
    final bookingRows = _asMapList('bookingInvoices');
    final deletedRows = _asMapList('deletedInvoices');
    final expensesRows = _asMapList('expenses');
    final withdrawalsRows = _asMapList('withdrawals');

    if (cashierRows.isNotEmpty ||
        bookingRows.isNotEmpty ||
        deletedRows.isNotEmpty) {
      _cashierInvoices.addAll(
        List.generate(
          cashierRows.length,
          (i) => _toInvoice(cashierRows[i], index: i),
        ),
      );
      _bookingInvoices.addAll(
        List.generate(
          bookingRows.length,
          (i) => _toInvoice(bookingRows[i], index: i + 2000),
        ),
      );
      _deletedInvoices.addAll(
        List.generate(
          deletedRows.length,
          (i) => _toInvoice(deletedRows[i], index: i + 4000),
        ),
      );
    }

    _expenses.addAll(
      List.generate(expensesRows.length, (i) {
        final e = expensesRows[i];
        return ExpenseItem(
          id: (e['id']?.toString().isNotEmpty ?? false)
              ? e['id'].toString()
              : 'expense-$i-${widget.snapshot.id}',
          name: e['name']?.toString() ?? '',
          amount: _asDouble(e['amount']),
          createdAt: _asDate(e['createdAt']),
        );
      }),
    );

    _withdrawals.addAll(
      List.generate(withdrawalsRows.length, (i) {
        final w = withdrawalsRows[i];
        return WithdrawalItem(
          id: (w['id']?.toString().isNotEmpty ?? false)
              ? w['id'].toString()
              : 'withdrawal-$i-${widget.snapshot.id}',
          name: w['name']?.toString() ?? '',
          amount: _asDouble(w['amount']),
          createdAt: _asDate(w['createdAt']),
        );
      }),
    );

    _zeroCash = _asDouble(widget.snapshot.payload['zeroCash']);
  }

  double get _cashierRevenue => PriceUtils.roundMoney(
    _cashierInvoices.fold<double>(0, (s, e) => s + e.total),
  );
  double get _bookingRevenue => PriceUtils.roundMoney(
    _bookingInvoices.fold<double>(0, (s, e) => s + e.total),
  );
  double get _deletedValue => PriceUtils.roundMoney(
    _deletedInvoices.fold<double>(0, (s, e) => s + e.total),
  );
  double get _expensesTotal =>
      PriceUtils.roundMoney(_expenses.fold<double>(0, (s, e) => s + e.amount));
  double get _withdrawalsTotal => PriceUtils.roundMoney(
    _withdrawals.fold<double>(0, (s, e) => s + e.amount),
  );
  double get _totalRevenue => PriceUtils.roundMoney(
    _bookingRevenue + _cashierRevenue - _expensesTotal - _withdrawalsTotal,
  );

  void _deleteInvoice(SalesInvoice invoice) {
    setState(() {
      if (invoice.type == 'cashier') {
        _cashierInvoices.removeWhere((i) => i.id == invoice.id);
      } else {
        _bookingInvoices.removeWhere((i) => i.id == invoice.id);
      }
      _deletedInvoices.add(invoice);
    });
  }

  Future<void> _openDeletedReadOnlyDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('المحذوفات'),
        content: SizedBox(
          width: 540,
          child: _deletedInvoices.isEmpty
              ? const Center(child: Text('لا يوجد فواتير محذوفة'))
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: _deletedInvoices.length,
                  itemBuilder: (_, i) {
                    final d = _deletedInvoices[i];
                    return ListTile(
                      title: Text('${d.type} #${d.number}'),
                      subtitle: Text(
                        '${PriceUtils.formatJod(d.total)} | ${d.details}\n${DateTimeUtils.formatDateTime12(d.createdAt)}',
                      ),
                      isThreeLine: true,
                    );
                  },
                ),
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

  Future<void> _openExpensesReadOnlyDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('المصاريف'),
        content: SizedBox(
          width: 520,
          child: _expenses.isEmpty
              ? const Center(child: Text('لا يوجد مصاريف'))
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: _expenses.length,
                  itemBuilder: (_, i) {
                    final e = _expenses[i];
                    return ListTile(
                      title: Text(e.name),
                      subtitle: Text(
                        '${PriceUtils.formatJod(e.amount)} | ${DateTimeUtils.formatDateTime12(e.createdAt)}',
                      ),
                    );
                  },
                ),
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

  Future<void> _openWithdrawalsReadOnlyDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('السحوبات'),
        content: SizedBox(
          width: 520,
          child: _withdrawals.isEmpty
              ? const Center(child: Text('لا يوجد سحوبات'))
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: _withdrawals.length,
                  itemBuilder: (_, i) {
                    final w = _withdrawals[i];
                    return ListTile(
                      title: Text(w.name),
                      subtitle: Text(
                        '${PriceUtils.formatJod(w.amount)} | ${DateTimeUtils.formatDateTime12(w.createdAt)}',
                      ),
                    );
                  },
                ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('تقرير محفوظ: ${widget.snapshot.name}')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text(
            'تاريخ الحفظ: ${DateTimeUtils.formatDateTime12(widget.snapshot.savedAt)}',
            textAlign: TextAlign.right,
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (_, c) {
              final cross = c.maxWidth > 1000
                  ? 5
                  : c.maxWidth > 650
                  ? 3
                  : 1;
              return GridView.count(
                crossAxisCount: cross,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1.65,
                physics: const NeverScrollableScrollPhysics(),
                shrinkWrap: true,
                children: [
                  _StatCard(
                    title: 'اجمالي الايرادات',
                    value: PriceUtils.formatJod(_totalRevenue),
                    onTap: null,
                  ),
                  _StatCard(
                    title: 'المحذوفات',
                    value: PriceUtils.formatJod(_deletedValue),
                    onTap: () => _openDeletedReadOnlyDialog(context),
                  ),
                  _StatCard(
                    title: 'المصاريف',
                    value: PriceUtils.formatJod(_expensesTotal),
                    onTap: () => _openExpensesReadOnlyDialog(context),
                  ),
                  _StatCard(
                    title: 'السحوبات',
                    value: 'ادخال سحوبات',
                    onTap: () async {
                      final ok = await _requestAdminPassword(context, ref);
                      if (!context.mounted || !ok) return;
                      await _openWithdrawalsReadOnlyDialog(context);
                    },
                  ),
                  _StatCard(
                    title: 'صفر الكاش',
                    value: PriceUtils.formatJod(_zeroCash),
                    onTap: null,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          _InvoiceSection(
            title: 'فواتير الكاشير',
            invoices: _cashierInvoices,
            total: _cashierRevenue,
            onDelete: _deleteInvoice,
            readOnly: true,
          ),
          const SizedBox(height: 8),
          _InvoiceSection(
            title: 'فواتير الحجز',
            invoices: _bookingInvoices,
            total: _bookingRevenue,
            onDelete: _deleteInvoice,
            readOnly: true,
          ),
        ],
      ),
    );
  }
}

class _TopCards extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);

    return LayoutBuilder(
      builder: (_, c) {
        final cross = c.maxWidth > 1000
            ? 5
            : c.maxWidth > 650
            ? 3
            : 1;
        return GridView.count(
          crossAxisCount: cross,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.65,
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          children: [
            _StatCard(
              title: 'اجمالي الايرادات',
              value: PriceUtils.formatJod(store.totalRevenue),
              onTap: null,
            ),
            _StatCard(
              title: 'المحذوفات',
              value: PriceUtils.formatJod(store.deletedValue),
              onTap: () => _openDeletedDialog(context, ref),
            ),
            _StatCard(
              title: 'المصاريف',
              value: PriceUtils.formatJod(store.expensesTotal),
              onTap: () => _openExpensesDialog(context, ref),
            ),
            _StatCard(
              title: 'السحوبات',
              value: 'ادخال سحوبات',
              onTap: () async {
                final ok = await _requestAdminPassword(context, ref);
                if (!context.mounted || !ok) return;
                await _openWithdrawalsDialog(context, ref);
              },
            ),
            _StatCard(
              title: 'صفر الكاش',
              value: PriceUtils.formatJod(store.zeroCash),
              onTap: () => _openZeroCashDialog(context, ref),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openDeletedDialog(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (_, r, __) {
          final deleted = r.watch(appStoreProvider).deletedInvoices;
          return AlertDialog(
            title: const Text('المحذوفات'),
            content: SizedBox(
              width: 540,
              child: deleted.isEmpty
                  ? const Center(child: Text('لا يوجد فواتير محذوفة'))
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: deleted.length,
                      itemBuilder: (_, i) {
                        final d = deleted[i];
                        return ListTile(
                          title: Text('${d.type} #${d.number}'),
                          subtitle: Text(
                            '${PriceUtils.formatJod(d.total)} | ${d.details}',
                          ),
                          trailing: FilledButton.tonal(
                            onPressed: () async {
                              final ok = await _requestAdminPassword(
                                context,
                                ref,
                              );
                              if (!context.mounted || !ok) return;
                              r.read(appStoreProvider).restoreDeletedInvoice(d);
                            },
                            child: const Text('ارجاع'),
                          ),
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('اغلاق'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openExpensesDialog(BuildContext context, WidgetRef ref) async {
    Future<void> openAddExpense() async {
      final nameCtrl = TextEditingController();
      final amountCtrl = TextEditingController();

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('اضافة مصروف'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'اسم المصروف'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'القيمة'),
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
                final name = nameCtrl.text.trim();
                final amount = double.tryParse(amountCtrl.text) ?? 0;
                if (name.isEmpty || amount <= 0) return;
                ref.read(appStoreProvider).addExpense(name, amount);
                Navigator.pop(ctx);
              },
              child: const Text('اضافة'),
            ),
          ],
        ),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (_, r, __) {
          final items = r.watch(appStoreProvider).expenses;
          return AlertDialog(
            title: const Text('المصاريف'),
            content: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: openAddExpense,
                      icon: const Icon(Icons.add),
                      label: const Text('اضافة'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: items.isEmpty
                        ? const Center(child: Text('لا يوجد مصاريف'))
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: items.length,
                            itemBuilder: (_, i) {
                              final e = items[i];
                              return ListTile(
                                title: Text(e.name),
                                subtitle: Text(
                                  '${PriceUtils.formatJod(e.amount)} | ${DateTimeUtils.formatDateTime12(e.createdAt)}',
                                ),
                                trailing: IconButton(
                                  onPressed: () async {
                                    final ok = await _requestAdminPassword(
                                      context,
                                      ref,
                                    );
                                    if (!context.mounted || !ok) return;
                                    r
                                        .read(appStoreProvider)
                                        .removeExpense(e.id);
                                  },
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('اغلاق'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openWithdrawalsDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    Future<void> openAddWithdrawal() async {
      final allowed = await _requestAdminPassword(context, ref);
      if (!context.mounted || !allowed) return;

      final nameCtrl = TextEditingController();
      final amountCtrl = TextEditingController();

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('اضافة سحب'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'اسم السحب'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'قيمة السحب'),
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
                final name = nameCtrl.text.trim();
                final amount = double.tryParse(amountCtrl.text) ?? 0;
                if (name.isEmpty || amount <= 0) return;
                final ok = ref
                    .read(appStoreProvider)
                    .addWithdrawal(name, amount);
                Navigator.pop(ctx);
                if (!ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'يسمح بسحبين فقط. احذف احدهما لاضافة جديد.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('اضافة'),
            ),
          ],
        ),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (_, r, __) {
          final items = r.watch(appStoreProvider).withdrawals;
          return AlertDialog(
            title: const Text('السحوبات (حد اقصى 2)'),
            content: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: items.length >= 2 ? null : openAddWithdrawal,
                      icon: const Icon(Icons.add),
                      label: const Text('اضافة سحب'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: items.isEmpty
                        ? const Center(child: Text('لا يوجد سحوبات'))
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: items.length,
                            itemBuilder: (_, i) {
                              final w = items[i];
                              return ListTile(
                                title: Text(w.name),
                                subtitle: Text(
                                  '${PriceUtils.formatJod(w.amount)} | ${DateTimeUtils.formatDateTime12(w.createdAt)}',
                                ),
                                trailing: IconButton(
                                  onPressed: () => r
                                      .read(appStoreProvider)
                                      .removeWithdrawal(w.id),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('اغلاق'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openZeroCashDialog(BuildContext context, WidgetRef ref) async {
    final store = ref.read(appStoreProvider);
    final ctrl = TextEditingController(text: store.zeroCash.toString());

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('قيمة صفر الكاش'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'القيمة'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('الغاء'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(ctrl.text) ?? store.zeroCash;
              ref.read(appStoreProvider).updateZeroCash(value);
              Navigator.pop(ctx);
            },
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
  }
}

class _InvoiceSection extends StatelessWidget {
  const _InvoiceSection({
    required this.title,
    required this.invoices,
    required this.total,
    required this.onDelete,
    this.readOnly = false,
  });

  final String title;
  final List<SalesInvoice> invoices;
  final double total;
  final ValueChanged<SalesInvoice> onDelete;
  final bool readOnly;

  String _rtlTotal(double value) {
    return '${value.toStringAsFixed(2)} JOD';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: Text(
          '$title | العدد: ${invoices.length} | المجموع: ${_rtlTotal(total)}',
          textDirection: TextDirection.rtl,
        ),
        children: [
          if (invoices.isEmpty) const ListTile(title: Text('لا يوجد فواتير')),
          for (final invoice in invoices.reversed)
            ListTile(
              title: Text(
                '#${invoice.number} - ${PriceUtils.formatJod(invoice.total)}',
              ),
              subtitle: Text(
                '${invoice.details}\n${DateTimeUtils.formatDateTime12(invoice.createdAt)}',
              ),
              trailing: readOnly
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => onDelete(invoice),
                    ),
              isThreeLine: true,
            ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.onTap,
  });

  final String title;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const Spacer(),
          Text(value, style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
    );

    return Card(
      child: onTap == null
          ? child
          : InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: child,
            ),
    );
  }
}
