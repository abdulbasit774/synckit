import 'change.dart';

abstract class SyncStore {
  Future<void> save(String table, String id, Map<String, dynamic> data);
  Future<void> delete(String table, String id);
  Future<Map<String, dynamic>?> get(String table, String id);
  Future<List<Map<String, dynamic>>> all(String table);
  Future<List<Change>> pending();
  Future<void> markSynced(String changeId);

  /// Applies a cloud record using last-write-wins. Returns true if applied.
  Future<bool> applyRemote(RemoteRecord r);
  Future<int> getCursor();
  Future<void> setCursor(int value);
}
