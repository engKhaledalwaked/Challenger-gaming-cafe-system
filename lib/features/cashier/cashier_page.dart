import 'package:challenger/core/models/app_models.dart';
import 'package:challenger/core/theme/app_theme.dart';
import 'package:challenger/core/utils/price_utils.dart';
import 'package:challenger/state/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CashierPage extends ConsumerStatefulWidget {
  const CashierPage({super.key});

  @override
  ConsumerState<CashierPage> createState() => _CashierPageState();
}

class _CashierPageState extends ConsumerState<CashierPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(appStoreProvider);
    final products = store.products
        .where((p) => p.name.toLowerCase().contains(_search.toLowerCase()))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('الكاشير'),
        actions: [
          IconButton(
            onPressed: () => _openProductDialog(context, ref),
            icon: const Icon(Icons.add_box_outlined),
            tooltip: 'اضافة منتج',
          ),
          IconButton(
            onPressed: () => _openEditPicker(context, ref),
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'تعديل منتج',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (_, constraints) {
            final isWide = constraints.maxWidth > 930;
            final productsPane = _ProductsPane(
              search: _search,
              onSearch: (v) => setState(() => _search = v),
              products: products,
            );
            const cartPane = _CartPane();

            if (isWide) {
              return Row(
                children: [
                  Expanded(flex: 3, child: productsPane),
                  const SizedBox(width: 12),
                  const Expanded(flex: 2, child: cartPane),
                ],
              );
            }

            return Column(
              children: [
                Expanded(flex: 3, child: productsPane),
                const SizedBox(height: 12),
                const Expanded(flex: 2, child: cartPane),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openProductDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('اضافة منتج'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'اسم المنتج'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: priceCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'السعر'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'الكمية'),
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
              final price = double.tryParse(priceCtrl.text) ?? 0;
              final qty = int.tryParse(qtyCtrl.text) ?? 0;
              if (name.isEmpty || price <= 0 || qty <= 0) return;

              ref
                  .read(appStoreProvider)
                  .addProduct(name: name, price: price, quantity: qty);
              Navigator.pop(ctx);
            },
            child: const Text('اضافة'),
          ),
        ],
      ),
    );
  }

  Future<void> _openEditPicker(BuildContext context, WidgetRef ref) async {
    final store = ref.read(appStoreProvider);
    String query = '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setLocal) {
          final visible = store.products
              .where((p) => p.name.toLowerCase().contains(query.toLowerCase()))
              .toList();

          return AlertDialog(
            title: const Text('تعديل المنتجات'),
            content: SizedBox(
              width: 450,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'بحث',
                    ),
                    onChanged: (v) => setLocal(() => query = v),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: visible.length,
                      itemBuilder: (_, i) {
                        final p = visible[i];
                        return ListTile(
                          title: Text(p.name),
                          subtitle: Text(
                            '${PriceUtils.formatJod(p.price)} | الكمية ${p.currentQuantity}',
                          ),
                          trailing: IconButton(
                            tooltip: 'حذف المنتج',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            onPressed: () async {
                              final shouldDelete = await showDialog<bool>(
                                context: ctx,
                                builder: (confirmCtx) => AlertDialog(
                                  title: const Text('حذف منتج'),
                                  content: Text('هل تريد حذف ${p.name}؟'),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(confirmCtx, false),
                                      child: const Text('الغاء'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(confirmCtx, true),
                                      child: const Text('حذف'),
                                    ),
                                  ],
                                ),
                              );

                              if (shouldDelete == true) {
                                ref.read(appStoreProvider).removeProduct(p.id);
                                setLocal(() {});
                              }
                            },
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            _openSingleEditDialog(context, ref, p);
                          },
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

  Future<void> _openSingleEditDialog(
    BuildContext context,
    WidgetRef ref,
    Product p,
  ) async {
    final nameCtrl = TextEditingController(text: p.name);
    final priceCtrl = TextEditingController(text: p.price.toString());
    final qtyCtrl = TextEditingController(text: p.currentQuantity.toString());

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل منتج'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'اسم المنتج'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: priceCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'السعر'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'الكمية الحالية'),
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
              final price = double.tryParse(priceCtrl.text) ?? p.price;
              final qty = int.tryParse(qtyCtrl.text) ?? p.currentQuantity;
              ref
                  .read(appStoreProvider)
                  .updateProduct(
                    productId: p.id,
                    name: name,
                    price: price,
                    quantity: qty,
                  );
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}

class _ProductsPane extends ConsumerWidget {
  const _ProductsPane({
    required this.search,
    required this.onSearch,
    required this.products,
  });

  final String search;
  final ValueChanged<String> onSearch;
  final List<Product> products;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusColors = Theme.of(context).extension<AppStatusColors>();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('المنتجات', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            TextField(
              onChanged: onSearch,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'ابحث عن منتج',
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                itemCount: products.length,
                itemBuilder: (_, i) {
                  final p = products[i];
                  final ratio = p.initialQuantity == 0
                      ? 0.0
                      : p.currentQuantity / p.initialQuantity;
                  Color bar = statusColors?.normal ?? Colors.teal;
                  Color border = Colors.transparent;
                  Color background = Theme.of(context).cardColor;
                  Color titleTextColor = Theme.of(
                    context,
                  ).colorScheme.onSurface;
                  Color infoTextColor = Theme.of(
                    context,
                  ).colorScheme.onSurfaceVariant;
                  Color remainingTextColor = Theme.of(
                    context,
                  ).colorScheme.onSurfaceVariant;

                  final isOutOfStock = p.currentQuantity <= 0;
                  final isLowStock = !isOutOfStock && ratio <= 0.25;

                  if (isOutOfStock) {
                    bar = statusColors?.danger ?? Colors.red;
                  } else if (isLowStock) {
                    bar = statusColors?.warning ?? Colors.amber;
                  }

                  if (isOutOfStock) {
                    border = (statusColors?.danger ?? Colors.red).withValues(
                      alpha: 0.9,
                    );
                    background = (statusColors?.danger ?? Colors.red)
                        .withValues(alpha: 0.12);
                    titleTextColor = statusColors?.danger ?? Colors.red;
                    infoTextColor = statusColors?.danger ?? Colors.red;
                    remainingTextColor = statusColors?.danger ?? Colors.red;
                  } else if (isLowStock) {
                    border = (statusColors?.warning ?? Colors.amber).withValues(
                      alpha: 0.95,
                    );
                    background = (statusColors?.warning ?? Colors.amber)
                        .withValues(alpha: 0.15);
                    infoTextColor = Colors.orange.shade800;
                    remainingTextColor = Colors.orange.shade800;
                  }

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: background,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: border, width: 1.4),
                    ),
                    child: ListTile(
                      onTap: p.currentQuantity <= 0
                          ? null
                          : () => ref.read(appStoreProvider).addToCart(p),
                      title: Text(
                        p.name,
                        style: TextStyle(color: titleTextColor),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            PriceUtils.formatJod(p.price),
                            style: TextStyle(color: infoTextColor),
                          ),
                          Text(
                            'المتبقي ${p.currentQuantity} من ${p.initialQuantity}',
                            style: TextStyle(color: remainingTextColor),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Theme.of(context).dividerColor,
                                width: 1,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: LinearProgressIndicator(
                                minHeight: 8,
                                value: ratio.clamp(0.0, 1.0),
                                valueColor: AlwaysStoppedAnimation(bar),
                                backgroundColor: Colors.transparent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartPane extends ConsumerWidget {
  const _CartPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('السلة', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Expanded(
              child: store.cart.isEmpty
                  ? const Center(child: Text('لا يوجد عناصر في السلة'))
                  : ListView.builder(
                      itemCount: store.cart.length,
                      itemBuilder: (_, i) {
                        final line = store.cart[i];
                        return ListTile(
                          title: Text(line.name),
                          subtitle: Text(
                            '${PriceUtils.formatJod(line.unitPrice)} x ${line.quantity} = ${PriceUtils.formatJod(line.total)}',
                          ),
                          trailing: SizedBox(
                            width: 112,
                            child: Row(
                              children: [
                                IconButton(
                                  onPressed: () => ref
                                      .read(appStoreProvider)
                                      .decreaseCart(line.productId),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                Text('${line.quantity}'),
                                IconButton(
                                  onPressed: () => ref
                                      .read(appStoreProvider)
                                      .increaseCart(line.productId),
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const Divider(),
            Text('عدد العناصر: ${store.cartItemsCount}'),
            Text('الاجمالي: ${PriceUtils.formatJod(store.cartTotal)}'),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: store.cart.isEmpty
                    ? null
                    : () {
                        ref.read(appStoreProvider).confirmSale();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('تم تأكيد البيع وانشاء الفاتورة'),
                          ),
                        );
                      },
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('تأكيد البيع'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
