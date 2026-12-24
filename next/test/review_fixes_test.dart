// Regression tests for issues found in the pre-release bug review.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:syl_next/core/ai.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/sample.dart';
import 'package:syl_next/core/shield.dart';
import 'package:syl_next/core/store.dart';

String _answer(List<Map<String, Object>> s) => jsonEncode({'sentences': s});

void main() {
  group('AI check', () {
    late Store st;
    late Book b;
    late Lens lens;
    late List<Note> notes;
    setUp(() {
      st = Store(persist: false);
      b = st.addBook(title: 'T', chapters: 30);
      st.addNote(b, '@Strider watches from the corner of the inn', chapter: 3);
      lens = st.lens(b);
      notes = notesForQuestion(lens);
    });

    test('a name at the start of a sentence is checked too', () {
      final a = verify(
          _answer([
            {'text': 'Boromir dies.', 'cites': <String>[]},
            {'text': 'Gandalf falls in the mines.', 'cites': <String>[]},
            {'text': 'Strider watches from the inn. Aragorn becomes king.', 'cites': ['N1']},
            {'text': 'Samwise saw that Strider is the heir.', 'cites': ['N1']},
            {'text': 'Strider watches from the corner of the inn.', 'cites': ['N1']},
            {'text': 'Your notes don\'t say.', 'cites': <String>[]},
          ]),
          notes,
          lens);
      expect(a.sentences.map((s) => s.text), [
        'Strider watches from the corner of the inn.',
        'Your notes don\'t say.',
      ]);
      expect(a.dropped, 4);
    });

    test('names are matched as words, not inside other words', () {
      st.addNote(b, 'They are the same as before', chapter: 3);
      final lens2 = st.lens(b);
      final n2 = notesForQuestion(lens2);
      final idx = n2.indexWhere((n) => n.text.startsWith('They'));
      final a = verify(
          _answer([
            {'text': 'Sam is the same.', 'cites': ['N${idx + 1}']},
          ]),
          n2,
          lens2);
      expect(a.sentences, isEmpty);
    });

    test('namesIn skips ordinary sentence starters only', () {
      expect(namesIn('The ring is gold. He runs. Frodo hides.'), ['Frodo']);
    });
  });

  test('two books with the same series number never see each other', () {
    final st = Store(persist: false);
    final a = st.addBook(title: 'A', series: 'S', chapters: 10);
    final bb = st.addBook(title: 'B', series: 'S', chapters: 10);
    st.addNote(bb, 'Big twist in book two', chapter: 2);
    st.setRibbon(a, 5);
    expect(st.lens(a).visibleNotes, isEmpty);
    st.finishBook(a);
    expect(st.lens(a).visibleNotes, isEmpty);
  });

  test('other names you have not reached stay hidden', () {
    final st = Store(persist: false);
    final b = st.addBook(title: 'T', chapters: 30);
    final e = st.addNote(b, '@Strider sits in the corner', chapter: 3)!.created.single;
    st.addNote(b, 'Strider is Aragorn!', chapter: 20);
    st.updateEntry(e, aliases: ['Aragorn']);
    st.setRibbon(b, 3);
    final lens = st.lens(b);
    expect(lens.view(e.id)!.aliases, isEmpty);
    expect(lens.search('Aragorn'), isEmpty);
    st.setRibbon(b, 20);
    expect(st.lens(b).view(e.id)!.aliases, ['Aragorn']);
  });

  test('adding a name that exists further on does not reveal it', () {
    final st = Store(persist: false);
    final b = st.addBook(title: 'T', chapters: 30);
    st.addNote(b, '@Kaladin fights', chapter: 20);
    st.setRibbon(b, 2);
    final e = st.addEntry(b, 'Kaladin', EntryKind.person);
    final v = st.lens(b).view(e.id);
    expect(v, isNotNull);
    expect(v!.notes, isEmpty, reason: 'the chapter 20 note stays folded');
  });

  test('a chapter count of 0 or less means "unknown", never a crash', () {
    final st = Store(persist: false);
    final b = st.addBook(title: 'T', chapters: 0);
    expect(b.chapters, isNull);
    st.addNote(b, 'First thing', chapter: 1);
    expect(st.lens(b).visibleNotes.length, 1);
    st.updateBook(b, (x) => x.chapters = -3);
    expect(b.chapters, isNull);
    st.setRibbon(b, 4);
    expect(b.ribbon, 4);
  });

  test('importing a backup honours deleted books and entries', () {
    final a = Store(persist: false);
    final b = a.addBook(title: 'Shared', chapters: 5);
    a.addNote(b, '@Vin steals', chapter: 1);
    final other = Store(persist: false)..importJson(a.exportJson());
    other.deleteEntry(other.lib.entries.single);
    other.deleteBook(other.lib.books.single);
    a.importJson(other.exportJson());
    expect(a.lib.books, isEmpty);
    expect(a.lib.entries, isEmpty);
    expect(a.lib.notes, isEmpty);
  });

  test('undoing a note delete pins it again', () {
    final lib = sampleLibrary();
    final st = Store(library: lib, persist: false);
    final strider = lib.entry('e_strider')!;
    final n = lib.note('n_10b')!;
    final unpinned = st.deleteNote(n);
    expect(strider.pinnedNoteId, isNull);
    st.restoreNote(n, unpinned);
    expect(strider.pinnedNoteId, 'n_10b');
  });

  test('a note with no words is not saved', () {
    final st = Store(persist: false);
    final b = st.addBook(title: 'T');
    expect(st.addNote(b, '@[ ]'), isNull);
    expect(st.addNote(b, '   '), isNull);
    expect(st.lib.notes, isEmpty);
  });
}
