// The jot bar: the one thing you do in SYL, always under your thumb.

import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import '../core/shield.dart';
import 'sheets.dart';
import 'theme.dart';
import 'widgets.dart';

class Composer extends StatefulWidget {
  const Composer({super.key, required this.book, required this.lens});
  final Book book;
  final Lens lens;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  int? _chapter;
  List<String> _newNames = const [];

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// A chapter picked for this note, never past the ribbon: if you move the
  /// ribbon back, an old pick can't drag it forward again.
  int get chapter {
    final b = widget.book;
    final top = b.ribbon < 1 ? 1 : b.ribbon;
    final c = _chapter ?? top;
    return c > top ? top : c;
  }

  /// The word being typed, if it looks like the start of a name.
  ({int start, String word})? _currentWord() {
    final sel = _text.selection;
    final t = _text.text;
    if (!sel.isValid || sel.start != sel.end) return null;
    final end = sel.start;
    var start = end;
    while (start > 0 && !RegExp(r'[\s,.;:!?"“(]').hasMatch(t[start - 1])) {
      start--;
    }
    final word = t.substring(start, end);
    if (word.isEmpty) return null;
    final bare = word.startsWith('@') ? word.substring(1) : word;
    if (bare.isEmpty) return (start: start, word: word);
    if (!word.startsWith('@') && bare[0] == bare[0].toLowerCase()) return null;
    return (start: start, word: word);
  }

  List<EntryView> _suggestions() {
    final w = _currentWord();
    if (w == null) return const [];
    final bare = w.word.startsWith('@') ? w.word.substring(1) : w.word;
    if (bare.isEmpty) return widget.lens.recentEntries().take(6).toList();
    final hits = widget.lens.search(bare);
    // Don't suggest what's already typed in full.
    return hits
        .where((v) => !v.names.any((n) => n == bare))
        .take(6)
        .toList();
  }

  void _complete(EntryView v) {
    final w = _currentWord();
    if (w == null) return;
    final t = _text.text;
    final end = _text.selection.start;
    final name = v.entry.name;
    final next = '${t.substring(0, w.start)}$name ${t.substring(end)}';
    _text.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: w.start + name.length + 1),
    );
  }

  void _send() {
    final raw = _text.text.trim();
    if (raw.isEmpty) return;
    final store = StoreScope.read(context);
    final res = store.addNote(widget.book, raw, chapter: chapter);
    if (res == null) return;
    _text.clear();
    setState(() {
      _newNames = res.unknown;
      _chapter = null;
    });
    if (res.created.isNotEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Added to the Codex: ${res.created.map((e) => e.name).join(', ')}.',
            ),
            duration: const Duration(seconds: 3),
          ),
        );
    }
  }

  Future<void> _fileName(String name) async {
    final kind = await pickKind(context, name);
    if (kind == null || !mounted) return;
    StoreScope.read(context)
        .addEntry(widget.book, name, kind, chapter: chapter);
    setState(() => _newNames = _newNames.where((n) => n != name).toList());
  }

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final suggestions = _focus.hasFocus ? _suggestions() : const <EntryView>[];
    final canSend = _text.text.trim().isNotEmpty;
    final bottom = MediaQuery.of(context).viewPadding.bottom;
    final keyboard = MediaQuery.of(context).viewInsets.bottom > 0;

    // Taps on the suggestion chips belong to the text box, so they don't
    // close the keyboard before the chip can take the tap.
    return TextFieldTapRegion(
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              color: s.surface.withValues(alpha: 0.92),
              border: Border(top: BorderSide(color: s.line)),
            ),
            padding: EdgeInsets.fromLTRB(
              12,
              8,
              12,
              10 + (keyboard ? 0 : bottom),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (suggestions.isNotEmpty)
                  _ChipRow(
                    children: [
                      for (final v in suggestions)
                        _SmallChip(
                          icon: kindIcon(v.entry.kind),
                          label: v.entry.name,
                          onTap: () => _complete(v),
                        ),
                    ],
                  )
                else if (_newNames.isNotEmpty)
                  _ChipRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 4, left: 4),
                        child: Text(
                          'New here?',
                          style: sans(13.5, weight: 600, color: s.dim),
                        ),
                      ),
                      for (final n in _newNames)
                        _SmallChip(
                          icon: Icons.add_rounded,
                          label: n,
                          onTap: () => _fileName(n),
                        ),
                      IconButton(
                        tooltip: 'Dismiss',
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: s.faint,
                        ),
                        onPressed: () => setState(() => _newNames = const []),
                      ),
                    ],
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Semantics(
                      button: true,
                      label: 'This note is for chapter $chapter. Change',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          final c = await pickNoteChapter(
                            context,
                            widget.book,
                            chapter,
                          );
                          if (c != null) setState(() => _chapter = c);
                        },
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: s.ribbonWash,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'CH',
                                style: sans(
                                  9.5,
                                  weight: 700,
                                  spacing: 1,
                                  color: s.ribbon,
                                ),
                              ),
                              Text(
                                '$chapter',
                                style: serif(
                                  19,
                                  weight: 600,
                                  color: s.ribbon,
                                  height: 1.05,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _text,
                        focusNode: _focus,
                        minLines: 1,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        style: serif(17, color: s.ink, height: 1.35),
                        onTapOutside: (_) => _focus.unfocus(),
                        decoration: InputDecoration(
                          hintText: 'What just happened?',
                          hintStyle: serif(17, italic: true, color: s.faint),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: 'Save note',
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: canSend ? s.ink : s.raised,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: canSend ? _send : null,
                          child: Icon(
                            Icons.arrow_upward_rounded,
                            color: canSend ? s.bg : s.faint,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final c in children)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(child: c),
            ),
        ],
      ),
    ),
  );
}

class _SmallChip extends StatelessWidget {
  const _SmallChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Material(
      color: s.raised,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: s.dim),
              const SizedBox(width: 6),
              Text(label, style: sans(14, weight: 550, color: s.ink)),
            ],
          ),
        ),
      ),
    );
  }
}
