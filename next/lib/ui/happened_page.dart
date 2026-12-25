// Something happened. Say it the way you'd text it to a friend; SYL works
// out who's in it and what changed, and shows you before it saves.

import 'package:material_ui/material_ui.dart';

import '../core/looks.dart';
import '../core/model.dart';
import '../core/relations.dart';
import '../core/understand.dart';
import 'add_person_page.dart' show kindName;
import 'chapter_sheet.dart';
import 'face.dart';
import 'theme.dart';
import 'widgets.dart';

class HappenedPage extends StatefulWidget {
  const HappenedPage({super.key, required this.bookId, this.about, this.noteId, this.half});
  final String bookId;

  /// Opened from someone's panel: it's about them unless it says otherwise.
  final String? about;

  /// Changing an earlier line.
  final String? noteId;

  /// Half written, then left.
  final ({String text, int? chapter, Set<String> skip, Set<String> skipTies})? half;
  @override
  State<HappenedPage> createState() => _HappenedPageState();
}

class _HappenedPageState extends State<HappenedPage> {
  final _text = TextEditingController();
  final _skip = <String>{}, _skipTies = <String>{};
  final _kinds = <String, Kind>{};
  int? _chapter;
  bool _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    _filled = true;
    final n = widget.noteId == null ? null : StoreScope.read(context).lib.note(widget.noteId!);
    if (n != null) {
      _text.text = n.text;
      _chapter = n.chapter;
    }
    if (widget.half case final h?) {
      _text.text = h.text;
      _chapter = h.chapter;
      _skip.addAll(h.skip);
      _skipTies.addAll(h.skipTies);
    }
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String _key(FoundTie t) => '${t.a.name}|${t.label}|${t.b.name}';
  void _flip(Set<String> s, String k) => setState(() => s.contains(k) ? s.remove(k) : s.add(k));

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final b = store.lib.book(widget.bookId);
    if (b == null) return const SizedBox.shrink();
    final cast = store.cast(b);
    final about = store.lib.person(widget.about);
    final editing = widget.noteId == null ? null : store.lib.note(widget.noteId!);
    final raw = _text.text.trim();
    final r = store.read(b, raw);
    // "She can use allomancy", from Vin's panel, is about Vin.
    if (about != null && raw.isNotEmpty && !r.people.any((w) => w.id == about.id)) {
      r.people.add(Who(about.name, id: about.id, kind: about.kind));
    }
    for (final w in r.people) {
      w.kind = _kinds[w.name] ?? w.kind;
    }
    final ch = _chapter ?? b.now;
    final aliased = {for (final a in r.aliases) a.name.toLowerCase()};
    final people = [for (final w in r.people) if (!aliased.contains(w.name.toLowerCase())) w];

    void save() {
      if (editing != null) {
        store.asOne(() => store.updateNote(editing, raw, chapter: ch));
        showSlip(context, 'Changed.', onUndo: store.undo);
        return Navigator.pop(context, <String>[...editing.people]);
      }
      final all = store.saveReading(b, r,
          note: raw,
          chapter: ch,
          skip: {for (final w in r.people) if (_skip.contains(w.name)) w},
          skipTies: {for (final t in r.ties) if (_skipTies.contains(_key(t))) t});
      final kept = [for (final w in all) w.name];
      showSlip(
          context,
          switch (kept.length) {
            0 => 'Kept as a note on the chapter.',
            1 => 'Kept with ${kept[0]}.',
            2 => 'Kept with ${kept[0]} and ${kept[1]}.',
            _ => 'Kept with ${kept[0]}, ${kept[1]} and ${kept.length - 2} more.',
          },
          onUndo: store.undo);
      Navigator.pop(context, <String>[?(about ?? all.firstOrNull)?.id]);
    }

    return KeepsWords(
      typed: raw.isNotEmpty && raw != editing?.text.trim(),
      again: () => HappenedPage(
          bookId: widget.bookId, about: widget.about, noteId: widget.noteId, half: (text: _text.text, chapter: _chapter, skip: _skip, skipTies: _skipTies)),
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            PageTop(editing != null ? 'Change this line' : 'What happened?', close: true, actions: [
              TextButton(
                onPressed: () async {
                  final c = await openSheet<int>(context, ChapterPicker(book: b, value: ch));
                  if (c != null) setState(() => _chapter = c);
                },
                child: Text('Chapter $ch', style: sign(20, color: p.ink)),
              ),
            ]),
            Expanded(
              child: Narrow(
                fill: true,
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                  Field(
                    controller: _text,
                    hint: about != null
                        ? 'Something about ${cast.short(about)}'
                        : "vin joins kelsier's crew and doesn't trust dockson",
                    lines: 3,
                    autofocus: true,
                    style: text(23, color: p.ink),
                  ),
                  const SizedBox(height: 14),
                  if (raw.isEmpty)
                    Text(
                        "Type it the way you'd text it. No symbols, no capitals needed. SYL works out who's in it and what changed between them.",
                        style: text(18.5, color: p.ink))
                  else if (people.isEmpty)
                    Text('No names in it yet. It will be kept as a note on the chapter.',
                        style: text(18.5, color: p.ink))
                  else if (editing == null) ...[
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final w in people)
                        _WhoCard(
                          who: w,
                          look: cast.person(w.id ?? '') is Person
                              ? cast.look(cast.person(w.id!)!)
                              : buildLook(w.name, w.kind, '', const {}, dead: w.died),
                          out: _skip.contains(w.name),
                          onTap: () => _flip(_skip, w.name),
                          onKind: w.isNew ? () => setState(() => _kinds[w.name] = Kind.values[(w.kind.index + 1) % 3]) : null,
                        ),
                    ]),
                    const SizedBox(height: 14),
                    for (final t in r.ties)
                      _line(TieLine(t.type), tieSentence(t.label, t.a.name, t.b.name),
                          out: _skipTies.contains(_key(t)) || _skip.contains(t.a.name) || _skip.contains(t.b.name),
                          onTap: () => _flip(_skipTies, _key(t))),
                    for (final a in r.aliases)
                      _line(Icon(Icons.drive_file_rename_outline_sharp, color: p.ink), '${a.who.name} is also called ${a.name}'),
                    for (final w in people)
                      if (w.died) _line(Icon(Icons.close_sharp, color: p.ink), '${w.name} is dead'),
                    for (final g in {for (final w in people) if (w.group != null) w.group!})
                      _line(Icon(Icons.groups_sharp, color: p.ink), '$g gets its own patch of the map'),
                  ],
                ]),
              ),
            ),
            SaveBar(label: editing != null ? 'Save' : 'Put it on the map', onTap: raw.isEmpty ? null : save),
          ]),
        ),
      ),
    );
  }

  Widget _line(Widget lead, String s, {bool out = false, VoidCallback? onTap}) {
    final p = Paper.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          SizedBox(width: 38, child: Center(child: lead)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(s,
                style: text(20, weight: FontWeight.w700, color: out ? p.soft : p.ink)
                    .copyWith(decoration: out ? TextDecoration.lineThrough : null)),
          ),
          if (onTap != null)
            Icon(out ? Icons.add_sharp : Icons.close_sharp, color: p.soft, size: 22, semanticLabel: out ? 'Put back' : 'Leave out'),
        ]),
      ),
    );
  }
}

class _WhoCard extends StatelessWidget {
  const _WhoCard({required this.who, required this.look, required this.out, required this.onTap, this.onKind});
  final Who who;
  final Look look;
  final bool out;
  final VoidCallback onTap;
  final VoidCallback? onKind;
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    return Opacity(
      opacity: out ? .45 : 1,
      child: Material(
        color: p.field,
        shape: Cut(who.name.length, 4),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Face(look, kind: who.kind, size: 48),
              const SizedBox(width: 8),
              Flexible(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(who.name, style: sign(20, color: p.ink)),
                  if (who.isNew)
                    Text(out ? 'left out' : 'new', style: text(15.5, weight: FontWeight.w700, color: p.soft, height: 1.1)),
                ]),
              ),
              if (onKind != null && !out) KindButton(who.kind, onTap: onKind!),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Person, place or thing: tap to go round.
class KindButton extends StatelessWidget {
  const KindButton(this.kind, {super.key, required this.onTap});
  final Kind kind;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 8)),
        child: Text(kindName(kind),
            style: text(16, weight: FontWeight.w700, color: Paper.of(context).ink)
                .copyWith(decoration: TextDecoration.underline)),
      );
}
