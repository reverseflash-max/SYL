// A big fantasy novel's worth of people, met over forty chapters.

import 'dart:math';

import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/store.dart';

const _first = ['Ar', 'Bel', 'Cor', 'Da', 'El', 'Fen', 'Gar', 'Hal', 'Il', 'Jor', 'Kel', 'Lo', 'Mar', 'Nim', 'Or', 'Per'];
const _last = ['anna', 'dric', 'mund', 'wyn', 'eth', 'ias'];
const _groups = ['House Vane', 'The Watch', 'The Circle', 'Smugglers', 'The Court', 'Riverfolk', 'The Order of Ash', 'Northmen', 'Players'];
const _about = ['old wizard, grey beard', 'thief, red hair', 'soldier', 'queen, blond hair', 'scar, black hair', 'bald, stout', 'elf', '', ''];

/// Adds [n] people one at a time, the way a reader does.
Book bigBook(Store s, int n) {
  final r = Random(4);
  final b = s.addBook(title: 'The Long War of the Nine Houses', author: 'A. Writer', chapters: 42, hue: 3);
  final all = <Person>[];
  for (var i = 0; i < n; i++) {
    // A third of the cast turns up early, as they do.
    final ch = i < n ~/ 3 ? 1 + i ~/ 4 : 7 + (i - n ~/ 3) * 34 ~/ (n * 2 ~/ 3);
    s.setChapter(b, ch, log: false);
    final p = s.addPerson(b, '${_first[i % 16]}${_last[(i ~/ 16 + i) % 6]}${i >= 48 ? ' ${_first[i % 7]}' : ''}',
        about: _about[r.nextInt(_about.length)], group: r.nextInt(6) == 0 ? '' : _groups[min(r.nextInt(9), r.nextInt(12))]);
    for (var k = 0; k < 1 + r.nextInt(2) && all.isNotEmpty; k++) {
      // Most ties go to the few people the story hangs on.
      final o = r.nextBool() ? all[r.nextInt(min(6, all.length))] : all[r.nextInt(all.length)];
      final kind = r.nextInt(6);
      if (o.id != p.id && s.tieBetween(p.id, o.id) == null) {
        s.connect(b, p, o, TieType.values[kind], const ['cousin', 'loves', 'friend', 'works for', 'hates', 'met'][kind]);
      }
    }
    all.add(p);
    s.arrange(b);
  }
  return b;
}
