// The map's view of a book: who is in it and how they stand, either now or
// at an earlier chapter.
//
// "Now" shows everything you've added to this book, always. You wrote it, so
// it can't spoil you. Going back to chapter 5 shows the map as it stood
// after chapter 5. In a series, earlier books count as already read, and
// later books stay on their own shelf.

import 'looks.dart';
import 'model.dart';
import 'relations.dart';

class LiveTie {
  LiveTie(this.tie, this.now, this.before);
  final Tie tie;
  final TieState now;

  /// Earlier states, oldest first: "was her master".
  final List<TieState> before;
}

class Cast {
  Cast(this.lib, this.book, {this.asOf}) {
    _books = {for (final b in lib.books) b.id: b};
    for (final p in lib.people) {
      if (p.world == book.world && _seen(p.bookId, p.chapter)) people.add(p);
    }
    final ids = {for (final p in people) p.id: p};
    for (final t in lib.ties) {
      if (!ids.containsKey(t.a) || !ids.containsKey(t.b)) continue;
      final past = [for (final s in t.states) if (_seen(s.bookId, s.chapter)) s];
      if (past.isEmpty) continue;
      past.sort((x, y) => _order(x.bookId, x.chapter).compareTo(_order(y.bookId, y.chapter)));
      final live = LiveTie(t, past.last, past.sublist(0, past.length - 1));
      ties.add(live);
      (_of[t.a] ??= []).add(live);
      (_of[t.b] ??= []).add(live);
    }
    for (final n in lib.notes) {
      final b = _books[n.bookId];
      if (b == null || b.world != book.world || !_seen(n.bookId, n.chapter)) continue;
      notes.add(n);
      for (final p in n.people) {
        (_notes[p] ??= []).add(n);
      }
    }
    int byStory(Note a, Note b) {
      final c = _order(a.bookId, a.chapter).compareTo(_order(b.bookId, b.chapter));
      return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
    }

    notes.sort(byStory);
    for (final l in _notes.values) {
      l.sort(byStory);
    }
  }

  final Library lib;
  final Book book;

  /// Null means now.
  final int? asOf;
  late final Map<String, Book> _books;
  final List<Person> people = [];
  final List<LiveTie> ties = [];
  final List<Note> notes = [];
  final Map<String, List<LiveTie>> _of = {};
  final Map<String, List<Note>> _notes = {};
  final Map<String, Look> _looks = {};

  int _order(String bookId, int chapter) => (_books[bookId]?.seriesIndex ?? 0) * 100000 + chapter;

  bool _seen(String bookId, int chapter) {
    if (bookId == book.id) return asOf == null || chapter <= asOf!;
    final b = _books[bookId];
    return b == null || b.seriesIndex < book.seriesIndex;
  }

  List<LiveTie> tiesOf(String id) => _of[id] ?? const [];
  List<Note> notesOf(String id) => _notes[id] ?? const [];
  Person? person(String id) => people.where((p) => p.id == id).firstOrNull;

  /// First names only, unless two people here share one: "Tomas Venn" and
  /// "Tomas Miro" keep both names, whichever of them you have met.
  String short(Person p) {
    if (_shared == null) {
      final seen = <String, String>{};
      _shared = {};
      for (final x in lib.people) {
        if (x.world != book.world) continue;
        final s = shortName(x.name);
        if ((seen[s] ??= x.id) != x.id) _shared!.add(s);
      }
    }
    final s = shortName(p.name);
    return _shared!.contains(s) ? p.name : s;
  }

  Set<String>? _shared;

  bool isDead(Person p) => p.diedBook != null && _seen(p.diedBook!, p.diedChapter ?? 0);

  Look look(Person p) => _looks[p.id] ??= () {
        // Notes that are only about this one person can describe them too.
        final own = [for (final n in notesOf(p.id)) if (n.people.length == 1) n.text].join(' ');
        return lookFor(p, words: own, dead: isDead(p));
      }();

  /// 0.8 for a passer-by to 1.35 for whoever the story hangs on.
  double weight(Person p) {
    final w = tiesOf(p.id).length + notesOf(p.id).length * .5;
    return (.82 + w * .065).clamp(.82, 1.35);
  }

  List<String> get groups {
    final n = <String, int>{};
    for (final p in people) {
      if (p.group.isNotEmpty) n[p.group] = (n[p.group] ?? 0) + 1;
    }
    return n.keys.toList()..sort((a, b) => n[b]!.compareTo(n[a]!));
  }

  /// The last chapter anything was added in.
  int get lastChapter {
    var c = book.chapter;
    for (final p in people) {
      if (p.bookId == book.id && p.chapter > c) c = p.chapter;
    }
    return c;
  }

  /// People matching what's typed, best first.
  List<Person> find(String q) {
    final l = q.trim().toLowerCase();
    if (l.isEmpty) {
      return [...people]..sort((a, b) => weight(b).compareTo(weight(a)));
    }
    int score(Person p) {
      var best = 0;
      for (final n in p.allNames) {
        final x = n.toLowerCase();
        if (x == l) return 100;
        if (x.startsWith(l)) best = best < 80 ? 80 : best;
        if (x.split(' ').any((w) => w.startsWith(l)) && best < 60) best = 60;
        if (x.contains(l) && best < 40) best = 40;
      }
      if (best == 0) {
        if (p.about.toLowerCase().contains(l) || p.group.toLowerCase().contains(l)) return 25;
        if (notesOf(p.id).any((n) => n.text.toLowerCase().contains(l))) return 10;
      }
      return best;
    }

    final hits = [for (final p in people) (p, score(p))].where((x) => x.$2 > 0).toList()
      ..sort((a, b) {
        final c = b.$2.compareTo(a.$2);
        return c != 0 ? c : weight(b.$1).compareTo(weight(a.$1));
      });
    return [for (final h in hits) h.$1];
  }
}
