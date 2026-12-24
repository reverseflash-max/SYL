import 'package:material_ui/material_ui.dart';

import '../core/ai.dart' as ai;
import '../core/model.dart';
import '../core/shield.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';

Future<T?> _sheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: child,
      ),
    );

// ---------------------------------------------------------------- recap

Future<void> showRecap(BuildContext context, Book book, Recap r) {
  return _sheet(context, _RecapSheet(book: book, recap: r));
}

class _RecapSheet extends StatelessWidget {
  const _RecapSheet({required this.book, required this.recap});
  final Book book;
  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final store = StoreScope.of(context);
    final lens = store.lens(book);
    final range = recap.fromChapter == recap.toChapter
        ? 'chapter ${recap.toChapter}'
        : 'chapters ${recap.fromChapter} to ${recap.toChapter}';
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        children: [
          Text('PREVIOUSLY', style: sans(12, weight: 700, spacing: 1.6, color: s.ribbon)),
          const SizedBox(height: 6),
          Text('Where you left ${book.title}',
              style: serif(28, weight: 420, color: s.ink, height: 1.1)),
          const SizedBox(height: 6),
          Text('From your notes on $range. Nothing past your ribbon.',
              style: sans(14.5, color: s.dim)),
          const SizedBox(height: 20),
          for (final n in recap.notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 34,
                    child: Text('${n.chapter}',
                        style: serif(16, weight: 500, color: s.faint)),
                  ),
                  Expanded(
                    child: NoteText(n.text,
                        matcher: lens.matcher,
                        style: serif(17, color: s.ink, height: 1.45)),
                  ),
                ],
              ),
            ),
          if (recap.faces.isNotEmpty) ...[
            const SizedBox(height: 10),
            const SectionLabel('Who you\'ll need'),
            for (final v in recap.faces)
              if (lens.lineAvoiding(v, {for (final n in recap.notes) n.id}) case final line)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2, right: 12),
                      child: Icon(kindIcon(v.entry.kind), size: 18, color: s.faint),
                    ),
                    Expanded(
                      child: Text.rich(TextSpan(children: [
                        TextSpan(
                            text: '${v.entry.name}  ',
                            style: serif(17, weight: 560, color: s.ink)),
                        if (line != null)
                          TextSpan(
                              text: line.text,
                              style: sans(14.5, color: s.dim, height: 1.45)),
                      ])),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back to reading'),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- note editor

Future<void> showNoteEditor(BuildContext context, Book book, Note note) {
  return _sheet(context, _NoteEditor(book: book, note: note));
}

class _NoteEditor extends StatefulWidget {
  const _NoteEditor({required this.book, required this.note});
  final Book book;
  final Note note;
  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late final _text = TextEditingController(text: widget.note.text);
  late int chapter = widget.note.chapter;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final store = StoreScope.read(context);
    final max = widget.book.ribbon < 1 ? 1 : widget.book.ribbon;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Text('Edit note', style: serif(24, weight: 450, color: s.ink)),
            const Spacer(),
            IconButton(
              tooltip: 'Delete note',
              icon: Icon(Icons.delete_outline_rounded, color: s.dim),
              onPressed: () {
                final messenger = ScaffoldMessenger.of(context);
                final n = widget.note;
                final unpinned = store.deleteNote(n);
                Navigator.pop(context);
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(
                    content: const Text('Note deleted.'),
                    action: SnackBarAction(
                        label: 'Undo', onPressed: () => store.restoreNote(n, unpinned)),
                  ));
              },
            ),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            style: serif(17, color: s.ink, height: 1.45),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Text('Chapter', style: sans(15, weight: 600, color: s.ink)),
            const Spacer(),
            IconButton(
              tooltip: 'Earlier chapter',
              onPressed: chapter > 1 ? () => setState(() => chapter--) : null,
              icon: const Icon(Icons.remove_rounded),
            ),
            SizedBox(
                width: 44,
                child: Text('$chapter',
                    textAlign: TextAlign.center,
                    style: serif(22, weight: 500, color: s.ink))),
            IconButton(
              tooltip: 'Later chapter',
              onPressed: chapter < max ? () => setState(() => chapter++) : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ]),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              if (_text.text.trim().isEmpty) return;
              store.editNote(widget.note, text: _text.text, chapter: chapter);
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- chapters

Future<void> showChapterPicker(BuildContext context, Book book) async {
  final store = StoreScope.read(context);
  final picked = await _sheet<int>(
      context, _ChapterGrid(book: book, current: book.ribbon, title: 'Move the ribbon', allowZero: true));
  if (picked == null || picked == book.ribbon || !context.mounted) return;
  final from = book.ribbon;
  store.setRibbon(book, picked);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(picked == 0
          ? 'Ribbon moved back to the start.'
          : 'Ribbon moved to chapter $picked.'),
      action: SnackBarAction(label: 'Undo', onPressed: () => store.setRibbon(book, from)),
    ));
}

Future<int?> pickNoteChapter(BuildContext context, Book book, int current) =>
    _sheet<int>(
        context,
        _ChapterGrid(
            book: book,
            current: current,
            title: 'Which chapter is this note about?',
            limit: book.ribbon < 1 ? 1 : book.ribbon));

class _ChapterGrid extends StatelessWidget {
  const _ChapterGrid({
    required this.book,
    required this.current,
    required this.title,
    this.limit,
    this.allowZero = false,
  });
  final Book book;
  final int current;
  final String title;
  final int? limit;
  final bool allowZero;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final total = limit ?? book.chapters ?? (book.ribbon + 20);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: serif(22, weight: 450, color: s.ink)),
            if (limit == null) ...[
              const SizedBox(height: 4),
              Text('Moving back folds away notes past the new spot. Nothing is deleted.',
                  style: sans(14, color: s.dim)),
            ],
            const SizedBox(height: 16),
            Flexible(
              child: GridView.count(
                shrinkWrap: true,
                crossAxisCount: 6,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (var i = allowZero ? 0 : 1; i <= total; i++)
                    Semantics(
                      button: true,
                      selected: i == current,
                      label: i == 0 ? 'Not started' : 'Chapter $i',
                      child: Material(
                        color: i == current
                            ? s.ribbon
                            : (i <= book.ribbon && i > 0 ? s.raised : Colors.transparent),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: i == current ? s.ribbon : s.line),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.pop(context, i),
                          child: Center(
                            child: i == 0
                                ? Icon(Icons.first_page_rounded,
                                    color: i == current ? s.onRibbon : s.dim)
                                : Text('$i',
                                    style: serif(18,
                                        weight: 500,
                                        color: i == current ? s.onRibbon : s.ink)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- finish

Future<void> showFinish(BuildContext context, Book book) =>
    _sheet(context, _FinishSheet(book: book));

class _FinishSheet extends StatefulWidget {
  const _FinishSheet({required this.book});
  final Book book;
  @override
  State<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<_FinishSheet> {
  int rating = 0;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final store = StoreScope.read(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: BookCover(widget.book, width: 90)),
          const SizedBox(height: 18),
          Text('The end of ${widget.book.title}',
              textAlign: TextAlign.center,
              style: serif(26, weight: 420, color: s.ink, height: 1.15)),
          const SizedBox(height: 6),
          Text('Every note opens up. How was it?',
              textAlign: TextAlign.center, style: sans(15, color: s.dim)),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i star${i == 1 ? '' : 's'}',
                  iconSize: 36,
                  onPressed: () => setState(() => rating = i),
                  icon: Icon(
                    i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: i <= rating ? s.ribbon : s.faint,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              store.finishBook(widget.book, rating: rating == 0 ? null : rating);
              Navigator.pop(context);
            },
            child: const Text('Mark it finished'),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- kind

Future<EntryKind?> pickKind(BuildContext context, String name) =>
    _sheet<EntryKind>(context, Builder(builder: (context) {
      final s = Syl.of(context);
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('What is $name?', style: serif(24, weight: 450, color: s.ink)),
            const SizedBox(height: 14),
            for (final k in EntryKind.values)
              ListTile(
                minTileHeight: 56,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: Icon(kindIcon(k), color: s.dim),
                title: Text(k.label, style: sans(16, weight: 550, color: s.ink)),
                onTap: () => Navigator.pop(context, k),
              ),
          ],
        ),
      );
    }));

// ------------------------------------------------------------------ ask

Future<void> showAsk(BuildContext context, Book book, {Entry? about}) =>
    _sheet(context, _AskSheet(book: book, about: about));

class _AskSheet extends StatefulWidget {
  const _AskSheet({required this.book, this.about});
  final Book book;
  final Entry? about;
  @override
  State<_AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<_AskSheet> {
  late final _q = TextEditingController(
      text: widget.about == null ? '' : 'Who is ${widget.about!.name}, so far?');
  bool busy = false;
  ai.GroundedAnswer? answer;
  String? error;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final store = StoreScope.read(context);
    setState(() {
      busy = true;
      error = null;
      answer = null;
    });
    try {
      final a = await ai.ask(store.lib.settings, store.lens(widget.book), _q.text,
          entryId: widget.about?.id);
      if (mounted) setState(() => answer = a);
    } on ai.AiError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final store = StoreScope.of(context);
    final ready = store.lib.settings.aiReady;
    final lens = store.lens(widget.book);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Ask your notes', style: serif(26, weight: 420, color: s.ink)),
          const SizedBox(height: 6),
          Text(
            'The answer is built only from notes up to chapter ${widget.book.ribbon}. '
            'Every sentence must point to the notes it came from, and SYL throws out any that don\'t.',
            style: sans(14.5, color: s.dim, height: 1.45),
          ),
          const SizedBox(height: 16),
          if (!ready) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: s.raised, borderRadius: BorderRadius.circular(16)),
              child: Text(
                'AI is off. SYL works fully without it. To try it, add any OpenAI-compatible '
                'server in Settings: LM Studio or Ollama on your PC, or a cloud API key.',
                style: sans(15, color: s.ink, height: 1.45),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
              },
              child: const Text('Open Settings'),
            ),
          ] else ...[
            TextField(
              controller: _q,
              autofocus: widget.about == null,
              style: sans(16, color: s.ink),
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _go(),
              decoration: const InputDecoration(hintText: 'Why does Strider know so much?'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: busy ? null : _go,
              icon: busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: s.bg))
                  : const Icon(Icons.auto_awesome_outlined, size: 20),
              label: Text(busy ? 'Reading your notes…' : 'Ask'),
            ),
            if (error != null) ...[
              const SizedBox(height: 14),
              Text(error!, style: sans(15, color: s.ribbon)),
            ],
            if (answer != null) ...[
              const SizedBox(height: 18),
              if (answer!.sentences.isEmpty)
                Text('Nothing in the answer could be backed by your notes, so none of it is shown.',
                    style: serif(17, italic: true, color: s.ink)),
              for (final g in answer!.sentences)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '${g.text} ', style: serif(17, color: s.ink, height: 1.45)),
                    for (final id in g.noteIds)
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Tooltip(
                          message: answer!.refs[id]!.text,
                          triggerMode: TooltipTriggerMode.tap,
                          child: Container(
                            margin: const EdgeInsets.only(right: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                                color: s.ribbonWash, borderRadius: BorderRadius.circular(6)),
                            child: Text('ch.${answer!.refs[id]!.chapter}',
                                style: sans(12, weight: 650, color: s.ribbon)),
                          ),
                        ),
                      ),
                  ])),
                ),
              if (answer!.dropped > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(children: [
                    Icon(Icons.shield_outlined, size: 16, color: s.dim),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${answer!.dropped} sentence${answer!.dropped == 1 ? ' was' : 's were'} '
                        'removed because your notes don\'t back ${answer!.dropped == 1 ? 'it' : 'them'}.',
                        style: sans(13.5, color: s.dim),
                      ),
                    ),
                  ]),
                ),
            ],
            if (lens.visibleNotes.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('There are no notes to answer from yet.',
                    style: sans(14, color: s.dim)),
              ),
          ],
        ],
      ),
    );
  }
}
