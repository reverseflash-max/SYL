// Notes from the version before the map become people with ties.
//
// The old notes already say it in words: "Gimli, ally of Aragorn", "Vin: She
// can use allomancy". So the reader that understands what you type today
// reads the old notes too.

import 'model.dart';
import 'understand.dart';

bool needsMigration(Map<String, Object?> raw) => ((raw['schema'] as num?) ?? 1) < 3;

void migrate(Library lib) {
  for (final n in lib.notes) {
    final book = lib.book(n.bookId);
    if (book == null) continue;
    final cast = lib.people.where((p) => p.world == book.world).toList();
    final r = understand(n.text, cast);
    final ids = {for (final w in r.people) if (w.id != null) w.id!};
    n.people = ids.toList();

    // "Vin: She can use allomancy" is what we know about Vin. The first such
    // line introduces them.
    final colon = n.text.indexOf(': ');
    if (colon > 0) {
      final who = cast
          .where((p) => p.name.toLowerCase() == n.text.substring(0, colon).trim().toLowerCase())
          .firstOrNull;
      if (who != null) {
        n.text = n.text.substring(colon + 2).trim();
        n.people = {who.id, ...n.people}.toList();
        if (who.about.isEmpty) who.about = n.text;
      }
    }
    for (final t in r.ties) {
      final a = t.a.id, b = t.b.id;
      if (a == null || b == null) continue;
      if (lib.ties.any((x) => x.joins(a, b))) continue;
      lib.ties.add(Tie(
          id: newId('t'),
          a: a,
          b: b,
          states: [TieState(bookId: n.bookId, chapter: n.chapter, type: t.type, label: t.label)]));
    }
    for (final w in r.people) {
      if (w.died && w.id != null) {
        final p = lib.person(w.id);
        p?.diedBook ??= n.bookId;
        p?.diedChapter ??= n.chapter;
      }
    }
  }
}
