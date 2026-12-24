import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import '../core/shield.dart';
import 'add_book_screen.dart';
import 'composer.dart';
import 'entry_screen.dart';
import 'sheets.dart';
import 'theme.dart';
import 'widgets.dart';

class BookScreen extends StatefulWidget {
  const BookScreen({super.key, required this.bookId, this.startOnCodex = false});
  final String bookId;
  final bool startOnCodex;

  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  late int tab = widget.startOnCodex ? 1 : 0;
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  EntryKind? _kind;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final store = StoreScope.read(context);
      final b = store.lib.book(widget.bookId);
      if (b == null) return;
      final longAway = store.openBook(b);
      if (longAway) {
        final recap = Recap.build(store.lens(b));
        if (recap != null && mounted) showRecap(context, b, recap);
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _openEntry(String id) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => EntryScreen(bookId: widget.bookId, entryId: id)));

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = Syl.of(context);
    final book = store.lib.book(widget.bookId);
    if (book == null) {
      return const Scaffold(body: SizedBox());
    }
    final lens = store.lens(book);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _TopBar(
              book: book,
              onSearch: () {
                setState(() => tab = 1);
                Future.delayed(const Duration(milliseconds: 50),
                    () => _searchFocus.requestFocus());
              },
            ),
            _RibbonHeader(book: book),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
              child: _Tabs(
                index: tab,
                labels: [
                  'Margin',
                  'Codex · ${lens.entries.length}',
                ],
                onChanged: (i) => setState(() => tab = i),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: tab == 0
                    ? _Margin(key: const ValueKey('m'), lens: lens, onName: _openEntry)
                    : _Codex(
                        key: const ValueKey('c'),
                        lens: lens,
                        search: _search,
                        focus: _searchFocus,
                        kind: _kind,
                        onKind: (k) => setState(() => _kind = k),
                        onOpen: _openEntry,
                      ),
              ),
            ),
            Composer(book: book, lens: lens),
          ],
        ),
      ),
      backgroundColor: s.bg,
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.book, required this.onSearch});
  final Book book;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final store = StoreScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(children: [
        RoundIconButton(
            icon: Icons.arrow_back_rounded,
            label: 'Back to the shelf',
            onTap: () => Navigator.of(context).maybePop()),
        Expanded(
          child: Column(
            children: [
              Text(book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: serif(17, weight: 500, color: s.ink)),
              if (book.series != null)
                Text('${book.series} · Book ${book.seriesIndex}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sans(12, color: s.faint)),
            ],
          ),
        ),
        RoundIconButton(
            icon: Icons.search_rounded, label: 'Who is this?', onTap: onSearch),
        PopupMenuButton<String>(
          tooltip: 'More',
          icon: Icon(Icons.more_vert_rounded, color: s.ink),
          color: s.raised,
          onSelected: (v) {
            switch (v) {
              case 'ask':
                showAsk(context, book);
              case 'recap':
                final r = Recap.build(store.lens(book));
                if (r != null) showRecap(context, book, r);
              case 'edit':
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => AddBookScreen(editing: book)));
              case 'finish':
                showFinish(context, book);
            }
          },
          itemBuilder: (_) => [
            _item('recap', Icons.history_edu_rounded, 'Previously…'),
            _item('ask', Icons.auto_awesome_outlined, 'Ask your notes'),
            if (!book.isFinished)
              _item('finish', Icons.check_circle_outline_rounded, 'I finished it'),
            _item('edit', Icons.edit_outlined, 'Edit book'),
          ],
        ),
      ]),
    );
  }

  PopupMenuItem<String> _item(String v, IconData i, String t) =>
      PopupMenuItem(
        value: v,
        height: 48,
        child: Row(children: [
          Icon(i, size: 20),
          const SizedBox(width: 12),
          Text(t, style: sans(15)),
        ]),
      );
}

/// The ribbon: your chapter, big, and the one button that moves it.
class _RibbonHeader extends StatelessWidget {
  const _RibbonHeader({required this.book});
  final Book book;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final store = StoreScope.of(context);
    final total = book.chapters;
    final atEnd = total != null && book.ribbon >= total;

    void advance() {
      final from = book.ribbon;
      store.setRibbon(book, from + 1);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('Ribbon moved to chapter ${book.ribbon}.'),
          action: SnackBarAction(
              label: 'Undo', onPressed: () => store.setRibbon(book, from)),
        ));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
               child: Semantics(
                button: true,
                label: 'Chapter ${book.ribbon}. Change chapter',
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => showChapterPicker(context, book),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(book.ribbon == 0 ? 'NOT STARTED' : 'CHAPTER',
                            style: sans(11.5, weight: 650, spacing: 1.4, color: s.faint)),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 260),
                              transitionBuilder: (c, a) => FadeTransition(
                                opacity: a,
                                child: SlideTransition(
                                    position: Tween(
                                            begin: const Offset(0, 0.25),
                                            end: Offset.zero)
                                        .animate(a),
                                    child: c),
                              ),
                              child: Text('${book.ribbon}',
                                  key: ValueKey(book.ribbon),
                                  style: serif(64, weight: 420, color: s.ink, height: 1.0, spacing: -1.5)),
                            ),
                            if (total != null)
                              Flexible(
                                child: Text('  of $total',
                                    maxLines: 1,
                                    overflow: TextOverflow.fade,
                                    softWrap: false,
                                    style: sans(15, color: s.dim)),
                              ),
                            Icon(Icons.expand_more_rounded, color: s.faint, size: 20),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
               ),
              ),
              const SizedBox(width: 12),
              if (book.isFinished)
                _Pill(
                  icon: Icons.check_rounded,
                  label: 'Finished',
                  onTap: null,
                )
              else if (atEnd)
                _Pill(
                  icon: Icons.flag_rounded,
                  label: 'I finished it',
                  onTap: () => showFinish(context, book),
                  strong: true,
                )
              else
                _Pill(
                  icon: Icons.arrow_forward_rounded,
                  label: book.ribbon == 0 ? 'Start ch. 1' : 'Read ch. ${book.ribbon + 1}',
                  onTap: advance,
                  strong: true,
                ),
            ],
          ),
          const SizedBox(height: 12),
          _ChapterRail(book: book),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, this.onTap, this.strong = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool strong;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final bg = strong ? s.ribbon : s.raised;
    final fg = strong ? s.onRibbon : s.ink;
    return Semantics(
      button: onTap != null,
      label: label,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: sans(15, weight: 650, color: fg)),
              const SizedBox(width: 8),
              Icon(icon, size: 18, color: fg),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A ruler of chapters. Read chapters carry the ribbon colour; notes are
/// small ticks above; past the ribbon is hatched.
class _ChapterRail extends StatelessWidget {
  const _ChapterRail({required this.book});
  final Book book;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final store = StoreScope.of(context);
    final total = book.chapters ?? (book.ribbon + 8);
    final withNotes = <int>{
      for (final n in store.lib.notes)
        if (n.bookId == book.id) n.chapter
    };
    return Semantics(
      label: 'Chapter ruler, ${book.ribbon} of $total read',
      child: SizedBox(
        height: 22,
        child: CustomPaint(
          size: const Size(double.infinity, 22),
          painter: _RailPainter(
            total: total,
            ribbon: book.isFinished ? total : book.ribbon,
            notes: withNotes,
            read: s.ribbon,
            unread: s.line,
            tick: s.ink,
            dim: s.faint,
          ),
        ),
      ),
    );
  }
}

class _RailPainter extends CustomPainter {
  _RailPainter({
    required this.total,
    required this.ribbon,
    required this.notes,
    required this.read,
    required this.unread,
    required this.tick,
    required this.dim,
  });
  final int total, ribbon;
  final Set<int> notes;
  final Color read, unread, tick, dim;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    final gap = total > 40 ? 1.0 : 2.0;
    final w = (size.width - gap * (total - 1)) / total;
    final barY = size.height - 6;
    for (var i = 1; i <= total; i++) {
      final x = (i - 1) * (w + gap);
      final isRead = i <= ribbon;
      final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, barY, w, 6), const Radius.circular(1.5));
      canvas.drawRRect(r, Paint()..color = isRead ? read : unread);
      // Notes only show as ticks where you can see them.
      if (notes.contains(i) && isRead) {
        canvas.drawCircle(Offset(x + w / 2, barY - 7), 2,
            Paint()..color = tick.withValues(alpha: 0.7));
      }
    }
    // The ribbon end: a small swallowtail marker.
    if (ribbon > 0 && ribbon < total) {
      final x = ribbon * (w + gap) - gap / 2;
      final p = Path()
        ..moveTo(x - 4, 0)
        ..lineTo(x + 4, 0)
        ..lineTo(x + 4, barY - 2)
        ..lineTo(x, barY - 5)
        ..lineTo(x - 4, barY - 2)
        ..close();
      canvas.drawPath(p, Paint()..color = read);
    }
  }

  @override
  bool shouldRepaint(_RailPainter o) =>
      o.total != total || o.ribbon != ribbon || o.notes.length != notes.length || o.read != read;
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.index, required this.labels, required this.onChanged});
  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: s.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              selected: i == index,
              button: true,
              label: labels[i],
              child: GestureDetector(
                onTap: () => onChanged(i),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: i == index ? s.raised : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(labels[i],
                      style: sans(15,
                          weight: i == index ? 650 : 500,
                          color: i == index ? s.ink : s.dim)),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Margin extends StatelessWidget {
  const _Margin({super.key, required this.lens, required this.onName});
  final Lens lens;
  final void Function(String) onName;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final groups = lens.chaptersOfThisBook();
    final folded = lens.foldedInThisBook;
    final earlier = lens.visibleNotes.where((n) => n.bookId != lens.book.id).length;

    if (groups.isEmpty && folded == 0) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(28, 40, 28, 20),
        children: [
          Text('An empty margin.',
              style: serif(26, weight: 400, italic: true, color: s.ink)),
          const SizedBox(height: 10),
          Text(
            'Write a line below whenever something happens. Put @ before a new name '
            '(@Tom Bombadil) and it joins the Codex. After that, SYL spots the name by itself.',
            style: sans(15.5, color: s.dim, height: 1.5),
          ),
          if (earlier > 0) ...[
            const SizedBox(height: 18),
            Text(
                'Your Codex already knows $earlier notes from earlier books in this series.',
                style: sans(15, color: s.dim)),
          ],
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 8, 20, 24),
      children: [
        if (folded > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 0, 14),
            child: FoldedEdge(
              label: folded == 1
                  ? '1 note past your ribbon is folded away. It opens when you get there.'
                  : '$folded notes past your ribbon are folded away. They open when you get there.',
            ),
          ),
        for (var gi = 0; gi < groups.length; gi++)
          _ChapterGroup(
            chapter: groups[gi].key,
            notes: groups[gi].value,
            lens: lens,
            onName: onName,
            isCurrent: groups[gi].key == lens.book.ribbon,
            isLast: gi == groups.length - 1,
          ),
      ],
    );
  }
}

class _ChapterGroup extends StatelessWidget {
  const _ChapterGroup({
    required this.chapter,
    required this.notes,
    required this.lens,
    required this.onName,
    required this.isCurrent,
    required this.isLast,
  });
  final int chapter;
  final List<Note> notes;
  final Lens lens;
  final void Function(String) onName;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The gutter: chapter number, and the ribbon running down the
          // margin through everything you've read.
          SizedBox(
            width: 64,
            child: Stack(
              children: [
                Positioned(
                  left: 20,
                  top: 0,
                  bottom: 0,
                  width: 3,
                  child: ColoredBox(
                      color: isCurrent ? s.ribbon : s.ribbon.withValues(alpha: 0.35)),
                ),
                Positioned(
                  left: 32,
                  top: 6,
                  right: 0,
                  child: Text('$chapter',
                      style: serif(20, weight: 500, color: isCurrent ? s.ribbon : s.dim, height: 1)),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 8 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final n in notes)
                    Semantics(
                      button: true,
                      label: 'Note: ${n.text}. Tap to edit',
                      excludeSemantics: false,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => showNoteEditor(context, lens.book, n),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 4, 6, 10),
                          child: NoteText(n.text, matcher: lens.matcher, onName: onName),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Codex extends StatelessWidget {
  const _Codex({
    super.key,
    required this.lens,
    required this.search,
    required this.focus,
    required this.kind,
    required this.onKind,
    required this.onOpen,
  });
  final Lens lens;
  final TextEditingController search;
  final FocusNode focus;
  final EntryKind? kind;
  final ValueChanged<EntryKind?> onKind;
  final void Function(String) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return ValueListenableBuilder(
      valueListenable: search,
      builder: (context, value, _) {
        final q = value.text;
        var list = lens.search(q);
        if (kind != null) list = list.where((v) => v.entry.kind == kind).toList();
        final noteHits = q.trim().length >= 3 ? lens.searchNotes(q) : const <Note>[];
        final counts = {
          for (final k in EntryKind.values)
            k: lens.entries.where((v) => v.entry.kind == k).length
        };
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            TextField(
              controller: search,
              focusNode: focus,
              textInputAction: TextInputAction.search,
              style: sans(16, color: s.ink),
              decoration: InputDecoration(
                hintText: 'Who is this again?',
                prefixIcon: Icon(Icons.search_rounded, color: s.faint),
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: search.clear),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _Chip(label: 'All', selected: kind == null, onTap: () => onKind(null)),
                for (final k in EntryKind.values)
                  if (counts[k]! > 0)
                    _Chip(
                      label: '${k.plural} ${counts[k]}',
                      icon: kindIcon(k),
                      selected: kind == k,
                      onTap: () => onKind(kind == k ? null : k),
                    ),
              ]),
            ),
            const SizedBox(height: 8),
            if (list.isEmpty && q.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nobody called "$q" yet.',
                        style: serif(20, italic: true, color: s.ink)),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                          backgroundColor: s.raised, foregroundColor: s.ink),
                      onPressed: () async {
                        final k = await pickKind(context, q.trim());
                        if (k == null || !context.mounted) return;
                        final e = StoreScope.read(context)
                            .addEntry(lens.book, q.trim(), k);
                        search.clear();
                        onOpen(e.id);
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: Text('Add "${q.trim()}" to the Codex'),
                    ),
                  ],
                ),
              ),
            for (final v in list) _EntryRow(view: v, lens: lens, onTap: () => onOpen(v.entry.id)),
            if (noteHits.isNotEmpty) ...[
              const SizedBox(height: 18),
              SectionLabel('In your notes'),
              for (final n in noteHits)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 40,
                        child: Text('${n.chapter}',
                            style: serif(16, weight: 500, color: s.dim)),
                      ),
                      Expanded(
                        child: NoteText(n.text,
                            matcher: lens.matcher,
                            onName: onOpen,
                            style: serif(16, color: s.ink, height: 1.4)),
                      ),
                    ],
                  ),
                ),
            ],
            if (lens.foldedEntries > 0 && q.isEmpty) ...[
              const SizedBox(height: 16),
              FoldedEdge(
                label: lens.foldedEntries == 1
                    ? '1 entry you haven\'t met yet is folded away.'
                    : '${lens.foldedEntries} entries you haven\'t met yet are folded away.',
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: Material(
          color: selected ? s.ink : Colors.transparent,
          shape: StadiumBorder(side: BorderSide(color: selected ? s.ink : s.line)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: selected ? s.bg : s.dim),
                  const SizedBox(width: 6),
                ],
                Text(label,
                    style: sans(14, weight: 550, color: selected ? s.bg : s.ink)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.view, required this.lens, required this.onTap});
  final EntryView view;
  final Lens lens;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final e = view.entry;
    final line = view.line;
    return Semantics(
      button: true,
      label: '${e.name}, ${e.kind.label}, ${view.notes.length} notes',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: s.line)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3, right: 14),
                child: Icon(kindIcon(e.kind), size: 20, color: s.faint),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.name, style: serif(20, weight: 480, color: s.ink, height: 1.2)),
                    if (line != null) ...[
                      const SizedBox(height: 4),
                      Text(line.text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: sans(14.5, color: s.dim, height: 1.4)),
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('No notes yet',
                            style: sans(14, color: s.faint)),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${view.notes.length}',
                      style: serif(18, weight: 500, color: s.ink)),
                  Text('ch. ${view.lastChapterSeen}',
                      style: sans(12, color: s.faint, features: tabular)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
