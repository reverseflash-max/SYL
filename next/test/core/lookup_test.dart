// Looking a book up, against answers shaped like the real services', and the
// promise that an update never touches what a reader already has.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syl_next/core/lookup.dart';
import 'package:syl_next/core/store.dart';

import '../fake_library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a title brings the author, year, cover, series and chapters', () async {
    final l = Lookup(client: fakeLibrary());
    final hits = await l.search('final empire');
    expect(hits.first.title, 'The Final Empire');
    expect(hits.first.author, 'Brandon Sanderson');
    expect(hits.first.year, 2006);
    final f = await l.facts(hits.first);
    expect(f.series, 'Mistborn');
    expect(f.number, 1);
    expect(f.chapters.length, 6);
    expect(await l.cover(hits.first.coverId!), isNotNull);
  });

  test('no connection is an error you can catch, not a crash', () async {
    final l = Lookup(client: MockClient((_) async => throw http.ClientException('offline')));
    await expectLater(l.search('dune'), throwsA(isA<LookupError>()));
    expect(await l.cover(1), isNull);
    expect((await l.facts(const FoundBook('/works/OL1W', 'Dune'))).chapters, isEmpty);
  });

  test('a library from the build before this one opens with everything in it', () async {
    final dir = Directory.systemTemp.createTempSync('syl');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);
    final before = File('test/fixtures/build8.json').readAsStringSync();
    final probe = Store();
    await probe.load();
    await probe.flush();
    final file = dir.listSync(recursive: true).whereType<File>().firstWhere((f) => f.path.endsWith('.json'));
    file.writeAsStringSync(before);

    final s = Store();
    await s.load();
    expect(s.recoveredFrom, isNull);
    s.opened(s.lib.books.first); // any change writes the file again
    await s.flush();
    final now = (jsonDecode(file.readAsStringSync()) as Map).cast<String, Object?>();
    final was = (jsonDecode(before) as Map).cast<String, Object?>();
    for (final list in ['books', 'people', 'ties', 'notes', 'events']) {
      final a = (was[list] as List).cast<Map>(), b = (now[list] as List).cast<Map>();
      for (final x in a) {
        final y = b.firstWhere((y) => x['id'] == null ? y['at'] == x['at'] : y['id'] == x['id']);
        for (final k in x.keys) {
          if (const {'last_opened_at', 'edited_at'}.contains(k)) continue;
          expect(y[k], x[k], reason: '$list $k');
        }
      }
    }
    await probe.flush();
    dir.deleteSync(recursive: true);
  });
}
