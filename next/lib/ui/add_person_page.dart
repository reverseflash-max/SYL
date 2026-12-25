// You just met someone. A name is enough; everything else is a bonus.

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/cast.dart';
import '../core/looks.dart';
import '../core/model.dart';
import '../core/relations.dart';
import '../core/store.dart';
import '../core/understand.dart';
import '../platform/page_reader.dart';
import 'face.dart';
import 'faces_page.dart';
import 'theme.dart';
import 'tie_sheet.dart';
import 'widgets.dart';

class AddPersonPage extends StatefulWidget {
  const AddPersonPage({super.key, required this.bookId, this.name, this.tieTo, this.half});
  final String bookId;
  final String? name;

  /// Half filled in, then left.
  final HalfPerson? half;

  /// Someone they're connected to from the start.
  final String? tieTo;
  @override
  State<AddPersonPage> createState() => _AddPersonPageState();
}

typedef HalfPerson = ({String name, String about, Kind kind, String group, String? tieTo, TieType type, String label, Set<String> skip});

class _AddPersonPageState extends State<AddPersonPage> {
  late final _name = TextEditingController(text: widget.half?.name ?? widget.name);
  late final _about = TextEditingController(text: widget.half?.about);
  final _aboutFocus = FocusNode();
  late Kind _kind = widget.half?.kind ?? Kind.person;
  late String _group = widget.half?.group ?? '';
  late String? _tieTo = widget.half == null ? widget.tieTo : widget.half!.tieTo;
  late TieType _type = widget.half?.type ?? TieType.friend;
  late String _label = widget.half?.label ?? 'friend';
  bool _reading = false;
  late final _skip = {...?widget.half?.skip};
  List<String> _bookNames = const [];

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _about.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // With the book's text, a letter or two is enough to finish a name.
      final store = StoreScope.read(context);
      final b = store.lib.book(widget.bookId);
      if (b == null || !b.hasText || b.chapter < 1) return;
      final n = await store.newcomers(b, upTo: b.chapter);
      if (mounted) setState(() => _bookNames = [for (final x in n) x.name]);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    _aboutFocus.dispose();
    super.dispose();
  }

  Future<void> _photo() async {
    final from = await openSheet<ImageSource>(context, const _PhotoSheet());
    if (from == null || !mounted) return;
    final store = StoreScope.read(context);
    final b = store.lib.book(widget.bookId)!;
    final XFile? shot;
    try {
      shot = await ImagePicker().pickImage(source: from, maxWidth: 2600, maxHeight: 2600);
    } catch (_) {
      if (mounted) showSlip(context, "That didn't open. Check that SYL is allowed to use it.");
      return;
    }
    if (shot == null || !mounted) return;
    setState(() => _reading = true);
    try {
      final page = await readPage(shot.path);
      if (!mounted) return;
      final found = store.newcomersIn(b, page);
      if (found.isNotEmpty) return Navigator.pop(context, found);
      showSlip(context,
          page.trim().isEmpty ? "Couldn't read that photo. Try closer, with more light." : 'No new names on that page.');
    } catch (_) {
      if (mounted) showSlip(context, "Couldn't read that photo. Try again.");
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _faces() async {
    final r = await openPage<FaceWords>(context, StoreScope.read(context).lib.book(widget.bookId)!.hue,
        FacesPage(name: tidyName(_name.text), words: _about.text, forSomeone: true));
    if (r != null && mounted) _about.text = r.words;
  }

  void _save(Store store, Book b) {
    final name = tidyName(_name.text);
    if (name.isEmpty) return;
    final had = store.named(b, name);
    if (had != null) return Navigator.pop(context, had.id);
    final about = _about.text.trim();
    final person = store.asOne(() {
      final person = store.addPerson(b, name, kind: _kind, about: about, group: _group);
      if (about.isNotEmpty) {
        final r = store.read(b, about, subject: name, subjectId: person.id);
        store.saveReading(b, r, subject: person, skip: {
          for (final w in r.people.skip(1)) if (_skip.contains(w.name)) w
        });
      }
      final other = store.lib.person(_tieTo);
      if (other != null) store.connect(b, person, other, _type, _label);
      store.arrange(b);
      return person;
    });
    showSlip(context, '${person.name} is on the map.', onUndo: store.undo);
    Navigator.pop(context, person.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final b = store.lib.book(widget.bookId);
    if (b == null) return const SizedBox.shrink();
    final cast = store.cast(b);
    final name = tidyName(_name.text);
    final had = name.isEmpty ? null : store.named(b, name);
    final about = _about.text;
    final reading = about.trim().isEmpty || name.isEmpty ? null : store.read(b, about, subject: name);
    final look = buildLook(name, _kind, about, const {});
    final others = cast.find('');
    final typed = _name.text.trim().toLowerCase();
    final guesses = [
      if (typed.isNotEmpty)
        for (final n in _bookNames)
          if (n.toLowerCase() != typed && n.toLowerCase().split(' ').any((w) => w.startsWith(typed))) n
    ].take(3);
    final to = store.lib.person(_tieTo);

    return KeepsWords(
      typed: typed.isNotEmpty && _name.text != widget.name || about.trim().isNotEmpty,
      again: () => AddPersonPage(bookId: widget.bookId, half: (
        name: _name.text, about: _about.text, kind: _kind, group: _group, tieTo: _tieTo, type: _type, label: _label, skip: _skip, //
      )),
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            PageTop('Someone new', close: true, actions: [
              if (canReadPages)
                TextButton.icon(
                  onPressed: _reading ? null : _photo,
                  icon: Icon(Icons.photo_camera_sharp, color: p.ink),
                  label: Text('Use a photo', style: sign(19, color: p.ink)),
                ),
            ]),
            if (_reading) LinearProgressIndicator(color: p.ink, backgroundColor: p.land, minHeight: 5),
            Expanded(
              child: Narrow(
                fill: true,
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    SizedBox(
                      width: 112,
                      height: 116,
                      child: name.isEmpty
                          ? Center(child: Text('?', style: sign(86, color: p.land)))
                          : AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              child: Face(look, key: ValueKey(look.key), kind: _kind, size: 116),
                            ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Field(
                        controller: _name,
                        label: 'Name',
                        hint: 'Vin',
                        autofocus: widget.name == null,
                        caps: TextCapitalization.words,
                        style: sign(30, color: p.ink),
                        action: TextInputAction.next,
                        onSubmit: (_) => _aboutFocus.requestFocus(),
                      ),
                    ),
                  ]),
                  if (guesses.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final g in guesses)
                        Pick(g, on: false, onTap: () {
                          _name.text = g;
                          _aboutFocus.requestFocus();
                        }),
                    ]),
                  ],
                  if (had != null) ...[
                    const SizedBox(height: 12),
                    Label('${had.name} is already on the map.'),
                  ],
                  const SizedBox(height: 16),
                  Field(
                    controller: _about,
                    focus: _aboutFocus,
                    label: 'What do you know so far?',
                    hint: "street thief, red hair, Reen's sister, works for Camon",
                    lines: 2,
                    action: TextInputAction.done,
                    onSubmit: (_) => _save(store, b),
                  ),
                  const SizedBox(height: 8),
                  if (reading != null && reading.people.length > 1)
                    _Understood(
                      reading: reading,
                      me: name,
                      skip: _skip,
                      onToggle: (n) => setState(() => _skip.contains(n) ? _skip.remove(n) : _skip.add(n)),
                    )
                  else
                    Text('You can skip this. The portrait follows your words, and anyone you name gets connected.',
                        style: text(17, color: p.ink)),
                  if (_kind == Kind.person)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10)),
                        onPressed: _faces,
                        icon: Icon(Icons.face_sharp, color: p.ink),
                        label: Text('See which words draw what', style: sign(20, color: p.ink)),
                      ),
                    ),
                  const SizedBox(height: 14),
                  if (others.isNotEmpty) ...[
                    const Label('Connected to'),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 108,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: others.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (_, i) => FaceButton(
                          cast: cast,
                          person: others[i],
                          on: _tieTo == others[i].id,
                          onTap: () => setState(() => _tieTo = _tieTo == others[i].id ? null : others[i].id),
                        ),
                      ),
                    ),
                    if (to != null) ...[
                      const SizedBox(height: 14),
                      TiePicker(
                        aName: name.isEmpty ? 'New person' : shortName(name),
                        bName: cast.short(to),
                        type: _type,
                        label: _label,
                        onChanged: (t, l) => setState(() {
                          _type = t;
                          _label = l;
                        }),
                      ),
                    ],
                    const SizedBox(height: 20),
                  ],
                  if (cast.groups.isNotEmpty) ...[
                    const Label('Belongs with'),
                    const SizedBox(height: 6),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final g in cast.groups.take(9))
                        Pick(g, on: _group == g, onTap: () => setState(() => _group = _group == g ? '' : g)),
                    ]),
                    const SizedBox(height: 20),
                  ],
                  const Label('This is a'),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final k in Kind.values)
                      Pick(kindName(k), on: _kind == k, onTap: () => setState(() => _kind = k)),
                  ]),
                ]),
              ),
            ),
            SaveBar(
              label: had != null
                  ? 'Show ${shortName(had.name)}'
                  : 'Put ${name.isEmpty ? 'them' : shortName(name)} on the map',
              onTap: name.isEmpty ? null : () => _save(store, b),
            ),
          ]),
        ),
      ),
    );
  }
}

String kindName(Kind k) => const ['Person', 'Place', 'Thing'][k.index];

class _PhotoSheet extends StatelessWidget {
  const _PhotoSheet();
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Point it at the page and pick out who you just met. The cast list at the front of a book works too.',
              style: text(20, color: p.ink)),
          const SizedBox(height: 6),
          Text('The photo is read on your phone and not kept.', style: text(17, color: p.soft)),
          const SizedBox(height: 16),
          Slab('Take a photo',
              icon: Icons.photo_camera_sharp, strong: true, onTap: () => Navigator.pop(context, ImageSource.camera)),
          const SizedBox(height: 8),
          Slab('Choose a photo or screenshot',
              icon: Icons.image_sharp, onTap: () => Navigator.pop(context, ImageSource.gallery)),
        ]),
      ),
    );
  }
}

/// What SYL made of the words so far. Tap a new name to leave it out.
class _Understood extends StatelessWidget {
  const _Understood({required this.reading, required this.me, required this.skip, required this.onToggle});
  final Reading reading;
  final String me;
  final Set<String> skip;
  final ValueChanged<String> onToggle;
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final fresh = [for (final w in reading.people) if (w.isNew && w.name != me) w];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final t in reading.ties)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            TieLine(t.type, width: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Text(tieSentence(t.label, t.a.name, t.b.name),
                  style: text(18.5, weight: FontWeight.w700, color: p.ink).copyWith(
                      decoration: skip.contains(t.a.name) || skip.contains(t.b.name)
                          ? TextDecoration.lineThrough
                          : null)),
            ),
          ]),
        ),
      if (fresh.isNotEmpty) ...[
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final w in fresh)
            Pick(skip.contains(w.name) ? '${w.name}, left out' : '${w.name} is new too',
                on: false,
                lead: Face(buildLook(w.name, w.kind, '', const {}), kind: w.kind, size: 34),
                onTap: () => onToggle(w.name)),
        ]),
      ],
    ]);
  }
}

/// Someone from the map, as a button.
class FaceButton extends StatelessWidget {
  const FaceButton({super.key, required this.cast, required this.person, required this.on, required this.onTap});
  final Cast cast;
  final Person person;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? p.ink : p.field,
        shape: Cut(person.name.length, 4),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 84,
            child: Column(children: [
              const SizedBox(height: 6),
              Face(cast.look(person), kind: person.kind, size: 62),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(cast.short(person),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text(15.5, weight: FontWeight.w700, color: on ? p.ground : p.ink)),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
