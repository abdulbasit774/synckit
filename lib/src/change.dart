enum ChangeOp { upsert, delete }

class Change {
  final String id;
  final String table;
  final String recordId;
  final ChangeOp op;
  final Map<String, dynamic>? data;
  final int createdAt;

  const Change({
    required this.id,
    required this.table,
    required this.recordId,
    required this.op,
    this.data,
    required this.createdAt,
  });
}

/// A record as it exists in the cloud.
class RemoteRecord {
  final String table;
  final String recordId;
  final Map<String, dynamic>? data;
  final int updatedAt;
  final bool deleted;
  final int serverSeq;

  const RemoteRecord({
    required this.table,
    required this.recordId,
    this.data,
    required this.updatedAt,
    required this.deleted,
    required this.serverSeq,
  });
}
