import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:syl_next/core/ai.dart';
import 'package:syl_next/core/mentions.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/sample.dart';
import 'package:syl_next/core/shield.dart';
import 'package:syl_next/core/stats.dart';
import 'package:syl_next/core/store.dart';

Entry _e(String id, String name, {List<String>? aliases, String world = 'w'}) =>
    Entry(id: id, world: world, name: name, aliases: aliases, bookId: 'b', chapter: 1);

void main() {
  group('names in notes', () {
    final m = NameMatcher([
      _e('frodo', 'Frodo Baggins', aliases: ['Frodo']),
      _e('ring', 'the Ring', aliases: ['One Ring']),
      _e('eowyn', 'Éowyn'),
      _e('manwe', 'Manwë'),
    ]);

    test('finds full names, aliases and possessives', () {
      expect(m.idsIn("Frodo's wound is cold"), {'frodo'});
      expect(m.idsIn('Frodo Baggins leaves'), {'frodo'});
      expect(m.idsIn('It is the One Ring'), {'ring'});
    });

    test('accented names at either end match', () {
      expect(m.idsIn('Éowyn rides'), {'eowyn'});
      expect(m.idsIn('a song for Manwë.'), {'manwe'});
    });

    test('no matches inside other words or in lowercase', () {
      expect(m.idsIn('Frodosomething'), isEmpty);
      expect(m.idsIn('frodo'), isEmpty);
    });

    test('segments rebuild the original text', () {
      const t = 'Frodo takes the Ring east.';
      expect(m.segments(t).map((s) => s.text).join(), t);
      expect(m.segments(t).where((s) => s.entryId != null).length, 2);
    });

    test('@ names are found and stripped', () {
      expect(explicitNames('@Tom Bombadil sings to @Goldberry'), ['Tom Bombadil', 'Goldberry']);
      expect(explicitNames('meets @[the Witch-king] there'), ['the Witch-king']);
      expect(stripMarkers('@Tom Bombadil and @[the Witch-king]'), 'Tom Bombadil and the Witch-king');
      expect(stripMarkers('mail me @home'), 'mail me @home');
    });

    test('first names become aliases, titles never do', () {
      expect(firstNameAlias('Frodo Baggins'), 'Frodo');
      expect(firstNameAlias('Lord Elrond'), isNull);
      expect(firstNameAlias('Gandalf'), isNull);
    });

    test('unknown names are offered, sentence starters are not', () {
      final found = unknownNames('When Strider arrived at Bree, Frodo hid. Later they left.', m);
      expect(found, containsAll(['Strider', 'Bree']));
      expect(found, isNot(contains('When')));
      expect(found, isNot(contains('Later')));
      expect(found, isNot(contains('Frodo')));
    });
  });

  group('the shield', () {
    test('notes past the ribbon are folded, entries met later are hidden', () {
      final lib = sampleLibrary();
      final b = lib.book('b_fellowship')!;
      final lens = Lens(lib, b);
      expect(lens.visibleNotes.any((n) => n.id == 'n_ahead'), isFalse);
      expect(lens.foldedInThisBook, 2);
      b.ribbon = 8;
      final earlier = Lens(lib, b);
      expect(earlier.view('e_strider'), isNull, reason: 'met in chapter 9');
      expect(earlier.view('e_tom'), isNotNull);
      expect(earlier.foldedEntries, greaterThan(0));
    });

    test('a pinned line past the ribbon falls back to a visible note', () {
      final lib = sampleLibrary();
      final b = lib.book('b_fellowship')!;
      b.ribbon = 9;
      final v = Lens(lib, b).view('e_strider')!;
      expect(v.line!.chapter, lessThanOrEqualTo(9));
      expect(v.line!.id, isNot('n_10b'));
    });

    test('series: rereading book 1 hides book 2 notes; book 2 sees book 1', () {
      final lib = sampleLibrary();
      final one = lib.book('b_fellowship')!;
      final two = lib.book('b_towers')!;
      lib.notes.add(Note(id: 'n_b2', bookId: two.id, chapter: 1, text: 'Strider runs.'));
      expect(Lens(lib, one).visibleNotes.any((n) => n.id == 'n_b2'), isFalse);
      two.ribbon = 1;
      final lens2 = Lens(lib, two);
      expect(lens2.visibleNotes.any((n) => n.id == 'n_b2'), isTrue);
      // Book 2 comes later in the series, so all of book 1 is behind you.
      expect(lens2.visibleNotes.any((n) => n.id == 'n_ahead'), isTrue);
    });

    test('finishing a book opens every note', () {
      final lib = sampleLibrary();
      final b = lib.book('b_fellowship')!;
      b.status = BookStatus.finished;
      expect(Lens(lib, b).foldedNotes, 0);
    });

    test('recap uses the last chapters and the people in them', () {
      final lib = sampleLibrary();
      final r = Recap.build(Lens(lib, lib.book('b_fellowship')!))!;
      expect(r.toChapter, 12);
      expect(r.fromChapter, 11);
      expect(r.notes.every((n) => n.chapter >= 11 && n.chapter <= 12), isTrue);
      expect(r.faces.first.entry.id, anyOf('e_frodo', 'e_riders', 'e_ring'));
    });

    test('companions come from notes you can see', () {
      final lib = sampleLibrary();
      final lens = Lens(lib, lib.book('b_fellowship')!);
      final c = lens.companions('e_tom').map((e) => e.key.entry.id).toList();
      expect(c, contains('e_ring'));
    });
  });

  group('grounded AI', () {
    late Lens lens;
    late List<Note> notes;
    setUp(() {
      final lib = sampleLibrary();
      lens = Lens(lib, lib.book('b_fellowship')!);
      notes = notesForQuestion(lens, entryId: 'e_strider');
    });

    test('keeps cited sentences, drops uncited claims and invented names', () {
      final raw = jsonEncode({
        'sentences': [
          {'text': 'Strider is really Aragorn, a ranger.', 'cites': ['N1']},
          {'text': 'He will become King of Gondor.', 'cites': ['N1']},
          {'text': 'He loves Arwen.', 'cites': []},
          {'text': 'He watched from a corner at Bree.', 'cites': ['N99']},
        ]
      });
      // Make sure N1 is the Aragorn note.
      final idx = notes.indexWhere((n) => n.id == 'n_10b');
      final fixed = raw.replaceAll('"N1"', '"N${idx + 1}"');
      final a = verify(fixed, notes, lens);
      expect(a.sentences.map((s) => s.text), ['Strider is really Aragorn, a ranger.']);
      expect(a.dropped, 3);
    });

    test('an honest "not in your notes" survives', () {
      final a = verify('{"sentences":[{"text":"Your notes don\'t say.","cites":[]}]}', notes, lens);
      expect(a.sentences.length, 1);
    });

    test('prompt only carries visible notes', () {
      final p = buildUserPrompt(lens, notesForQuestion(lens), 'q');
      expect(p.contains('Moria'), isFalse);
      expect(p.contains('council'), isFalse);
    });

    test('server address forms', () {
      expect(chatUri('192.168.1.2:1234').toString(), 'http://192.168.1.2:1234/v1/chat/completions');
      expect(chatUri('https://x.ai/v1/').toString(), 'https://x.ai/v1/chat/completions');
    });
  });

  group('store', () {
    test('a note with @ files new entries and offers unknown names', () {
      final st = Store(persist: false);
      final b = st.addBook(title: 'Test', chapters: 10);
      final r = st.addNote(b, '@Tom Bombadil sings near Bree', chapter: 2)!;
      expect(r.note.text, 'Tom Bombadil sings near Bree');
      expect(r.created.single.name, 'Tom Bombadil');
      expect(r.created.single.aliases, ['Tom']);
      expect(r.unknown, ['Bree']);
      expect(b.ribbon, 2, reason: 'writing about ch. 2 means you got there');
      final again = st.addNote(b, 'Tom laughs')!;
      expect(again.created, isEmpty);
      expect(st.lens(b).view(r.created.single.id)!.notes.length, 2);
    });

    test('ribbon moves log reading; moving back un-logs a slip', () {
      final st = Store(persist: false);
      final b = st.addBook(title: 'T', chapters: 10);
      st.setRibbon(b, 3);
      st.setRibbon(b, 4);
      expect(st.lib.events.fold<int>(0, (a, e) => a + e.chapters), 4);
      st.setRibbon(b, 3);
      expect(st.lib.events.fold<int>(0, (a, e) => a + e.chapters), 3);
    });

    test('import merges, newer edits win, deletions stick', () {
      final a = Store(persist: false);
      final b = a.addBook(title: 'Shared', chapters: 5);
      final n1 = a.addNote(b, 'first', chapter: 1)!.note;
      final n2 = a.addNote(b, 'second', chapter: 1)!.note;
      final backup = a.exportJson();

      final other = Store(persist: false);
      other.importJson(backup);
      expect(other.lib.notes.length, 2);

      a.deleteNote(n2);
      n1.text = 'first, edited';
      n1.editedAt = DateTime.now().add(const Duration(seconds: 1));
      // Re-importing the old backup must not undo the edit or the delete.
      final r = a.importJson(backup);
      expect(r.notes, 0);
      expect(a.lib.notes.single.text, 'first, edited');
    });

    test('backups never contain the AI key', () {
      final st = Store(persist: false);
      st.updateSettings((s) => s.aiKey = 'sk-secret');
      expect(st.exportJson().contains('sk-secret'), isFalse);
    });
  });

  group('reading log', () {
    test('1 AM counts for the night before', () {
      expect(nightOf(DateTime(2026, 5, 3, 1)), DateTime(2026, 5, 2));
      expect(nightOf(DateTime(2026, 5, 3, 22)), DateTime(2026, 5, 3));
    });

    test('runs and weeks', () {
      final now = DateTime(2026, 12, 24, 22);
      final lib = Library(events: [
        for (var d = 0; d < 3; d++)
          ReadEvent(bookId: 'b', from: d, to: d + 1, at: DateTime(2026, 12, 24 - d, 21)),
      ]);
      final st = ReadingStats(lib, now: now);
      expect(st.currentRun, 3);
      expect(st.nightsThisWeek, 3);
      expect(st.longestRun, 3);
    });
  });

  test('a library converted from old SYL imports, without Wikidata spoilers', () {
    final st = Store(persist: false);
    final r = st.importJson(File('test/fixtures/syl1_converted.json').readAsStringSync());
    expect(r.books, 2);
    expect(r.notes, 4);
    final lotr = st.lib.books.firstWhere((b) => b.title == 'The Lord of the Rings');
    expect(lotr.ribbon, 14);
    final lens = st.lens(lotr);
    final aragorn = lens.entries.firstWhere((v) => v.entry.name == 'Aragorn');
    expect(aragorn.notes.length, 3, reason: 'two facts and the link note');
    expect(st.exportJson().contains('Gondor'), isFalse);
    expect(st.exportJson().contains('Elessar'), isFalse);
  });
}
