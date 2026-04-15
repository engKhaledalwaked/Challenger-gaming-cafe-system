import 'package:challenger/core/supabase/supabase_bootstrap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'init without dart-define credentials keeps supabase uninitialized',
    () async {
      await SupabaseBootstrap.init();

      expect(SupabaseBootstrap.isInitialized, isFalse);
      expect(SupabaseBootstrap.lastError, isNotNull);
      expect(SupabaseBootstrap.lastError, contains('SUPABASE_URL'));
    },
  );
}
