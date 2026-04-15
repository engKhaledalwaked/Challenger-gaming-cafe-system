import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseBootstrap {
  static bool _initialized = false;
  static String? _lastError;

  static bool get isInitialized => _initialized;
  static String? get lastError => _lastError;

  static Future<void> init() async {
    _lastError = null;

    const url = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
    const anonKey = String.fromEnvironment(
      'SUPABASE_ANON_KEY',
      defaultValue: '',
    );

    if (url.isEmpty || anonKey.isEmpty) {
      _lastError =
          'Supabase credentials are missing (SUPABASE_URL / SUPABASE_ANON_KEY).';
      if (kDebugMode) {
        debugPrint(
          'Supabase init skipped: missing SUPABASE_URL or SUPABASE_ANON_KEY',
        );
      }
      _initialized = false;
      return;
    }

    try {
      await Supabase.initialize(url: url, anonKey: anonKey);

      // Quick probe to surface permission/schema issues early with a clear error.
      await Supabase.instance.client
          .from('app_settings')
          .select('id')
          .limit(1)
          .maybeSingle();

      _initialized = true;
    } catch (e) {
      _initialized = false;
      _lastError = e.toString();

      if (kDebugMode) {
        debugPrint('Supabase init failed: $_lastError');
      }
    }
  }
}
