// The reading year, counted in people.
//
// Everyone you met this year, in every book, stands for one group photo:
// January at the back, the newest arrivals in front.

import 'cast.dart';
import 'looks.dart';
import 'model.dart';

/// Reading at 1 AM still belongs to the evening before.
DateTime eveningOf(DateTime t) {
  final s = t.toLocal().subtract(const Duration(hours: 4));
  return DateTime(s.year, s.month, s.day);
}

class Guest {
  Guest(this.person, this.book, this.look, this.weight, this.ties, this.enemies);
  final Person person;
  final Book book;
  final Look look;
  final double weight;
  final int ties, enemies;
}

class ReadingYear {
  ReadingYear(Library lib, this.year) {
    final seen = <String>{};
    for (final b in lib.books) {
      final cast = Cast(lib, b);
      for (final p in cast.people) {
        if (p.kind != Kind.person || p.bookId != b.id || p.metAt.year != year || !seen.add(p.id)) continue;
        final ties = cast.tiesOf(p.id);
        guests.add(Guest(p, b, cast.look(p), cast.weight(p), ties.length,
            ties.where((t) => t.now.type == TieType.enemy).length));
      }
    }
    guests.sort((a, b) {
      final c = a.person.metAt.compareTo(b.person.metAt);
      return c != 0 ? c : a.person.id.compareTo(b.person.id);
    });
    final days = <DateTime>{};
    for (final e in lib.events) {
      final d = eveningOf(e.at);
      if (d.year != year || e.chapters <= 0) continue;
      chapters += e.chapters;
      days.add(d);
    }
    evenings = days.length;
    finished = lib.books.where((b) => b.isFinished && b.finishedAt?.year == year).toList()
      ..sort((a, b) => a.finishedAt!.compareTo(b.finishedAt!));
  }

  final int year;
  final List<Guest> guests = [];
  int chapters = 0;
  late final int evenings;
  late final List<Book> finished;

  int get dead => guests.where((g) => g.look.dead).length;
  Guest? _top(int Function(Guest) by, int atLeast) {
    Guest? best;
    for (final g in guests) {
      if (by(g) >= atLeast && (best == null || by(g) > by(best))) best = g;
    }
    return best;
  }

  Guest? get knowsEveryone => _top((g) => g.ties, 3);
  Guest? get mostHated => _top((g) => g.enemies, 2);
}
