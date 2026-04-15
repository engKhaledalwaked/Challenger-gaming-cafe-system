import 'package:challenger/core/models/app_models.dart';
import 'package:challenger/core/theme/app_theme.dart';
import 'package:challenger/core/utils/diagnostic_messages.dart';
import 'package:challenger/state/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTheme = ref.watch(
      appStoreProvider.select((s) => s.currentTheme),
    );
    final ps4HourlyPrice = ref.watch(
      appStoreProvider.select((s) => s.ps4HourlyPrice),
    );
    final ps5HourlyPrice = ref.watch(
      appStoreProvider.select((s) => s.ps5HourlyPrice),
    );
    final devicesCount = ref.watch(
      appStoreProvider.select((s) => s.devices.length),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('الاعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('الثيم'),
              subtitle: Text(
                currentTheme == AppThemeType.gaming
                    ? 'ثيم الجيمنج (Neon/Cyberpunk)'
                    : 'الثيم العادي',
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () async {
                await _openThemeDialog(context, ref);
              },
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              title: const Text('سعر الساعة لحجز الاجهزة'),
              subtitle: Text(
                'PS5: ${ps5HourlyPrice.toStringAsFixed(2)} JOD | PS4: ${ps4HourlyPrice.toStringAsFixed(2)} JOD',
              ),
              trailing: const Icon(Icons.edit),
              onTap: () async {
                final ok = await _requestPassword(context, ref);
                if (!context.mounted || !ok) return;
                await _openPriceDialog(context, ref);
              },
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              title: const Text('اعداد الاجهزة وانواعها'),
              subtitle: Text('عدد الاجهزة: $devicesCount'),
              trailing: const Icon(Icons.tune),
              onTap: () async {
                final ok = await _requestPassword(context, ref);
                if (!context.mounted || !ok) return;
                await _openDevicesDialog(context, ref);
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _requestPassword(BuildContext context, WidgetRef ref) async {
    final store = ref.read(appStoreProvider);
    final passwordCtrl = TextEditingController();
    var obscure = true;
    var checking = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (_, setLocal) => AlertDialog(
          title: const Text('ادخل كلمة السر'),
          content: TextField(
            controller: passwordCtrl,
            obscureText: obscure,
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
                        final check = await store.validateAdminPassword(
                          passwordCtrl.text,
                        );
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

  Future<void> _openThemeDialog(BuildContext context, WidgetRef ref) async {
    final store = ref.read(appStoreProvider);

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('اختر الثيم'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ThemeOption(
              title: 'الثيم العادي',
              description: 'ثيم بسيط ونظيف',
              isSelected: store.currentTheme == AppThemeType.standard,
              colors: [const Color(0xFF4DB6AC), const Color(0xFF8BC34A)],
              onTap: () {
                ref.read(appStoreProvider).setTheme(AppThemeType.standard);
                Navigator.pop(dialogCtx);
              },
            ),
            const SizedBox(height: 12),
            _ThemeOption(
              title: 'ثيم الجيمنج',
              description: 'ثيم Neon/Cyberpunk للاعبين',
              isSelected: store.currentTheme == AppThemeType.gaming,
              colors: const [Color(0xFF00F5FF), Color(0xFFFF00FF)],
              onTap: () {
                ref.read(appStoreProvider).setTheme(AppThemeType.gaming);
                Navigator.pop(dialogCtx);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('الغاء'),
          ),
        ],
      ),
    );
  }

  Future<void> _openPriceDialog(BuildContext context, WidgetRef ref) async {
    final store = ref.read(appStoreProvider);

    final loadError = await store.refreshSettingsFromDatabase();
    if (!context.mounted) return;
    if (loadError != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(diagnosticMessageAr(loadError))));
      return;
    }

    final ps5Ctrl = TextEditingController(
      text: store.ps5HourlyPrice.toString(),
    );
    final ps4Ctrl = TextEditingController(
      text: store.ps4HourlyPrice.toString(),
    );

    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('تعديل سعر الساعة لحجز الاجهزة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ps5Ctrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'سعر PS5'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: ps4Ctrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'سعر PS4'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('الغاء'),
          ),
          FilledButton(
            onPressed: () async {
              final ps5 = double.tryParse(ps5Ctrl.text) ?? store.ps5HourlyPrice;
              final ps4 = double.tryParse(ps4Ctrl.text) ?? store.ps4HourlyPrice;

              final saveError = await ref
                  .read(appStoreProvider)
                  .updatePrices(ps4: ps4, ps5: ps5);
              if (!context.mounted) return;

              if (saveError != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(diagnosticMessageAr(saveError))),
                );
                return;
              }

              Navigator.pop(context);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _openDevicesDialog(BuildContext context, WidgetRef ref) async {
    final store = ref.read(appStoreProvider);
    final countCtrl = TextEditingController(
      text: store.devices.length.toString(),
    );
    List<ConsoleType> draft = store.devices.map((e) => e.type).toList();

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: const Text('تحديد عدد ونوع الاجهزة'),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: countCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'عدد الاجهزة',
                      ),
                      onChanged: (v) {
                        final count = int.tryParse(v) ?? draft.length;
                        if (count < 1 || count > 50) return;
                        setLocal(() {
                          if (count > draft.length) {
                            draft = [
                              ...draft,
                              ...List.generate(
                                count - draft.length,
                                (_) => ConsoleType.ps5,
                              ),
                            ];
                          } else {
                            draft = draft.sublist(0, count);
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    for (int i = 0; i < draft.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            SizedBox(width: 90, child: Text('جهاز ${i + 1}')),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SegmentedButton<ConsoleType>(
                                segments: const [
                                  ButtonSegment(
                                    value: ConsoleType.ps5,
                                    label: Text('PS5'),
                                  ),
                                  ButtonSegment(
                                    value: ConsoleType.ps4,
                                    label: Text('PS4'),
                                  ),
                                ],
                                selected: {draft[i]},
                                onSelectionChanged: (s) {
                                  setLocal(() => draft[i] = s.first);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('الغاء'),
              ),
              FilledButton(
                onPressed: () {
                  ref.read(appStoreProvider).updateDevices(draft);
                  Navigator.pop(dialogCtx);
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.title,
    required this.description,
    required this.isSelected,
    required this.colors,
    required this.onTap,
  });

  final String title;
  final String description;
  final bool isSelected;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? colors[0] : Colors.grey.shade700,
              width: isSelected ? 2 : 1,
            ),
            gradient: isSelected
                ? LinearGradient(
                    colors: [
                      colors[0].withValues(alpha: 0.1),
                      colors[1].withValues(alpha: 0.1),
                    ],
                  )
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: LinearGradient(colors: colors),
                ),
                child: const Icon(Icons.palette, color: Colors.white),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: Colors.grey),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors[0],
                  ),
                  child: const Icon(Icons.check, size: 16, color: Colors.white),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
