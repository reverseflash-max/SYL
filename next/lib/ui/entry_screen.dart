import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import 'sheets.dart';
import 'theme.dart';
import 'widgets.dart';

class EntryScreen extends StatelessWidget {
  const EntryScreen({super.key, required this.bookId, required this.entryId});
  final String bookId;
  final String entryId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = Syl.of(context);
    final book = store.lib.book(bookId);
    final entry = store.lib.entry(entryId);
    if (book == null || entry == null) return const Scaffold(body: SizedBox());
    final lens = store.lens(book);
    final view = lens.view(entryId);
    if (view == null) {
      // Past the ribbon. Say so, and nothing more.
      return Scaffold(
        appBar: AppBar(backgroundColor: s.bg),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: FoldedEdge(label: 'You haven\'t met this one yet. It opens when you get there.'),
        ),
      );
    }
    final companions = lens.companions(entryId);
    final foldedAbout = store.lib.notes.where((n) {
      if (!lens.worldBooks.containsKey(n.bookId)) return false;
      if (lens.canSee(n)) return false;
      return lens.matcher.idsIn(n.text).contains(entryId);
    }).length;
    final pinned = entry.pinnedNoteId != null && view.line?.id == entry.pinnedNoteId;

    void open(String id) {
      if (id == entryId) return;
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => EntryScreen(bookId: bookId, entryId: id)));
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 40),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [
                RoundIconButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Back',
                    onTap: () => Navigator.of(context).maybePop()),
                const Spacer(),
                RoundIconButton(
                    icon: Icons.edit_outlined,
                    label: 'Edit name and other names',
                    onTap: () => _editEntry(context, entry, view.aliases)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(kindIcon(entry.kind), size: 16, color: s.faint),
                    const SizedBox(width: 6),
                    Text(entry.kind.label.toUpperCase(),
                        style: sans(12, weight: 650, spacing: 1.4, color: s.faint)),
                  ]),
                  const SizedBox(height: 8),
                  Text(entry.name,
                      style: serif(44, weight: 400, color: s.ink, height: 1.02, spacing: -0.8)),
                  if (view.aliases.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Also ${view.aliases.join(', ')}',
                        style: serif(17, italic: true, color: s.dim)),
                  ],
                  const SizedBox(height: 18),
                  Wrap(spacing: 22, runSpacing: 8, children: [
                    _Fact('${view.notes.length}', view.notes.length == 1 ? 'note' : 'notes'),
                    _Fact('ch. ${view.notes.isEmpty ? entry.chapter : view.notes.first.chapter}', 'first noted'),
                    _Fact('ch. ${view.lastChapterSeen}', 'last seen'),
                  ]),
                  if (view.line != null) ...[
                    const SizedBox(height: 22),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                      decoration: BoxDecoration(
                        color: s.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border(left: BorderSide(color: s.ribbon, width: 3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(pinned ? 'IN A LINE · PINNED' : 'IN A LINE · LATEST',
                              style: sans(11.5, weight: 650, spacing: 1.3, color: s.faint)),
                          const SizedBox(height: 8),
                          NoteText(view.line!.text,
                              matcher: lens.matcher,
                              onName: open,
                              style: serif(19, italic: true, color: s.ink, height: 1.4)),
                          const SizedBox(height: 8),
                          Text('Hold any note below to pin it here.',
                              style: sans(13, color: s.faint)),
                        ],
                      ),
                    ),
                  ],
                  if (companions.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    const SectionLabel('Often with'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in companions)
                          ActionChip(
                            avatar: Icon(kindIcon(c.key.entry.kind), size: 16, color: s.dim),
                            label: Text('${c.key.entry.name}  ${c.value}',
                                style: sans(14, weight: 550, color: s.ink)),
                            backgroundColor: s.raised,
                            side: BorderSide.none,
                            shape: const StadiumBorder(),
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onPressed: () => open(c.key.entry.id),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 22),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: s.ink,
                      side: BorderSide(color: s.line),
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => showAsk(context, book, about: entry),
                    icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                    label: Text('Ask about ${entry.name.split(' ').first}', style: sans(15, weight: 600)),
                  ),
                  const SizedBox(height: 28),
                  const SectionLabel('What you know'),
                ],
              ),
            ),
            if (foldedAbout > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                child: FoldedEdge(
                    label: foldedAbout == 1
                        ? '1 note about ${entry.name} is past your ribbon.'
                        : '$foldedAbout notes about ${entry.name} are past your ribbon.'),
              ),
            for (final n in view.notes.reversed)
              _TimelineNote(
                note: n,
                bookTitle: n.bookId == book.id ? null : lens.worldBooks[n.bookId]?.title,
                isPinned: entry.pinnedNoteId == n.id,
                child: NoteText(n.text, matcher: lens.matcher, onName: open),
                onTap: () => showNoteEditor(context, lens.worldBooks[n.bookId] ?? book, n),
                onLongPress: () {
                  store.pin(entry, entry.pinnedNoteId == n.id ? null : n);
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(
                        content: Text(entry.pinnedNoteId == null
                            ? 'Unpinned. The latest note shows instead.'
                            : 'Pinned as ${entry.name} in a line.')));
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _editEntry(BuildContext context, Entry e, List<String> shown) async {
    final store = StoreScope.read(context);
    // Other names you haven't reached yet stay hidden here too, and are kept.
    final hidden = e.aliases.where((a) => !shown.contains(a)).toList();
    final name = TextEditingController(text: e.name);
    final aliases = TextEditingController(text: shown.join(', '));
    var kind = e.kind;
    final s = Syl.of(context);
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.of(c).viewInsets.bottom),
        child: StatefulBuilder(builder: (c, set) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit entry', style: serif(24, weight: 450, color: s.ink)),
              const SizedBox(height: 14),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 10),
              TextField(
                controller: aliases,
                decoration: const InputDecoration(
                    labelText: 'Other names, separated by commas',
                    helperText: 'SYL links notes that use any of these names.'),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 8, children: [
                for (final k in EntryKind.values)
                  ChoiceChip(
                    label: Text(k.label),
                    selected: kind == k,
                    onSelected: (_) => set(() => kind = k),
                  ),
              ]),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: () => Navigator.pop(c, 'save'), child: const Text('Save')),
              TextButton(
                onPressed: () => Navigator.pop(c, 'delete'),
                child: Text('Remove from the Codex', style: sans(15, weight: 600, color: s.ribbon)),
              ),
            ],
          );
        }),
      ),
    );
    name.dispose();
    aliases.dispose();
    if (result == 'save') {
      store.updateEntry(e,
          name: name.text, kind: kind, aliases: [...aliases.text.split(','), ...hidden]);
    } else if (result == 'delete' && context.mounted) {
      Navigator.of(context).pop();
      store.deleteEntry(e);
    }
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.value, this.label);
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: serif(20, weight: 500, color: s.ink)),
        Text(label, style: sans(12.5, color: s.faint)),
      ],
    );
  }
}

class _TimelineNote extends StatelessWidget {
  const _TimelineNote({
    required this.note,
    required this.child,
    required this.onTap,
    required this.onLongPress,
    required this.isPinned,
    this.bookTitle,
  });
  final Note note;
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool isPinned;
  final String? bookTitle;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 44,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${note.chapter}', style: serif(20, weight: 500, color: s.dim, height: 1.2)),
                  if (isPinned) Icon(Icons.push_pin_rounded, size: 14, color: s.ribbon),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (bookTitle != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(bookTitle!, style: sans(12, weight: 600, color: s.faint)),
                    ),
                  child,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
