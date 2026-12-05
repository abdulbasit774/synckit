import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase/supabase.dart';
import 'package:synckit/synckit.dart';

void main() {
  final url = Platform.environment['SYNCKIT_URL'];
  final key = Platform.environment['SYNCKIT_KEY'];

  test(
    'live: record reaches Supabase',
    () async {
      final client = SupabaseClient(url!, key!);
      final kit = SyncKit(store: MemoryStore(), remote: SupabaseRemote(client));

      await kit.save('demo', 'live-1', {'hello': 'world'});
      expect(kit.lastError, isNull);
      expect(await kit.pendingCount(), 0);

      final rows = await client
          .from('synckit_records')
          .select()
          .eq('record_id', 'live-1');
      expect(rows.length, 1);
      expect(rows.first['data']['hello'], 'world');
    },
    skip: (url == null || key == null)
        ? 'set SYNCKIT_URL and SYNCKIT_KEY to run'
        : false,
  );
}
