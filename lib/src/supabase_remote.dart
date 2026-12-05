import 'package:supabase/supabase.dart';

import 'change.dart';
import 'remote.dart';

class SupabaseRemote implements RemoteAdapter {
  final SupabaseClient client;
  final String tableName;

  SupabaseRemote(this.client, {this.tableName = 'synckit_records'});

  @override
  Future<void> push(Change c) async {
    await client.from(tableName).upsert({
      'table_name': c.table,
      'record_id': c.recordId,
      'data': c.data,
      'updated_at': c.createdAt,
      'deleted': c.op == ChangeOp.delete,
    }, onConflict: 'table_name,record_id');
  }

  @override
  Future<List<RemoteRecord>> pull(int afterSeq) async {
    final rows = await client
        .from(tableName)
        .select()
        .gt('server_seq', afterSeq)
        .order('server_seq', ascending: true)
        .limit(500);
    return rows.map<RemoteRecord>((r) {
      return RemoteRecord(
        table: r['table_name'] as String,
        recordId: r['record_id'] as String,
        data: r['data'] == null
            ? null
            : Map<String, dynamic>.from(r['data'] as Map),
        updatedAt: (r['updated_at'] as num).toInt(),
        deleted: r['deleted'] as bool,
        serverSeq: (r['server_seq'] as num).toInt(),
      );
    }).toList();
  }
}
