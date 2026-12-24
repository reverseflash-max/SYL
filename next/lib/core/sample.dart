// A sample library, so the app can be tried before you have notes of your
// own. Written in a reader's own words.

import 'dart:math';

import 'model.dart';

Library sampleLibrary({DateTime? now}) {
  final today = now ?? DateTime.now();
  DateTime daysAgo(int d, [int hour = 22]) =>
      DateTime(today.year, today.month, today.day - d, hour, 10);

  final fellowship = Book(
    id: 'b_fellowship',
    title: 'The Fellowship of the Ring',
    author: 'J. R. R. Tolkien',
    chapters: 22,
    series: 'The Lord of the Rings',
    seriesIndex: 1,
    ribbon: 12,
    startedAt: daysAgo(20),
    lastOpenedAt: daysAgo(1),
    addedAt: daysAgo(21),
  );
  final towers = Book(
    id: 'b_towers',
    title: 'The Two Towers',
    author: 'J. R. R. Tolkien',
    chapters: 21,
    series: 'The Lord of the Rings',
    seriesIndex: 2,
    status: BookStatus.upNext,
    addedAt: daysAgo(21),
  );
  final hobbit = Book(
    id: 'b_hobbit',
    title: 'The Hobbit',
    author: 'J. R. R. Tolkien',
    chapters: 19,
    status: BookStatus.finished,
    ribbon: 19,
    rating: 5,
    finishedAt: DateTime(today.year, 3, 14, 23),
    addedAt: DateTime(today.year, 2, 1),
  );
  final mistborn = Book(
    id: 'b_mistborn',
    title: 'Mistborn: The Final Empire',
    author: 'Brandon Sanderson',
    chapters: 38,
    series: 'Mistborn',
    status: BookStatus.finished,
    ribbon: 38,
    rating: 4,
    finishedAt: DateTime(today.year, 9, 2, 22),
    addedAt: DateTime(today.year, 7, 20),
  );
  final wayOfKings = Book(
    id: 'b_wok',
    title: 'The Way of Kings',
    author: 'Brandon Sanderson',
    chapters: 75,
    series: 'The Stormlight Archive',
    status: BookStatus.upNext,
    addedAt: daysAgo(40),
  );

  final w = fellowship.world;
  Entry e(String id, String name, EntryKind k, int ch, [List<String>? al]) =>
      Entry(
          id: id,
          world: w,
          name: name,
          kind: k,
          aliases: al,
          bookId: fellowship.id,
          chapter: ch,
          editedAt: daysAgo(10));

  final entries = [
    e('e_frodo', 'Frodo Baggins', EntryKind.person, 1, ['Frodo']),
    e('e_bilbo', 'Bilbo Baggins', EntryKind.person, 1, ['Bilbo']),
    e('e_gandalf', 'Gandalf', EntryKind.person, 1),
    e('e_sam', 'Samwise Gamgee', EntryKind.person, 2, ['Sam']),
    e('e_merry', 'Merry', EntryKind.person, 5),
    e('e_pippin', 'Pippin', EntryKind.person, 3),
    e('e_tom', 'Tom Bombadil', EntryKind.person, 6, ['Tom']),
    e('e_strider', 'Strider', EntryKind.person, 9, ['Aragorn']),
    e('e_butterbur', 'Barliman Butterbur', EntryKind.person, 9,
        ['Butterbur']),
    e('e_glorfindel', 'Glorfindel', EntryKind.person, 12),
    e('e_riders', 'Black Riders', EntryKind.person, 3, ['Black Rider']),
    e('e_ring', 'the Ring', EntryKind.thing, 1, ['One Ring']),
    e('e_shire', 'the Shire', EntryKind.place, 1),
    e('e_bree', 'Bree', EntryKind.place, 9, ['Prancing Pony']),
    e('e_weathertop', 'Weathertop', EntryKind.place, 11),
    e('e_forest', 'Old Forest', EntryKind.place, 6),
    e('e_ford', 'the Ford', EntryKind.place, 12),
  ];
  entries.firstWhere((x) => x.id == 'e_strider').pinnedNoteId = 'n_10b';

  var seq = 0;
  Note n(int ch, String text, {String? id, int day = 0}) {
    seq++;
    return Note(
      id: id ?? 'n_$seq',
      bookId: fellowship.id,
      chapter: ch,
      text: text,
      createdAt: daysAgo(day, 21).add(Duration(minutes: seq)),
    );
  }

  final notes = [
    n(1, 'Bilbo vanishes in the middle of his own birthday speech. He used the Ring to do it, and Gandalf does not find it funny.', day: 20),
    n(1, 'Bilbo leaves the Shire for good and, after a tense argument, leaves the Ring to Frodo.', day: 20),
    n(2, 'Gandalf drops the Ring in the fire and letters appear on it. It is the One Ring. Frodo has to leave the Shire.', day: 18),
    n(2, 'Sam was caught listening under the window. His punishment is to go with Frodo. Best punishment ever.', day: 18),
    n(3, 'Frodo, Sam and Pippin set off on foot. A Black Rider sniffs along the road for them.', day: 16),
    n(4, 'Elves singing scare the Black Riders off. Gandalf should have turned up by now. Worrying.', day: 15),
    n(5, 'Merry and Pippin knew about the Ring all along. "Conspiracy unmasked." Merry comes too.', day: 14),
    n(6, 'In the Old Forest a willow swallows Merry and Pippin. Tom Bombadil sings the tree open.', day: 12),
    n(7, 'Tom Bombadil puts on the Ring and does not vanish. It has no hold on him at all?? Who IS he.', id: 'n_tom', day: 11),
    n(8, 'Barrow-wight. Frodo almost runs, then fights. Tom saves them again and hands out old blades.', day: 9),
    n(9, 'Bree, at the Prancing Pony. Frodo slips on the Ring by accident during a song and vanishes in front of everyone.', day: 7),
    n(9, 'A grim ranger called Strider watches everything from a dark corner. Knows far too much.', day: 7),
    n(10, 'Butterbur forgot to send Gandalf\'s letter for months. The letter vouches for Strider.', id: 'n_10a', day: 6),
    n(10, 'Strider is really Aragorn, a ranger, and "All that is gold does not glitter" is about him.', id: 'n_10b', day: 6),
    n(11, 'Weathertop. Five Black Riders close in. Frodo puts on the Ring and sees them as they really are. Their leader stabs him.', day: 4),
    n(11, 'Strider knows healing herbs. Frodo\'s wound is cold and getting worse every day.', day: 4),
    n(12, 'Glorfindel finds them on the road and puts Frodo on his horse.', day: 1),
    n(12, 'At the Ford the river rises up like white horses and sweeps the Black Riders away. Frodo collapses.', day: 1),
    // Written on an earlier reread, further on than the ribbon is now.
    n(16, 'The council decides what to do with the Ring. Sam sneaks into the meeting.', id: 'n_ahead', day: 400),
    n(19, 'Moria. Something terrible on the bridge.', id: 'n_ahead2', day: 400),
  ];

  // Nine months of reading, so the year page has something to show.
  final events = <ReadEvent>[];
  final rnd = Random(7);
  DateTime start = DateTime(today.year, 1, 3);
  var ch = 0;
  var bookId = hobbit.id;
  for (var d = start; d.isBefore(daysAgo(21)); d = d.add(const Duration(days: 1))) {
    final p = d.weekday >= 6 ? 0.75 : 0.5;
    if (rnd.nextDouble() > p) continue;
    if (d.isAfter(DateTime(today.year, 3, 15)) && bookId == hobbit.id) {
      bookId = 'b_other';
      ch = 0;
    }
    if (d.isAfter(DateTime(today.year, 7, 20)) && bookId == 'b_other') {
      bookId = mistborn.id;
      ch = 0;
    }
    if (d.isAfter(DateTime(today.year, 9, 3)) && bookId == mistborn.id) {
      bookId = 'b_other2';
      ch = 0;
    }
    final k = 1 + rnd.nextInt(3);
    events.add(ReadEvent(
        bookId: bookId,
        from: ch,
        to: ch + k,
        at: DateTime(d.year, d.month, d.day, 21 + rnd.nextInt(3))));
    ch += k;
  }
  // The Fellowship so far, night by night.
  final nights = {20: 1, 18: 2, 16: 3, 15: 4, 14: 5, 12: 6, 11: 7, 9: 8, 7: 9, 6: 10, 4: 11, 1: 12};
  var prev = 0;
  for (final entry in nights.entries) {
    events.add(ReadEvent(
        bookId: fellowship.id, from: prev, to: entry.value, at: daysAgo(entry.key)));
    prev = entry.value;
  }

  return Library(
    books: [fellowship, towers, hobbit, mistborn, wayOfKings],
    notes: notes,
    entries: entries,
    events: events,
  );
}
