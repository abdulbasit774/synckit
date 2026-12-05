import 'change.dart';

abstract class RemoteAdapter {
  Future<void> push(Change change);

  /// Records changed in the cloud after [afterSeq], oldest first.
  Future<List<RemoteRecord>> pull(int afterSeq);
}
