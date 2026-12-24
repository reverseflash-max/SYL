import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/store.dart';

Map clean(String s) => (jsonDecode(s) as Map)..remove('saved_at');

void main() {
  test('sample library sets yours aside and gives it back untouched', () async {
    final store = Store(persist: false);
    final b = store.addBook(title: 'My Book', author: 'Me', chapters: 10);
    store.setRibbon(b, 3);
    store.addNote(b, '@Ada is clever', chapter: 2);
    final before = clean(store.exportJson());

    await store.trySample();
    expect(store.sampleMode, isTrue);
    expect(store.lib.books.length, greaterThan(3));
    expect(store.lib.books.any((x) => x.title == 'My Book'), isFalse);
    store.addBook(title: 'Thrown away', author: 'X');
    await store.trySample(); // twice must not overwrite your library
    await store.leaveSample();

    expect(store.sampleMode, isFalse);
    expect(clean(store.exportJson()), before);
    expect(store.lib.books.single.title, 'My Book');
    expect(store.lib.notes.single.text, contains('Ada'));
    expect(BookStatus.values, isNotEmpty);
  });
}
