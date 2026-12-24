// "Who is this again?" The question the whole app exists for, so it answers
// before you've finished typing.

import 'package:material_ui/material_ui.dart';

import '../core/cast.dart';
import '../core/model.dart';
import '../core/relations.dart';
import 'face.dart';
import 'theme.dart';
import 'widgets.dart';

class FindPage extends StatefulWidget {
  const FindPage({super.key, required this.bookId, this.asOf, this.title = 'Who is it?', this.except = const {}});
  final String bookId;
  final int? asOf;
  final String title;
  final Set<String> except;
  @override
  State<FindPage> createState() => _FindPageState();
}

class _FindPageState extends State<FindPage> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final b = store.lib.book(widget.bookId);
    if (b == null) return const SizedBox.shrink();
    final cast = store.cast(b, asOf: widget.asOf);
    final hits = [for (final x in cast.find(_q.text)) if (!widget.except.contains(x.id)) x];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          PageTop(widget.title),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Field(
              controller: _q,
              hint: 'A name, or what you remember: "innkeeper"',
              autofocus: true,
              onChanged: (_) => setState(() {}),
              action: TextInputAction.search,
              onSubmit: (_) {
                if (hits.isNotEmpty) Navigator.pop(context, hits.first.id);
              },
            ),
          ),
          Expanded(
            child: hits.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text('Nobody like that on the map yet.', style: text(20, color: p.ink)),
                  )
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(8, 0, 8, 24 + MediaQuery.of(context).padding.bottom),
                    itemCount: hits.length,
                    itemBuilder: (_, i) =>
                        _Row(cast: cast, person: hits[i], onTap: () => Navigator.pop(context, hits[i].id)),
                  ),
          ),
        ]),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.cast, required this.person, required this.onTap});
  final Cast cast;
  final Person person;
  final VoidCallback onTap;

  /// Their own words first; failing that, the tie that says the most.
  String get _line {
    if (person.about.isNotEmpty) return person.about;
    final ties = [...cast.tiesOf(person.id)]..sort((a, b) => a.now.type.index.compareTo(b.now.type.index));
    for (final t in ties) {
      final o = cast.person(t.tie.other(person.id));
      if (o == null) continue;
      if (t.now.label == 'seen with') return 'Often in the same scenes as ${o.name}';
      final a = t.tie.a == person.id;
      return tieSentence(t.now.label, a ? person.name : o.name, a ? o.name : person.name);
    }
    final n = cast.notesOf(person.id);
    return n.isEmpty ? 'Met in chapter ${person.chapter}' : n.last.text;
  }

  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final aka = person.aliases.where((a) => !person.name.contains(a)).join(', ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(children: [
          Face(cast.look(person), kind: person.kind, size: 62),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(aka.isEmpty ? person.name : '${person.name}, or $aka', style: sign(22, color: p.ink)),
              Text(_line, maxLines: 2, overflow: TextOverflow.ellipsis, style: text(17.5, color: p.ink, height: 1.22)),
            ]),
          ),
        ]),
      ),
    );
  }
}
