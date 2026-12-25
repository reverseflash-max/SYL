// How two people are connected, and when that changed.

import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import '../core/relations.dart';
import 'chapter_sheet.dart';
import 'face.dart';
import 'theme.dart';
import 'widgets.dart';

const _words = <TieType, List<String>>{
  TieType.family: ['family', 'brother', 'sister', 'father', 'mother', 'son', 'daughter', 'cousin', 'uncle', 'aunt'],
  TieType.love: ['in love with', 'wife', 'husband', 'engaged to', 'lover', 'ex'],
  TieType.friend: ['friend', 'best friend', 'ally', 'trusts', 'helped', 'travels with'],
  TieType.serves: ['works for', 'servant', 'apprentice', 'boss', 'mentor', 'spies for'],
  TieType.enemy: ['enemy', 'hates', 'rival', 'betrayed', 'killed', 'afraid of', 'distrusts'],
  TieType.met: ['knows', 'met', 'lives in', 'has'],
};

/// Pick a kind of tie, then the word for it.
class TiePicker extends StatefulWidget {
  const TiePicker({
    super.key,
    required this.aName,
    required this.bName,
    required this.type,
    required this.label,
    required this.onChanged,
  });
  final String aName, bName;
  final TieType type;
  final String label;
  final void Function(TieType, String) onChanged;
  @override
  State<TiePicker> createState() => _TiePickerState();
}

class _TiePickerState extends State<TiePicker> {
  late final _own =
      TextEditingController(text: _words[widget.type]!.contains(widget.label) ? '' : widget.label);

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _pick(TieType t, String w) {
    _own.clear();
    widget.onChanged(t, w);
  }

  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final now = widget.type;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tieSentence(widget.label, widget.aName, widget.bName), style: sign(26, color: p.ink, height: 1.1)),
      const SizedBox(height: 12),
      Wrap(spacing: 7, runSpacing: 7, children: [
        for (final t in TieType.values)
          Pick(const ['Family', 'Love', 'Friends', 'Work', 'Enemies', 'Other'][t.index],
              on: now == t,
              lead: TieLine(t, width: 26, color: now == t ? p.ground : null),
              onTap: () => _pick(t, _words[t]!.first)),
      ]),
      const SizedBox(height: 14),
      Wrap(spacing: 7, runSpacing: 7, children: [
        for (final w in _words[now]!) Pick(w, on: widget.label == w, onTap: () => _pick(now, w)),
      ]),
      const SizedBox(height: 10),
      Field(
        controller: _own,
        hint: 'or your own word',
        caps: TextCapitalization.none,
        onChanged: (v) => widget.onChanged(now, v.trim().isEmpty ? _words[now]!.first : v.trim()),
      ),
    ]);
  }
}

class TieSheet extends StatefulWidget {
  const TieSheet({super.key, required this.bookId, required this.a, required this.b});
  final String bookId, a, b;
  @override
  State<TieSheet> createState() => _TieSheetState();
}

class _TieSheetState extends State<TieSheet> {
  late String a = widget.a, b = widget.b;
  TieType type = TieType.friend;
  String label = 'friend';
  int? chapter;

  /// Correcting a mistake, as opposed to the story moving on.
  bool _fix = false;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final t = StoreScope.read(context).tieBetween(a, b);
    if (t == null) return;
    a = t.a;
    b = t.b;
    final s = t.states.last;
    type = s.type;
    label = s.label.isEmpty || s.label == 'seen with' ? defaultLabel(type) : s.label;
    // "Seen with" was SYL's guess, so the first real answer replaces it.
    _fix = s.label == 'seen with';
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final book = store.lib.book(widget.bookId);
    final x = store.lib.person(a), y = store.lib.person(b);
    if (book == null || x == null || y == null) return const SizedBox.shrink();
    final cast = store.cast(book);
    final old = store.tieBetween(a, b);
    final guess = old?.states.last.label == 'seen with';
    final ch = chapter ?? book.now;
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Face(cast.look(x), kind: x.kind, size: 78),
                Expanded(child: Center(child: TieLine(type, width: 92))),
                Face(cast.look(y), kind: y.kind, size: 78),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Swap them round',
                  icon: Icon(Icons.swap_horiz_sharp, color: p.ink, size: 30),
                  onPressed: () => setState(() {
                    final x = a;
                    a = b;
                    b = x;
                  }),
                ),
              ]),
              const SizedBox(height: 14),
              TiePicker(
                aName: cast.short(x),
                bName: cast.short(y),
                type: type,
                label: label,
                onChanged: (t, l) => setState(() {
                  type = t;
                  label = l;
                }),
              ),
              if (old != null && !guess) ...[
                const SizedBox(height: 16),
                Wrap(spacing: 7, runSpacing: 7, children: [
                  Pick('This changed', on: !_fix, onTap: () => setState(() => _fix = false)),
                  Pick('I had it wrong', on: _fix, onTap: () => setState(() => _fix = true)),
                ]),
              ],
              if (!_fix)
                TextButton(
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12)),
                  onPressed: () async {
                    final c = await openSheet<int>(context, ChapterPicker(book: book, value: ch));
                    if (c != null) setState(() => chapter = c);
                  },
                  child: Text(old == null ? 'Since chapter $ch' : 'From chapter $ch on',
                      style: text(18, weight: FontWeight.w700, color: p.ink)
                          .copyWith(decoration: TextDecoration.underline)),
                ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
          child: Row(children: [
            if (old != null) ...[
              Slab('Remove', onTap: () {
                store.deleteTie(old);
                showSlip(context, '${cast.short(x)} and ${cast.short(y)} are no longer connected.', onUndo: store.undo);
                Navigator.pop(context, true);
              }),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Slab(old == null ? 'Connect them' : 'Save', strong: true, onTap: () {
                store.asOne(() => store.connect(book, x, y, type, label,
                    chapter: _fix && old != null ? old.states.last.chapter : ch, replace: _fix && old != null));
                showSlip(context, '${tieSentence(label, cast.short(x), cast.short(y))}.', onUndo: store.undo);
                Navigator.pop(context, true);
              }),
            ),
          ]),
        ),
      ]),
    );
  }
}
