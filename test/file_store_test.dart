import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synckit/synckit.dart';

void main() {
  late Directory dir;
  late String path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('synckit_');
    path = '${dir.path}/db.json';
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('data and queue survive an app restart', () async {
    final a = FileStore(path);
    await a.save('t', '1', {'name': 'Ali'});
    await a.save('t', '2', {'name': 'Sara'});
    await a.delete('t', '2');

    final b = FileStore(path); // simulates reopening the app
    expect((await b.get('t', '1'))!['name'], 'Ali');
    expect(await b.get('t', '2'), isNull);
    expect((await b.pending()).length, 3);
  });

  test('synced items stay removed after restart', () async {
    final a = FileStore(path);
    await a.save('t', '1', {'x': 1});
    await a.markSynced((await a.pending()).first.id);

    final b = FileStore(path);
    expect(await b.pending(), isEmpty);
    expect((await b.get('t', '1'))!['x'], 1);
  });

  test('corrupt file does not crash, starts clean', () async {
    File(path).writeAsStringSync('{not json');
    final s = FileStore(path);
    expect(await s.pending(), isEmpty);
    await s.save('t', '1', {'ok': true});
    expect((await s.pending()).length, 1);
  });
}
