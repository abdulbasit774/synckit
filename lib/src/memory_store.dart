import 'change.dart';
import 'store.dart';

class MemoryStore implements SyncStore {
  Map<String, Map<String, Map<String, dynamic>>> tables = {};
  Map<String, Map<String, int>> times = {};
  List<Change> queue = [];
  int seq = 0;
  int cursor = 0;
  final int Function() _clock;

  MemoryStore({int Function()? clock})
    : _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  int now() => _clock();

  /// Hooks for subclasses that persist to disk.
  Future<void> ensureLoaded() async {}
  Future<void> onChanged() async {}

  @override
  Future<void> save(String table, String id, Map<String, dynamic> data) async {
    await ensureLoaded();
    final t = now();
    (tables[table] ??= {})[id] = Map<String, dynamic>.from(data);
    (times[table] ??= {})[id] = t;
    queue.add(
      Change(
        id: 'c${++seq}',
        table: table,
        recordId: id,
        op: ChangeOp.upsert,
        data: Map<String, dynamic>.from(data),
        createdAt: t,
      ),
    );
    await onChanged();
  }

  @override
  Future<void> delete(String table, String id) async {
    await ensureLoaded();
    final t = now();
    tables[table]?.remove(id);
    (times[table] ??= {})[id] = t;
    queue.add(
      Change(
        id: 'c${++seq}',
        table: table,
        recordId: id,
        op: ChangeOp.delete,
        createdAt: t,
      ),
    );
    await onChanged();
  }

  @override
  Future<Map<String, dynamic>?> get(String table, String id) async {
    await ensureLoaded();
    return tables[table]?[id];
  }

  @override
  Future<List<Map<String, dynamic>>> all(String table) async {
    await ensureLoaded();
    return (tables[table]?.values ?? const <Map<String, dynamic>>[]).toList();
  }

  @override
  Future<List<Change>> pending() async {
    await ensureLoaded();
    return List.unmodifiable(queue);
  }

  @override
  Future<void> markSynced(String changeId) async {
    await ensureLoaded();
    queue.removeWhere((c) => c.id == changeId);
    await onChanged();
  }

  @override
  Future<bool> applyRemote(RemoteRecord r) async {
    await ensureLoaded();
    final local = times[r.table]?[r.recordId] ?? 0;
    if (r.updatedAt <= local) return false; // local is newer or same
    if (r.deleted) {
      tables[r.table]?.remove(r.recordId);
    } else {
      (tables[r.table] ??= {})[r.recordId] = Map<String, dynamic>.from(
        r.data ?? {},
      );
    }
    (times[r.table] ??= {})[r.recordId] = r.updatedAt;
    // Older local edits of this record lose, so drop them from the queue.
    queue.removeWhere((c) => c.table == r.table && c.recordId == r.recordId);
    await onChanged();
    return true;
  }

  @override
  Future<int> getCursor() async {
    await ensureLoaded();
    return cursor;
  }

  @override
  Future<void> setCursor(int value) async {
    await ensureLoaded();
    cursor = value;
    await onChanged();
  }
}
