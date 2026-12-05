import 'dart:convert';
import 'dart:io';

import 'change.dart';
import 'memory_store.dart';

/// MemoryStore that also saves everything to one JSON file.
/// Pass a path from path_provider in a real app.
class FileStore extends MemoryStore {
  final File _file;
  bool _loaded = false;

  FileStore(String path, {super.clock}) : _file = File(path);

  @override
  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    if (!await _file.exists()) return;
    try {
      final j = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
      seq = (j['seq'] as num?)?.toInt() ?? 0;
      cursor = (j['cursor'] as num?)?.toInt() ?? 0;
      tables = (j['tables'] as Map<String, dynamic>? ?? {}).map(
        (t, rows) => MapEntry(
          t,
          (rows as Map<String, dynamic>).map(
            (id, d) => MapEntry(id, Map<String, dynamic>.from(d as Map)),
          ),
        ),
      );
      times = (j['times'] as Map<String, dynamic>? ?? {}).map(
        (t, m) => MapEntry(
          t,
          (m as Map<String, dynamic>).map(
            (id, v) => MapEntry(id, (v as num).toInt()),
          ),
        ),
      );
      queue = (j['queue'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return Change(
          id: m['id'] as String,
          table: m['table'] as String,
          recordId: m['recordId'] as String,
          op: m['op'] == 'delete' ? ChangeOp.delete : ChangeOp.upsert,
          data: m['data'] == null
              ? null
              : Map<String, dynamic>.from(m['data'] as Map),
          createdAt: (m['createdAt'] as num).toInt(),
        );
      }).toList();
    } catch (_) {
      await _file.copy('${_file.path}.bad');
      tables = {};
      times = {};
      queue = [];
      seq = 0;
      cursor = 0;
    }
  }

  @override
  Future<void> onChanged() async {
    await _file.parent.create(recursive: true);
    final j = {
      'seq': seq,
      'cursor': cursor,
      'tables': tables,
      'times': times,
      'queue': queue
          .map(
            (c) => {
              'id': c.id,
              'table': c.table,
              'recordId': c.recordId,
              'op': c.op == ChangeOp.delete ? 'delete' : 'upsert',
              'data': c.data,
              'createdAt': c.createdAt,
            },
          )
          .toList(),
    };
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode(j), flush: true);
    await tmp.rename(_file.path);
  }
}
