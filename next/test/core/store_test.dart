import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syl_next/core/book_text.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/layout.dart';
import 'package:syl_next/core/store.dart';

const _channel = MethodChannel('plugins.flutter.io/path_provider');

Uint8List _epub(List<String> chapters) {
  final zip = Archive();
  void add(String name, String s) => zip.addFile(ArchiveFile.bytes(name, utf8.encode(s)));
  add('META-INF/container.xml', '<container><rootfiles><rootfile full-path="OEBPS/book.opf"/></rootfiles></container>');
  add('OEBPS/book.opf', '''
<package><metadata><dc:title>The Heist</dc:title><dc:creator>A. Writer</dc:creator></metadata>
<manifest>${[for (var i = 0; i < chapters.length; i++) '<item id="c$i" href="c$i.xhtml" media-type="application/xhtml+xml"/>'].join()}</manifest>
<spine>${[for (var i = 0; i < chapters.length; i++) '<itemref idref="c$i"/>'].join()}</spine></package>''');
  for (var i = 0; i < chapters.length; i++) {
    add('OEBPS/c$i.xhtml', '<html><body><h1>Chapter ${i + 1}</h1><p>${chapters[i]}</p></body></html>');
  }
  return ZipEncoder().encodeBytes(zip);
}

String _pages(String name, String other) => [
      for (var i = 0; i < 12; i++)
        '<p>The rain fell on the old roof while $name waited by the door. "Come in," said $other, and $name went in without a word.</p>'
    ].join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('syl');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (_) async => dir.path);
  });
  final opened = <Store>[];
  tearDown(() async {
    // Let the last save finish before its folder goes.
    for (final s in opened) {
      await s.flush();
    }
    opened.clear();
    dir.deleteSync(recursive: true);
  });

  Future<Store> open() async {
    final s = Store();
    opened.add(s);
    await s.load();
    await s.flush();
    return s;
  }

  test('everything is still there after closing the app', () async {
    final s = await open();
    final b = s.addBook(title: 'Mistborn', chapter: 3);
    final vin = s.addPerson(b, 'Vin', about: 'thief');
    final kel = s.addPerson(b, 'Kelsier');
    s.arrange(b);
    s.connect(b, vin, kel, TieType.enemy, 'distrusts', chapter: 2);
    s.connect(b, vin, kel, TieType.friend, 'trusts', chapter: 3);
    s.saveReading(b, s.read(b, 'Vin eats properly for once'), note: 'Vin eats properly for once');
    await s.flush();

    final again = await open();
    final b2 = again.lib.book(b.id)!;
    expect(b2.chapter, 3);
    final cast = again.cast(b2);
    expect(cast.people.map((p) => p.name), containsAll(['Vin', 'Kelsier']));
    final t = cast.tiesOf(vin.id).single;
    expect(t.now.label, 'trusts');
    expect(t.before.single.label, 'distrusts');
    expect(cast.notesOf(vin.id).single.text, 'Vin eats properly for once');
    expect(cast.person(vin.id)!.x, vin.x);
  });

  test('looking back shows who was there and how they stood', () async {
    final s = await open();
    final b = s.lib.book('s_fellowship')!;
    final then = s.cast(b, asOf: 2);
    expect(then.person('s_strider'), isNull);
    expect(then.tiesOf('s_saruman').single.now.label, 'works for');
    expect(s.cast(b).tiesOf('s_gandalf').firstWhere((t) => t.tie.touches('s_saruman')).now.label, 'prisoner');
    // Your own note from a later chapter is never hidden from you now.
    expect(s.cast(b).notesOf('s_ring').any((n) => n.chapter == 9), isTrue);
  });

  test('a file that cannot be read is kept', () async {
    File('${dir.path}/syl.json').writeAsStringSync('{"broken');
    final s = await open();
    expect(File(s.recoveredFrom!).readAsStringSync(), '{"broken');
    expect(s.lib.books, isNotEmpty);
  });

  test('notes from the last version become a map', () async {
    File('${dir.path}/syl.json').writeAsStringSync(jsonEncode({
      'app': 'syl', 'schema': 1,
      'books': [{'id': 'b1', 'title': 'Mistborn', 'ribbon': 9}],
      'entries': [
        {'id': 'e1', 'world': 'book:b1', 'book_id': 'b1', 'chapter': 9, 'name': 'Vin', 'kind': 'person'},
        {'id': 'e2', 'world': 'book:b1', 'book_id': 'b1', 'chapter': 9, 'name': 'Kelsier', 'kind': 'person'},
      ],
      'notes': [
        {'id': 'n1', 'book_id': 'b1', 'chapter': 9, 'text': 'Vin: She can use allomancy'},
        {'id': 'n2', 'book_id': 'b1', 'chapter': 9, 'text': 'Vin trusts Kelsier'},
      ],
    }));
    final s = await open();
    expect(s.recoveredFrom, isNull);
    final b = s.lib.book('b1')!;
    final cast = s.cast(b);
    expect(cast.people.length, 2);
    expect(cast.person('e1')!.about, contains('allomancy'));
    expect(cast.tiesOf('e1').single.now.label, 'trusts');
    expect(cast.notesOf('e1').length, 2);
    expect(File('${dir.path}/syl_before_map.json').existsSync(), isTrue);
  });

  test('undo, merging two people, and clearing the samples', () async {
    final s = await open();
    final b = s.addBook(title: 'LOTR');
    final a = s.addPerson(b, 'Strider'), c = s.addPerson(b, 'Aragorn'), d = s.addPerson(b, 'Arwen');
    s.connect(b, c, d, TieType.love, 'in love with');
    s.merge(a, c);
    var cast = s.cast(b);
    expect(cast.people.length, 2);
    expect(cast.person(a.id)!.allNames, contains('Aragorn'));
    expect(cast.tiesOf(a.id).single.tie.other(a.id), d.id);
    s.undo();
    cast = s.cast(s.lib.book(b.id)!);
    expect(cast.people.length, 3);
    s.deletePerson(s.lib.person(d.id)!);
    expect(s.lib.ties.where((t) => t.touches(d.id)), isEmpty);
    s.undo();
    expect(s.lib.ties.where((t) => t.touches(d.id)), isNotEmpty);
    s.removeSamples();
    expect(s.lib.books.map((x) => x.title), ['LOTR']);
    await s.flush();
    expect((await open()).lib.books.length, 1);
  });

  test('a backup goes in once, and brings no key with it', () async {
    final s = await open();
    final b = s.addBook(title: 'Dune');
    s.addPerson(b, 'Paul');
    s.updateSettings((x) => x.aiKey = 'sk-secret');
    final backup = s.exportJson();
    expect(backup, isNot(contains('sk-secret')));
    final other = Store(persist: false);
    expect(other.importJson(backup), greaterThan(0));
    expect(other.importJson(backup), 0);
    expect(other.lib.people.any((p) => p.name == 'Paul'), isTrue);
    expect(() => other.importJson('{"x":1}'), throwsFormatException);
  });

  test('an EPUB gives up its people one finished chapter at a time', () async {
    final s = await open();
    final (t, ix) = await openBookFile(_epub([_pages('Marla', 'Tobin'), _pages('Marla', 'Tobin'), _pages('Marla', 'Quillon')]), 'x.epub');
    expect(t.title, 'The Heist');
    expect(ix.chapters.length, 3);
    final b = s.addBook(title: t.title, chapter: 1, text: ix, chapters: 3);
    final one = await s.newcomers(b, upTo: 1);
    expect(one.map((n) => n.name), containsAll(['Marla', 'Tobin']));
    expect(one.map((n) => n.name), isNot(contains('Quillon')));
    s.addNewcomers(b, one);
    final three = await s.newcomers(b, from: 2, upTo: 3);
    expect(three.map((n) => n.name), ['Quillon']);
    await expectLater(openBookFile(Uint8List.fromList(utf8.encode('%PDF-1.4 ...')), 'x.pdf'), throwsA(isA<BookTextError>()));
  });

  test('on the big map nobody stands on anybody, or on another patch', () async {
    final s = await open();
    for (final b in s.lib.books) {
      final people = s.cast(b).people;
      for (final a in people) {
        for (final c in people) {
          if (a.id.compareTo(c.id) >= 0) continue;
          expect((a.x! - c.x!).abs() > 90 || (a.y! - c.y!).abs() > 110, isTrue, reason: '${a.name} on ${c.name}');
        }
      }
    }
    final b = s.lib.book('s_fellowship')!;
    List<Spot> spots() => [for (final p in s.cast(b).people) Spot(p.id, p.x!, p.y!, group: p.group)];
    final before = {for (final x in spots()) x.id: (x.x, x.y)};
    // Someone new: the others stay where you remember them.
    final n = s.addPerson(b, 'Halbarad', about: 'ranger');
    s.connect(b, n, s.lib.person('s_strider')!, TieType.friend, 'friend');
    s.arrange(b);
    var far = 0;
    for (final x in spots()) {
      final w = before[x.id];
      if (w != null && w != (x.x, x.y)) far++;
    }
    expect(far, 0);
    expect(trespass(spots()), isFalse);
  });
}
