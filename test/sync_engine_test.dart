import 'package:flutter_test/flutter_test.dart';
import 'package:synckit/synckit.dart';

class FakeServer {
  final Map<String, RemoteRecord> rows = {};
  int seq = 0;

  void upsert(Change c) {
    final k = '${c.table}/${c.recordId}';
    final old = rows[k];
    if (old != null && c.createdAt < old.updatedAt) return; // older loses
    rows[k] = RemoteRecord(
      table: c.table,
      recordId: c.recordId,
      data: c.data,
      updatedAt: c.createdAt,
      deleted: c.op == ChangeOp.delete,
      serverSeq: ++seq,
    );
  }

  List<RemoteRecord> after(int s) =>
      (rows.values.where((r) => r.serverSeq > s).toList()
        ..sort((a, b) => a.serverSeq.compareTo(b.serverSeq)));
}

class FakeRemote implements RemoteAdapter {
  final FakeServer server;
  bool online = true;
  int failOnCall = -1;
  int calls = 0;
  FakeRemote(this.server);

  @override
  Future<void> push(Change c) async {
    calls++;
    if (!online || calls == failOnCall) throw Exception('no network');
    server.upsert(c);
  }

  @override
  Future<List<RemoteRecord>> pull(int s) async {
    if (!online) throw Exception('no network');
    return server.after(s);
  }
}

void main() {
  test('offline save stays queued, online sync sends it', () async {
    final server = FakeServer();
    final r = FakeRemote(server)..online = false;
    final kit = SyncKit(store: MemoryStore(), remote: r);

    await kit.save('t', '1', {'a': 1});
    await kit.save('t', '2', {'a': 2});
    expect(await kit.pendingCount(), 2);
    expect((await kit.get('t', '1'))!['a'], 1);

    r.online = true;
    expect(await kit.sync(), 2);
    expect(await kit.pendingCount(), 0);
    expect(server.rows.length, 2);
  });

  test('failure mid-way keeps the rest queued, retry finishes', () async {
    final r = FakeRemote(FakeServer());
    final kit = SyncKit(store: MemoryStore(), remote: r);
    await kit.save('t', '1', {'a': 1}, autoSync: false);
    await kit.save('t', '2', {'a': 2}, autoSync: false);
    await kit.save('t', '3', {'a': 3}, autoSync: false);

    r.failOnCall = 2;
    expect(await kit.sync(), 1);
    expect(await kit.pendingCount(), 2);
    expect(kit.lastError, isNotNull);

    expect(await kit.sync(), 2);
    expect(await kit.pendingCount(), 0);
    expect(kit.lastError, isNull);
  });

  // Two devices sharing one server, with controllable clocks.
  late FakeServer server;
  late int ta, tb;
  late SyncKit a, b;

  void pair() {
    server = FakeServer();
    ta = 1000;
    tb = 1000;
    a = SyncKit(
      store: MemoryStore(clock: () => ta),
      remote: FakeRemote(server),
    );
    b = SyncKit(
      store: MemoryStore(clock: () => tb),
      remote: FakeRemote(server),
    );
  }

  test('record from device A shows up on device B', () async {
    pair();
    await a.save('t', '1', {'v': 'base'});
    await b.sync();
    expect((await b.get('t', '1'))!['v'], 'base');
  });

  test('newer edit from B wins over older offline edit from A', () async {
    pair();
    await a.save('t', '1', {'v': 'base'});
    await b.sync();

    ta = 2000;
    await a.save('t', '1', {'v': 'fromA'}, autoSync: false);
    tb = 3000;
    await b.save('t', '1', {'v': 'fromB'});

    await a.sync();
    expect((await a.get('t', '1'))!['v'], 'fromB');
    expect(await a.pendingCount(), 0);
  });

  test('newer edit from A wins over older edit from B', () async {
    pair();
    await a.save('t', '1', {'v': 'base'});
    await b.sync();

    tb = 3500;
    await b.save('t', '1', {'v': 'B2'});
    ta = 4000;
    await a.save('t', '1', {'v': 'A2'}, autoSync: false);

    await a.sync();
    expect((await a.get('t', '1'))!['v'], 'A2');
    await b.sync();
    expect((await b.get('t', '1'))!['v'], 'A2');
  });

  test('delete on A removes the record on B', () async {
    pair();
    await a.save('t', '1', {'v': 'x'});
    await b.sync();
    expect(await b.get('t', '1'), isNotNull);

    ta = 2000;
    await a.delete('t', '1');
    await b.sync();
    expect(await b.get('t', '1'), isNull);
  });
}
