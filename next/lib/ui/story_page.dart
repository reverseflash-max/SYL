// The contents page: the book so far, chapter by chapter, in the reader's own
// words. Who turned up, what changed between people, what was noted down.

import 'package:material_ui/material_ui.dart';

import '../core/cast.dart';
import '../core/model.dart';
import '../core/relations.dart';
import 'face.dart';
import 'happened_page.dart';
import 'theme.dart';
import 'widgets.dart';

/// Closes with a person's id, or with the chapter to look back at.
class StoryPage extends StatelessWidget {
  const StoryPage({super.key, required this.bookId});
  final String bookId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final b = store.lib.book(bookId);
    if (b == null) return const SizedBox.shrink();
    final cast = store.cast(b);
    final chapters = _chapters(b, cast);
    return Scaffold(
      backgroundColor: p.sheet,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          const PageTop('The story so far'),
          Expanded(
            child: Narrow(
              fill: true,
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 40 + MediaQuery.of(context).padding.bottom),
                itemCount: chapters.length + 1,
                itemBuilder: (context, i) => i == 0 ? _title(context, b, chapters.isEmpty) : _chapter(context, b, cast, chapters[i - 1]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _title(BuildContext context, Book b, bool empty) {
    final p = Paper.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 26),
      child: Column(children: [
        Text(b.title, textAlign: TextAlign.center, style: sign(38, color: p.ink)),
        if (b.author.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(b.author, textAlign: TextAlign.center, style: text(19, color: p.ink)),
        ],
        if (b.isFinished) ...[
          const SizedBox(height: 6),
          Text(
              'Finished${b.finishedAt == null ? '' : ' in ${_months[b.finishedAt!.month - 1]} ${b.finishedAt!.year}'}.'
              '${b.rating == null ? '' : ' How it was: ${_said[b.rating!.clamp(1, 5) - 1]}.'}',
              textAlign: TextAlign.center,
              style: text(18, color: p.ink)),
        ],
        const SizedBox(height: 18),
        Container(width: 64, height: 5, color: p.ground),
        if (empty) ...[
          const SizedBox(height: 40),
          Text('Nothing here yet. Everyone you add and every note you make gets written down under its chapter.',
              textAlign: TextAlign.center, style: text(20, color: p.ink)),
        ],
      ]),
    );
  }

  static List<_Chapter> _chapters(Book b, Cast cast) {
    final by = <int, _Chapter>{};
    _Chapter at(int n) => by[n] ??= _Chapter(n);
    for (final x in cast.people) {
      if (x.bookId == b.id) at(x.chapter).met.add(x);
      if (x.diedBook == b.id && x.diedChapter != null) at(x.diedChapter!).died.add(x);
    }
    for (final t in cast.ties) {
      final all = [...t.before, t.now];
      for (final (i, s) in all.indexed) {
        if (s.bookId != b.id || s.label == 'seen with' || s.label.trim().isEmpty && s.type == TieType.met) continue;
        at(s.chapter).ties.add((t.tie, s, i > 0));
      }
    }
    for (final n in cast.notes) {
      if (n.bookId == b.id) at(n.chapter).notes.add(n);
    }
    // A chapter with a name is worth a line even when nothing was noted.
    for (var n = 1; n <= b.chapter && n <= b.chapterNames.length; n++) {
      if (b.chapterName(n).isNotEmpty) at(n);
    }
    return by.values.toList()..sort((a, c) => a.n.compareTo(c.n));
  }

  Widget _chapter(BuildContext context, Book b, Cast cast, _Chapter c) {
    final p = Paper.of(context);
    String short(String id) => switch (cast.person(id)) { final x? => cast.short(x), _ => '?' };
    final name = b.chapterName(c.n);
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(name.isEmpty ? 'Chapter ${c.n}' : '${c.n}. $name', style: sign(27, color: p.ink)),
            ),
          ),
          if (c.met.isNotEmpty || c.ties.isNotEmpty)
            IconButton(
              tooltip: 'See the map after chapter ${c.n}',
              icon: Icon(Icons.history_sharp, color: p.ink, size: 25),
              onPressed: () => Navigator.pop(context, c.n),
            ),
        ]),
        if (c.met.isNotEmpty)
          Wrap(children: [
            for (final x in c.met)
              Semantics(
                button: true,
                label: 'You met ${x.name}',
                excludeSemantics: true,
                child: InkWell(
                  onTap: () => Navigator.pop(context, x.id),
                  child: SizedBox(
                    width: 78,
                    child: Column(children: [
                      const SizedBox(height: 6),
                      Face(cast.look(x), kind: x.kind, size: 62, edge: p.field),
                      Text(cast.short(x),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text(15.5, weight: FontWeight.w700, color: p.ink)),
                      const SizedBox(height: 4),
                    ]),
                  ),
                ),
              ),
          ]),
        for (final (tie, s, changed) in c.ties)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              TieLine(s.type, width: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                    '${changed ? 'Now ' : ''}${tieSentence(s.label, short(tie.a), short(tie.b))}',
                    style: text(18, weight: FontWeight.w700, color: p.tie(s.type))),
              ),
            ]),
          ),
        for (final x in c.died)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${x.name} died.', style: text(18, weight: FontWeight.w700, color: p.ink)),
          ),
        for (final n in c.notes)
          InkWell(
            onTap: () => openPage<Object>(context, b.hue, HappenedPage(bookId: b.id, noteId: n.id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: SizedBox(width: double.infinity, child: Text(n.text, style: text(19.5, color: p.ink, height: 1.4))),
            ),
          ),
      ]),
    );
  }
}

const _said = ['awful', 'not for me', 'fine', 'really good', 'loved it'];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

class _Chapter {
  _Chapter(this.n);
  final int n;
  final List<Person> met = [], died = [];
  final List<(Tie, TieState, bool)> ties = [];
  final List<Note> notes = [];
}
