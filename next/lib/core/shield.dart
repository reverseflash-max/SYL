// The spoiler shield, and everything that reads notes through it.
//
// A Lens is "the world as you know it at this point of this book". Every
// screen that shows notes or entries gets them from a Lens, and so does the
// AI. There is no other path to the notes, so nothing can go around the
// shield.

import 'dart:math';

import 'mentions.dart';
import 'model.dart';

/// A position in a series: which book, which chapter.
class Place implements Comparable<Place> {
  const Place(this.book, this.chapter);
  final int book;
  final int chapter;

  static const end = 1 << 30;

  @override
  int compareTo(Place o) =>
      book != o.book ? book.compareTo(o.book) : chapter.compareTo(o.chapter);

  bool operator <=(Place o) => compareTo(o) <= 0;
}

class EntryView {
  EntryView(this.entry, this.notes, this.line, this.aliases);
  final Entry entry;

  /// The other names you can know by now: ones your visible notes use, and
  /// parts of the entry's own name. "Aragorn" for Strider stays hidden until
  /// a note you can see says it.
  final List<String> aliases;

  Iterable<String> get names sync* {
    yield entry.name;
    yield* aliases;
  }


  /// Visible notes that mention this entry, oldest place first.
  final List<Note> notes;

  /// "Who is this, in a line": the pinned note if you can see it, otherwise
  /// the most recent visible note about them.
  final Note? line;

  int get lastChapterSeen => notes.isEmpty ? entry.chapter : notes.last.chapter;
}

class Lens {
  Lens(this.lib, this.book) {
    final world = book.world;
    worldBooks = {
      for (final b in lib.books)
        if (b.world == world) b.id: b
    };
    ribbon = Place(book.seriesIndex, book.isFinished ? Place.end : book.ribbon);

    final all = lib.notes.where((n) => worldBooks.containsKey(n.bookId)).toList()
      ..sort(_byPlace);
    visibleNotes = [for (final n in all) if (canSee(n)) n];
    foldedNotes = all.length - visibleNotes.length;

    final worldEntries = lib.entries.where((e) => e.world == world).toList();
    matcher = NameMatcher(worldEntries);

    final byEntry = <String, List<Note>>{};
    for (final n in visibleNotes) {
      for (final id in matcher.idsIn(n.text)) {
        (byEntry[id] ??= []).add(n);
      }
    }
    final views = <EntryView>[];
    var folded = 0;
    for (final e in worldEntries) {
      final notes = byEntry[e.id] ?? const <Note>[];
      final createdVisible = _originVisible(e);
      if (notes.isEmpty && !createdVisible) {
        folded++;
        continue;
      }
      final nameWords = e.name.split(RegExp(r'\s+')).toSet();
      final aliases = [
        for (final a in e.aliases)
          if (nameWords.contains(a) || notes.any((n) => n.text.contains(a))) a
      ];
      views.add(EntryView(e, notes, _lineFor(e, notes, const {}), aliases));
    }
    entries = views;
    foldedEntries = folded;
    _views = {for (final v in views) v.entry.id: v};
  }

  final Library lib;
  final Book book;
  late final Map<String, Book> worldBooks;
  late final Place ribbon;
  late final List<Note> visibleNotes;
  late final int foldedNotes;
  late final List<EntryView> entries;
  late final int foldedEntries;
  late final NameMatcher matcher;
  late final Map<String, EntryView> _views;

  EntryView? view(String entryId) => _views[entryId];

  /// "Who is this, in a line". Your pinned note if you can see it. Otherwise
  /// the latest note that is about them (their name opens it), then simply
  /// the latest note that mentions them. [skip] leaves out notes already on
  /// screen, so a recap doesn't repeat itself.
  Note? _lineFor(Entry e, List<Note> notes, Set<String> skip) {
    if (notes.isEmpty) return null;
    if (e.pinnedNoteId != null) {
      for (final n in notes) {
        if (n.id == e.pinnedNoteId) return n;
      }
    }
    final pool = notes.where((n) => !skip.contains(n.id)).toList();
    if (pool.isEmpty) return notes.last;
    for (final n in pool.reversed) {
      final first = matcher.find(n.text);
      if (first.isNotEmpty && first.first.entryId == e.id && first.first.start <= 4) {
        return n;
      }
    }
    return pool.last;
  }

  Note? lineAvoiding(EntryView v, Set<String> skip) =>
      _lineFor(v.entry, v.notes, skip);

  Place placeOf(Note n) {
    final b = worldBooks[n.bookId];
    return Place(b?.seriesIndex ?? 1, n.chapter);
  }

  /// The shield's one question. Your own book: up to the ribbon. Another
  /// book in the series: only if it comes earlier in the series. Two books
  /// sharing a number can't be ordered, so neither sees the other.
  bool canSee(Note n) => _visibleAt(n.bookId, n.chapter);

  bool _originVisible(Entry e) => _visibleAt(e.bookId, e.chapter);

  bool _visibleAt(String bookId, int chapter) {
    if (bookId == book.id) {
      return book.isFinished || chapter <= book.ribbon;
    }
    final other = worldBooks[bookId];
    if (other == null) return false;
    return other.seriesIndex < book.seriesIndex;
  }

  int _byPlace(Note a, Note b) {
    final c = placeOf(a).compareTo(placeOf(b));
    return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
  }

  /// This book's own visible notes, grouped by chapter, newest chapter first.
  List<MapEntry<int, List<Note>>> chaptersOfThisBook() {
    final groups = <int, List<Note>>{};
    for (final n in visibleNotes) {
      if (n.bookId != book.id) continue;
      (groups[n.chapter] ??= []).add(n);
    }
    final keys = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final k in keys) MapEntry(k, groups[k]!)];
  }

  int get foldedInThisBook => lib.notes
      .where((n) => n.bookId == book.id && !canSee(n))
      .length;

  /// Entries mentioned together with [entryId] in visible notes, most first.
  List<MapEntry<EntryView, int>> companions(String entryId, {int limit = 6}) {
    final counts = <String, int>{};
    final v = _views[entryId];
    if (v == null) return const [];
    for (final n in v.notes) {
      for (final id in matcher.idsIn(n.text)) {
        if (id == entryId || !_views.containsKey(id)) continue;
        counts[id] = (counts[id] ?? 0) + 1;
      }
    }
    final list = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final c in list.take(limit)) MapEntry(_views[c.key]!, c.value)
    ];
  }

  /// Entries sorted by how recently you met them in the book.
  List<EntryView> recentEntries() {
    final list = [...entries];
    list.sort((a, b) {
      final pa = a.notes.isEmpty ? null : placeOf(a.notes.last);
      final pb = b.notes.isEmpty ? null : placeOf(b.notes.last);
      if (pa == null && pb == null) return a.entry.name.compareTo(b.entry.name);
      if (pa == null) return 1;
      if (pb == null) return -1;
      return pb.compareTo(pa);
    });
    return list;
  }

  /// Search names and aliases. Aliases are matched too: you wrote them.
  List<EntryView> search(String q) {
    final query = q.trim().toLowerCase();
    if (query.isEmpty) return recentEntries();
    final scored = <MapEntry<EntryView, int>>[];
    for (final v in entries) {
      var best = -1;
      for (final n in v.names) {
        final l = n.toLowerCase();
        if (l == query) {
          best = max(best, 3);
        } else if (l.startsWith(query)) {
          best = max(best, 2);
        } else if (l.split(RegExp(r'\s+')).any((w) => w.startsWith(query))) {
          best = max(best, 1);
        } else if (l.contains(query)) {
          best = max(best, 0);
        }
      }
      if (best >= 0) scored.add(MapEntry(v, best));
    }
    scored.sort((a, b) => b.value != a.value
        ? b.value.compareTo(a.value)
        : b.key.notes.length.compareTo(a.key.notes.length));
    return [for (final s in scored) s.key];
  }

  /// Notes whose text contains [q], for "where did I write about the ring?".
  List<Note> searchNotes(String q) {
    final query = q.trim().toLowerCase();
    if (query.length < 2) return const [];
    return visibleNotes.reversed
        .where((n) => n.text.toLowerCase().contains(query))
        .take(30)
        .toList();
  }
}

/// "Previously, in…" built from your own notes, with no AI.
class Recap {
  Recap(this.fromChapter, this.toChapter, this.notes, this.faces);
  final int fromChapter;
  final int toChapter;
  final List<Note> notes;
  final List<EntryView> faces;

  static Recap? build(Lens lens, {int chapters = 2, int maxNotes = 6}) {
    final groups = lens.chaptersOfThisBook();
    if (groups.isEmpty) return null;
    final recent = groups.take(chapters).toList();
    final notes = <Note>[
      for (final g in recent.reversed) ...g.value,
    ];
    final shown = notes.length > maxNotes
        ? notes.sublist(notes.length - maxNotes)
        : notes;

    // The people you'll need: most mentioned across the last few chapters.
    final window = groups.take(chapters + 1).expand((g) => g.value);
    final counts = <String, int>{};
    for (final n in window) {
      for (final id in lens.matcher.idsIn(n.text)) {
        if (lens.view(id) == null) continue;
        counts[id] = (counts[id] ?? 0) + 1;
      }
    }
    final top = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Recap(
      recent.last.key,
      recent.first.key,
      shown,
      [for (final t in top.take(4)) lens.view(t.key)!],
    );
  }
}
