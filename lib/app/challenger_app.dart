import 'package:challenger/app/booking_end_alert_listener.dart';
import 'package:challenger/core/theme/app_theme.dart';
import 'package:challenger/routing/app_router.dart';
import 'package:challenger/state/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ChallengerApp extends ConsumerWidget {
  const ChallengerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final currentTheme = ref.watch(
      appStoreProvider.select((store) => store.currentTheme),
    );

    return MaterialApp.router(
      title: 'Challenger',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.getTheme(currentTheme),
      routerConfig: router,
      builder: (context, child) {
        return BookingEndAlertListener(child: child ?? const SizedBox.shrink());
      },
    );
  }
}
