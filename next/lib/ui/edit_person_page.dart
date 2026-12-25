import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';

import '../core/looks.dart';
import '../core/model.dart';
import '../core/understand.dart';
import 'add_person_page.dart' show kindName;
import 'chapter_sheet.dart';
import 'face.dart';
import 'faces_page.dart';
import 'find_page.dart';
import 'theme.dart';
import 'widgets.dart';

class EditPersonPage extends StatefulWidget {
  const EditPersonPage({super.key, required this.bookId, required this.personId, this.half});
  final String bookId, personId;

  /// Half changed, then left.
  final HalfEdit? half;
  @override
  State<EditPersonPage> createState() => _EditPersonPageState();
}

typedef HalfEdit = ({String name, String aka, String about, String group, Map<String, int> look, Kind kind, int? died, int met});

class _EditPersonPageState extends State<EditPersonPage> {
  final _name = TextEditingController(), _aka = TextEditingController();
  final _about = TextEditingController(), _group = TextEditingController();
  Map<String, int> _look = {};
  Kind _kind = Kind.person;
  int? _died;
  int _met = 1;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final x = StoreScope.read(context).lib.person(widget.personId);
    if (x == null) return;
    _name.text = x.name;
    _aka.text = x.aliases.join(', ');
    _about.text = x.about;
    _group.text = x.group;
    _look = {...x.look};
    _kind = x.kind;
    _died = x.diedChapter;
    _met = x.chapter;
    _was = _now;
    if (widget.half case final h?) {
      _name.text = h.name;
      _aka.text = h.aka;
      _about.text = h.about;
      _group.text = h.group;
      _look = {...h.look};
      _kind = h.kind;
      _died = h.died;
      _met = h.met;
    }
    for (final c in [_name, _aka, _about, _group]) {
      c.addListener(() => setState(() {}));
    }
  }

  HalfEdit get _now => (
        name: _name.text, aka: _aka.text, about: _about.text, group: _group.text, look: {..._look}, kind: _kind, died: _died, met: _met, //
      );
  late HalfEdit _was;
  bool get _changed =>
      (_now.name, _now.aka, _now.about, _now.group, _now.kind, _now.died, _now.met) !=
          (_was.name, _was.aka, _was.about, _was.group, _was.kind, _was.died, _was.met) ||
      !mapEquals(_look, _was.look);

  @override
  void dispose() {
    for (final c in [_name, _aka, _about, _group]) {
      c.dispose();
    }
    super.dispose();
  }

  /// One part of the portrait: every option, drawn on this very face.
  Widget _part(String title, String key, List<String> names, int now) {
    final p = Paper.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Label(title),
        const SizedBox(height: 6),
        SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: names.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) => Semantics(
              button: true,
              selected: now == i,
              label: names[i],
              child: Material(
                color: now == i ? p.ink : p.field,
                shape: Cut(i + 3, 4),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() => _look[key] = i),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
                    child: Face(buildLook(_name.text, _kind, _about.text, {..._look, key: i}), kind: _kind, size: 76),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final b = store.lib.book(widget.bookId);
    final x = store.lib.person(widget.personId);
    if (b == null || x == null) return const SizedBox.shrink();
    final cast = store.cast(b);
    final l = buildLook(_name.text, _kind, _about.text, _look, dead: _died != null);
    final groups = [for (final g in cast.groups) if (g != _group.text) g].take(8);

    void save() {
      final name = tidyName(_name.text);
      final about = _about.text.trim(), before = x.about;
      store.asOne(() {
        store.updatePerson(x, (x) => x
          ..name = name
          ..aliases = [for (final a in _aka.text.split(',')) if (a.trim().isNotEmpty) a.trim()]
          ..about = about
          ..group = _group.text.trim()
          ..look = _look
          ..kind = _kind
          ..chapter = _met
          ..diedBook = _died == null ? null : (x.diedBook ?? b.id)
          ..diedChapter = _died);
        if (about != before && about.isNotEmpty) {
          // Only ties to people already here: editing shouldn't add strangers.
          final r = store.read(b, about, subject: name, subjectId: x.id);
          store.saveReading(b, r, subject: x, skip: {for (final w in r.people.skip(1)) if (w.isNew) w});
        }
      });
      if (_changed) showSlip(context, '$name is changed.', onUndo: store.undo);
      Navigator.pop(context);
    }

    return KeepsWords(
      typed: _changed,
      again: () => EditPersonPage(bookId: widget.bookId, personId: widget.personId, half: _now),
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            PageTop('Edit ${cast.short(x)}', close: true),
            Expanded(
              child: Narrow(
                fill: true,
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Face(l, kind: _kind, size: 112),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Field(controller: _name, label: 'Name', style: sign(28, color: p.ink), caps: TextCapitalization.words),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  Field(controller: _about, label: 'Who they are', hint: 'old wizard, grey beard, knows more than he says', lines: 2),
                  if (_kind == Kind.person)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10)),
                        onPressed: () async {
                          final r = await openPage<FaceWords>(context, b.hue,
                              FacesPage(name: tidyName(_name.text), words: _about.text, look: _look, forSomeone: true));
                          if (r == null || !mounted) return;
                          setState(() => _look = {...r.look});
                          _about.text = r.words;
                        },
                        icon: Icon(Icons.face_sharp, color: p.ink),
                        label: Text('See which words draw what', style: sign(20, color: p.ink)),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Field(controller: _aka, label: 'Other names', hint: 'Strider, Aragorn', caps: TextCapitalization.words),
                  const SizedBox(height: 14),
                  Field(controller: _group, label: 'Belongs with', hint: "Kelsier's crew"),
                  if (groups.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Wrap(spacing: 7, runSpacing: 7, children: [
                      for (final g in groups) Pick(g, on: false, onTap: () => _group.text = g),
                    ]),
                  ],
                  const SizedBox(height: 16),
                  Wrap(spacing: 7, runSpacing: 7, children: [
                    for (final k in Kind.values) Pick(kindName(k), on: _kind == k, onTap: () => setState(() => _kind = k)),
                  ]),
                  const SizedBox(height: 12),
                  Wrap(spacing: 7, runSpacing: 7, children: [
                    Pick('Met in chapter $_met', on: false, onTap: () async {
                      final c = await openSheet<int>(context, ChapterPicker(book: b, value: _met));
                      if (c != null) setState(() => _met = c);
                    }),
                    if (_kind == Kind.person)
                      Pick(_died == null ? 'Alive, as far as you know' : 'Died in chapter $_died', on: _died != null, onTap: () async {
                        if (_died != null) return setState(() => _died = null);
                        final c = await openSheet<int>(context, ChapterPicker(book: b, value: b.now));
                        if (c != null) setState(() => _died = c);
                      }),
                  ]),
                  if (_kind == Kind.person) ...[
                    _part('Hair', 'hair', const ['Bald', 'Cropped', 'Side parting', 'Bob', 'Long', 'Curls', 'Bun', 'Spikes', 'Braids', 'Fringe', 'Waves'], l.hair.index),
                    _part('Hair colour', 'hairColor', hairNames, l.hairColor),
                    _part('Skin', 'skin', skinNames, l.skin),
                    _part('Beard', 'beard', const ['None', 'Stubble', 'Beard', 'Long beard', 'Moustache', 'Goatee'], l.beard.index),
                    _part('On their head', 'head', const ['Nothing', 'Crown', 'Pointed hat', 'Hood', 'Helmet', 'Cap', 'Top hat', 'Bonnet', 'Circlet'], l.head.index),
                    _part('Something else', 'extra', const ['Nothing', 'Glasses', 'Eyepatch', 'Scar', 'Mask'], l.extra.index),
                    _part('Face', 'shape', const ['Oval', 'Round', 'Long', 'Square', 'Heart'], l.shape.index),
                    _part('Clothes', 'clothes', const ['Teal', 'Red', 'Gold', 'Green', 'Plum', 'Black'], l.clothes),
                  ] else
                    _part('Picture', 'sign', [for (final s in Sign.values) s.name], l.sign.index),
                  if (_look.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Slab('Draw from the words again', size: 19, onTap: () => setState(() => _look = {})),
                  ],
                  const SizedBox(height: 26),
                  Slab('Same person as someone else', size: 19, onTap: () async {
                    final nav = Navigator.of(context);
                    final id = await openPage<String>(
                        context, b.hue, FindPage(bookId: b.id, title: 'Same person as', except: {x.id}));
                    final other = store.lib.person(id);
                    if (other == null || !context.mounted) return;
                    store.merge(x, other);
                    showSlip(context, '${other.name} and ${x.name} are one person now.', onUndo: store.undo);
                    nav.pop();
                  }),
                  const SizedBox(height: 8),
                  Slab('Take ${cast.short(x)} off the map', size: 19, ink: p.enemy, onTap: () {
                    final nav = Navigator.of(context);
                    store.deletePerson(x);
                    showSlip(context, '${x.name} is off the map.', onUndo: store.undo);
                    nav.pop();
                  }),
                ]),
              ),
            ),
            SaveBar(label: 'Save', onTap: tidyName(_name.text).isEmpty ? null : save),
          ]),
        ),
      ),
    );
  }
}
