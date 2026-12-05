import 'package:flutter_test/flutter_test.dart';
import 'package:synckit/synckit.dart';

void main() {
  test('save stores data and queues a change', () async {
    final s = MemoryStore();
    await s.save('attendance', '1', {'name': 'Ali'});
    expect((await s.get('attendance', '1'))!['name'], 'Ali');
    expect((await s.pending()).length, 1);
  });

  test('delete removes data and queues a change', () async {
    final s = MemoryStore();
    await s.save('attendance', '1', {'name': 'Ali'});
    await s.delete('attendance', '1');
    expect(await s.get('attendance', '1'), isNull);
    expect((await s.pending()).length, 2);
  });

  test('markSynced clears the queue item', () async {
    final s = MemoryStore();
    await s.save('attendance', '1', {'name': 'Ali'});
    final c = (await s.pending()).first;
    await s.markSynced(c.id);
    expect((await s.pending()), isEmpty);
  });
}
