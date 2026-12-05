import 'remote.dart';
import 'store.dart';

class SyncKit {
  final SyncStore store;
  final RemoteAdapter remote;
  Object? lastError;
  bool _busy = false;

  SyncKit({required this.store, required this.remote});

  Future<void> save(
    String table,
    String id,
    Map<String, dynamic> data, {
    bool autoSync = true,
  }) async {
    await store.save(table, id, data);
    if (autoSync) await sync();
  }

  Future<void> delete(String table, String id, {bool autoSync = true}) async {
    await store.delete(table, id);
    if (autoSync) await sync();
  }

  Future<Map<String, dynamic>?> get(String table, String id) =>
      store.get(table, id);

  Future<List<Map<String, dynamic>>> all(String table) => store.all(table);

  Future<int> pendingCount() async => (await store.pending()).length;

  /// Pushes queued changes, then pulls new cloud changes.
  /// Returns how many local changes were sent. On any error (offline etc.)
  /// it stops, keeps the queue, and sets [lastError].
  Future<int> sync() async {
    if (_busy) return 0;
    _busy = true;
    var sent = 0;
    try {
      for (final c in await store.pending()) {
        await remote.push(c);
        await store.markSynced(c.id);
        sent++;
      }
      var cur = await store.getCursor();
      while (true) {
        final recs = await remote.pull(cur);
        if (recs.isEmpty) break;
        for (final r in recs) {
          await store.applyRemote(r);
          if (r.serverSeq > cur) cur = r.serverSeq;
        }
        await store.setCursor(cur);
      }
      lastError = null;
    } catch (e) {
      lastError = e;
    } finally {
      _busy = false;
    }
    return sent;
  }
}
