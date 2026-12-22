import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/data/storage.dart';
import 'package:mobile/services/ai_service.dart';
import 'package:mobile/services/sync_service.dart';
import 'package:mobile/state/library_store.dart';

/// Changes made at an awkward moment (quick taps, during a sync, while the AI
/// is writing) must not be lost, in the app or on disk.
void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('syl_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<LibraryStore> open({SyncService? sync, AiService? ai}) async {
    final store = LibraryStore(storage: await SylStorage.openAt(dir), sync: sync, ai: ai);
    await store.load();
    return store;
  }

  /// A PC that answers with exactly what it was sent, as syl_sync.py would with an empty library.
  http.Response echo(http.Request req) =>
      http.Response.bytes(req.bodyBytes, 200, headers: {'content-type': 'application/json; charset=utf-8'});

  test('changes made at the same moment are all saved', () async {
    final store = await open();
    final book = await store.addBook(title: 'Mistborn', chapter: 1);
    final vin = await store.createEntity(name: 'Vin', type: 'Character');
    await Future.wait([
      for (var c = 2; c <= 20; c++) store.setChapter(book.title, c),
      for (var i = 0; i < 20; i++) store.addFact(vin, 'fact $i', 1),
    ]);
    expect(store.byId('vin')!.facts.length, 20);

    final again = await open();
    expect(again.bookList.single.chapter, 20);
    expect(again.byId('vin')!.facts.length, 20);
  });

  test('a fact added while a sync is running survives it', () async {
    final arrived = Completer<void>(), answer = Completer<void>();
    var calls = 0;
    final pc = MockClient((req) async {
      if (++calls == 1) {
        arrived.complete();
        await answer.future;
      }
      return echo(req);
    });
    final store = await open(sync: SyncService(client: pc));
    await store.updateSettings(store.settings.copyWith(syncUrl: 'pc:8765', syncCode: '1'));
    final vin = await store.createEntity(name: 'Vin', type: 'Character');

    final syncing = store.syncWithPc();
    await arrived.future;
    await store.addFact(vin, 'Added during the sync', 1);
    answer.complete();
    await syncing;

    expect(calls, 2); // sent again, with the new fact
    expect(store.byId('vin')!.facts.single.text, 'Added during the sync');
    expect((await open()).byId('vin')!.facts.single.text, 'Added during the sync');
  });

  test('a change made while the synced library is being saved survives it', () async {
    final store = await open(sync: SyncService(client: MockClient((req) async => echo(req))));
    await store.updateSettings(store.settings.copyWith(syncUrl: 'pc:8765', syncCode: '1'));
    for (var i = 0; i < 20; i++) {
      await store.createEntity(name: 'Person $i', type: 'Character');
    }
    var done = false;
    final syncing = store.syncWithPc().whenComplete(() => done = true);
    var n = 0;
    while (!done && n < 12) {
      await store.createEntity(name: 'New ${n++}', type: 'Character');
      await Future<void>.delayed(const Duration(milliseconds: 3));
    }
    await syncing;
    expect(store.entities.length, 20 + n);
    expect((await open()).entities.length, 20 + n);
  });

  test('a fact added while the AI is writing is kept, and a deleted entry stays deleted', () async {
    late Completer<void> asked, answer;
    final lm = MockClient((req) async {
      if (req.method == 'GET') return http.Response(jsonEncode({'data': [{'id': 'm'}]}), 200);
      asked.complete();
      await answer.future;
      final lore = jsonEncode({'description': 'd', 'biography': 'b', 'tags': <String>[]});
      return http.Response(jsonEncode({'choices': [{'message': {'content': lore}}]}), 200);
    });
    final store = LibraryStore.memory(ai: AiService(client: lm));
    final vin = await store.createEntity(name: 'Vin', type: 'Character');
    await store.addFact(vin, 'A thief', 1);

    asked = Completer();
    answer = Completer();
    var writing = store.generateLore(vin);
    await asked.future;
    await store.addFact(vin, 'Added meanwhile', 2);
    answer.complete();
    await writing;
    expect(store.byId('vin')!.facts.length, 2);
    expect(store.byId('vin')!.lore.biography, 'b');

    asked = Completer();
    answer = Completer();
    writing = store.generateLore(vin);
    await asked.future;
    await store.deleteEntity('vin');
    answer.complete();
    await writing;
    expect(store.entities, isEmpty);
  });

  test('a file that cannot be read is set aside, not written over', () async {
    File('${dir.path}/relationships.json').writeAsStringSync('[{"source": "a", "tar');
    final store = await open();
    expect(store.notice, contains('relationships.json'));
    await store.createEntity(name: 'A', type: 'Character');
    await store.createEntity(name: 'B', type: 'Character');
    await store.addLink('a', 'b', 'Ally');
    final kept = dir.listSync().whereType<File>().singleWhere((f) => f.path.contains('.unreadable-'));
    expect(kept.readAsStringSync(), contains('"tar'));
    expect((await open()).relationships.single.type, 'Ally');
  });
}
