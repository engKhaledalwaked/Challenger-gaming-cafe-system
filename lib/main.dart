import 'package:challenger/app/challenger_app.dart';
import 'package:challenger/core/supabase/supabase_bootstrap.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseBootstrap.init();
  if (!SupabaseBootstrap.isInitialized && kDebugMode) {
    debugPrint(
      'Running without Supabase. Reason: ${SupabaseBootstrap.lastError ?? 'unknown error'}',
    );
  }
  runApp(const ProviderScope(child: ChallengerApp()));
}
