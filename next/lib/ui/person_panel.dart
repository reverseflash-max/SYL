// Who they are, everyone they're tied to and what they've done, over the
// bottom of the map so you can still see where they stand.

import 'package:material_ui/material_ui.dart';

import '../core/cast.dart';
import '../core/model.dart';
import '../core/relations.dart';
import 'ask_sheet.dart';
import 'edit_person_page.dart';
import 'face.dart';
import 'happened_page.dart';
import 'theme.dart';
import 'tie_sheet.dart';
import 'widgets.dart';

class PersonPanel extends StatelessWidget {
  const PersonPanel({
    super.key,
    required this.cast,
    required this.person,
    required this.past,
    required this.onClose,
    required this.onOther,
    required this.onConnect,
    required this.onNote,
  });

  final Cast cast;
  final Person person;

  /// Looking back: nothing can be changed.
  final bool past;
  final VoidCallback onClose, onConnect, onNote;
  final ValueChanged<String> onOther;

  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final store = StoreScope.of(context);
    final b = cast.book;
    final me = person;
    int rank(LiveTie t) => t.now.label == 'seen with' ? 9 : t.now.type.index;
    final ties = [...cast.tiesOf(me.id)]..sort((a, c) => rank(a).compareTo(rank(c)));
    final notes = cast.notesOf(me.id).reversed.toList();
    final aka = me.aliases.where((a) => !me.name.contains(a)).join(', ');
    final facts = [
      if (me.group.isNotEmpty) me.group,
      'met in chapter ${me.chapter}',
      if (cast.isDead(me)) 'died in chapter ${me.diedChapter}',
    ].join(', ');

    return NotificationListener<DraggableScrollableNotification>(
      onNotification: (n) {
        // Pulled all the way down is put away.
        if (n.extent <= n.minExtent + .005) WidgetsBinding.instance.addPostFrameCallback((_) => onClose());
        return false;
      },
      child: DraggableScrollableSheet(
        initialChildSize: .44,
        minChildSize: .1,
        maxChildSize: .9,
        snap: true,
        snapSizes: const [.44],
        builder: (context, scroll) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Material(
              color: p.sheet,
              shape: const Cut(6, 7),
              clipBehavior: Clip.antiAlias,
              child: ListView(
                controller: scroll,
                padding: EdgeInsets.fromLTRB(16, 10, 16, 24 + MediaQuery.of(context).padding.bottom),
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Face(cast.look(me), kind: me.kind, size: 92, edge: p.field),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Semantics(header: true, child: Text(me.name, style: sign(31, color: p.ink))),
                        if (aka.isNotEmpty) Text('Also $aka', style: text(18, weight: FontWeight.w700, color: p.ink)),
                        Text('${facts[0].toUpperCase()}${facts.substring(1)}', style: text(17, color: p.soft)),
                      ]),
                    ),
                    IconButton(tooltip: 'Close', onPressed: onClose, icon: Icon(Icons.close_sharp, color: p.ink)),
                  ]),
                  if (me.about.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(me.about, style: text(20, color: p.ink)),
                  ],
                  if (!past) ...[
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: Slab('Connect', strong: true, size: 19, height: 50, onTap: onConnect)),
                      const SizedBox(width: 7),
                      Expanded(child: Slab('Add a note', size: 19, height: 50, onTap: onNote)),
                      const SizedBox(width: 7),
                      Slab('Edit',
                          size: 19,
                          height: 50,
                          onTap: () => openPage<void>(context, b.hue, EditPersonPage(bookId: b.id, personId: me.id))),
                    ]),
                  ],
                  const SizedBox(height: 14),
                  for (final t in ties) _tie(context, t),
                  if (ties.isEmpty)
                    Text('Nobody is connected to ${cast.short(me)} yet.', style: text(18, color: p.soft)),
                  if (notes.isNotEmpty) const SizedBox(height: 14),
                  for (final n in notes) _note(context, n),
                  if (store.lib.settings.aiReady && !past) ...[
                    const SizedBox(height: 14),
                    Slab('Ask about ${cast.short(me)}',
                        size: 19, onTap: () => openSheet<void>(context, AskSheet(bookId: b.id, personId: me.id))),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tie(BuildContext context, LiveTie t) {
    final p = Paper.of(context);
    final o = cast.person(t.tie.other(person.id));
    if (o == null) return const SizedBox.shrink();
    String line(TieState s) => s.label == 'seen with'
        ? 'Often in the same scenes'
        : tieLine(s.label, meIsA: t.tie.a == person.id, me: cast.short(person), other: cast.short(o));
    final chain = [...t.before, t.now];
    return InkWell(
      onTap: () => onOther(o.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Face(cast.look(o), kind: o.kind, size: 50, edge: p.field),
          const SizedBox(width: 10),
          TieLine(t.now.type, width: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.name, style: sign(20, color: p.ink)),
              Text(line(t.now), style: text(17.5, weight: FontWeight.w700, color: p.tie(t.now.type), height: 1.2)),
              for (var i = chain.length - 2; i >= 0; i--)
                if (chain[i].label != 'seen with')
                  Text('${line(chain[i])}, until chapter ${chain[i + 1].chapter}', style: text(16, color: p.soft, height: 1.2)),
            ]),
          ),
          if (!past)
            IconButton(
              tooltip: 'Change how they are connected',
              icon: Icon(Icons.edit_sharp, color: p.soft, size: 22),
              onPressed: () => openSheet<bool>(context, TieSheet(bookId: cast.book.id, a: person.id, b: o.id)),
            ),
        ]),
      ),
    );
  }

  Widget _note(BuildContext context, Note n) {
    final p = Paper.of(context);
    final store = StoreScope.read(context);
    final other = n.bookId == cast.book.id ? null : cast.lib.book(n.bookId)?.title;
    return Dismissible(
      key: ValueKey(n.id),
      direction: past ? DismissDirection.none : DismissDirection.endToStart,
      background: Align(alignment: Alignment.centerRight, child: Text('Delete', style: sign(20, color: p.enemy))),
      onDismissed: (_) {
        store.deleteNote(n);
        showSlip(context, 'Note deleted.', onUndo: store.undo);
      },
      child: InkWell(
        onTap: past
            ? null
            : () => openPage<Object>(context, cast.book.hue, HappenedPage(bookId: n.bookId, noteId: n.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 50,
              child: Text('${n.chapter}',
                  textAlign: TextAlign.center, semanticsLabel: 'Chapter ${n.chapter}', style: sign(24, color: p.ink)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n.text, style: text(18.5, color: p.ink)),
                if (other != null) Text(other, style: text(16, color: p.soft)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
