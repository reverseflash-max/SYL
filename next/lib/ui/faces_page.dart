// How words turn into a face. Type them, or tap them and watch: every tile is
// drawn on the face you're making, by the same code that draws the map.

import 'package:material_ui/material_ui.dart';

import '../core/looks.dart';
import '../core/model.dart';
import 'face.dart';
import 'theme.dart';
import 'widgets.dart';

typedef FaceWords = ({String words, Map<String, int> look});

/// The words the drawing listens for, and the part of the face each one moves.
const faceWords = [
  ('Hair colour', ['hairColor'], ['black hair', 'brown hair', 'red hair', 'blond hair', 'grey hair', 'white hair', 'blue hair', 'green hair']),
  ('Hair', ['hair'], ['short hair', 'long hair', 'curly', 'braids', 'bun', 'spiky', 'bald']),
  ('Beard', ['beard'], ['beard', 'long beard', 'stubble', 'moustache', 'goatee']),
  ('What they do', ['head', 'beard'], ['thief', 'soldier', 'king', 'princess', 'wizard', 'gentleman', 'gardener', 'nurse']),
  ('Something you notice', ['extra'], ['glasses', 'scar', 'eyepatch', 'mask']),
  ('Build', ['shape'], ['thin', 'stout', 'strong']),
  ('Age and skin', ['skin', 'hairColor'], ['old', 'pale', 'dark skin']),
  ('Not quite human', ['skin', 'shape', 'hair', 'beard'], ['elf', 'dwarf', 'goblin', 'ghost', 'robot']),
];

class FacesPage extends StatefulWidget {
  const FacesPage({super.key, this.name = '', this.words = '', this.look = const {}, this.forSomeone = false});
  final String name, words;
  final Map<String, int> look;

  /// Opened while adding or editing someone: the words go back to them.
  final bool forSomeone;
  @override
  State<FacesPage> createState() => _FacesPageState();
}

class _FacesPageState extends State<FacesPage> {
  late final _words = TextEditingController(text: widget.words.isEmpty && !widget.forSomeone ? 'thief, red hair' : widget.words)
    ..addListener(() => setState(() {}));
  late final Map<String, int> _look = {...widget.look};

  String get _name => widget.name.isEmpty ? 'Vin' : widget.name;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  static List<String> _parts(String s) => [for (final x in s.split(',')) if (x.trim().isNotEmpty) x.trim()];

  bool _on(String w) => _parts(_words.text).any((x) => x.toLowerCase() == w);

  /// The text with [w] in it, instead of anything else from the same row.
  String _with(String w, List<String> row) {
    final kept = [for (final x in _parts(_words.text)) if (!row.contains(x.toLowerCase())) x];
    return (_on(w) ? kept : [...kept, w]).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    Look draw(String words, [List<String> parts = const []]) => buildLook(
        _name, Kind.person, words, {for (final e in _look.entries) if (!parts.contains(e.key)) e.key: e.value});
    final face = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Face(draw(_words.text), size: 124),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Field(
                        controller: _words,
                        label: widget.name.isEmpty ? 'Type anything' : 'What you know about ${widget.name}',
                        hint: 'old wizard, long white beard',
                        lines: 2,
                      ),
                    ),
                  ]),
                );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          PageTop('Drawing with words', close: widget.forSomeone),
          Expanded(
            child: Narrow(
              fill: true,
              child: LayoutBuilder(builder: (context, box) {
                // The face stays in sight while you pick, if there's room for both.
                final roomy = box.maxHeight > 470;
                return Column(children: [
                if (roomy) face,
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 40), children: [
                    if (!roomy) face,
                    Text('SYL draws from the words you use. Write them however you like: “an old man with a grey beard” works as well as “old, grey beard”.',
                        style: text(18.5, color: p.ink)),
                    for (final (title, parts, row) in faceWords) ...[
                      const SizedBox(height: 18),
                      Label(title),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final w in row)
                          _Tile(
                            word: w,
                            on: _on(w),
                            look: draw(_on(w) ? _words.text : _with(w, row), parts),
                            onTap: () {
                              _look.removeWhere((k, _) => parts.contains(k));
                              _words.text = _with(w, row);
                            },
                          ),
                      ]),
                    ],
                    const SizedBox(height: 26),
                    Text('Places and things', style: sign(27, color: p.ink)),
                    const SizedBox(height: 6),
                    Text('These follow words too: “a ruined castle”, “the inn by the river”, “a magic ring”.', style: text(18.5, color: p.ink)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final w in const ['inn', 'castle', 'forest', 'mountain', 'ship', 'town', 'cave'])
                        _Tile(word: w, look: buildLook('x', Kind.place, w, const {}), kind: Kind.place),
                      for (final w in const ['ring', 'sword', 'letter', 'key', 'book'])
                        _Tile(word: w, look: buildLook('x', Kind.thing, w, const {}), kind: Kind.thing),
                    ]),
                    const SizedBox(height: 26),
                    Text('Good to know', style: sign(27, color: p.ink)),
                    const SizedBox(height: 6),
                    for (final s in const [
                      'You never have to describe anyone. A name alone gets a face, and the same name always gets the same one.',
                      'A note that is only about one person can change their face too. Write “Vin cut her hair short” and it’s short.',
                      'If the words don’t get it right, open the person, tap Edit, and pick each part by hand. What you pick by hand wins.',
                    ])
                      Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(s, style: text(18.5, color: p.ink))),
                  ]),
                ),
                ]);
              }),
            ),
          ),
          if (widget.forSomeone)
            SaveBar(label: 'Use this face', onTap: () => Navigator.pop(context, (words: _words.text.trim(), look: _look))),
        ]),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.word, required this.look, this.on = false, this.onTap, this.kind = Kind.person});
  final String word;
  final Look look;
  final bool on;
  final VoidCallback? onTap;
  final Kind kind;
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final body = SizedBox(
      width: 82,
      child: Column(children: [
        const SizedBox(height: 6),
        Face(look, kind: kind, size: 64),
        Padding(
          padding: const EdgeInsets.fromLTRB(3, 3, 3, 6),
          child: Text(word,
              textAlign: TextAlign.center, style: text(16, weight: FontWeight.w700, color: on ? p.ground : p.ink, height: 1.1)),
        ),
      ]),
    );
    return Semantics(
      button: onTap != null,
      selected: on,
      child: Material(
        color: on ? p.ink : (onTap == null ? p.land : p.field),
        shape: Cut(word.length + 2, 4),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? body : InkWell(onTap: onTap, child: body),
      ),
    );
  }
}
