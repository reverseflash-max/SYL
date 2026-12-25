// Adding a book, and changing one. The name is all you type: the author, the
// cover, the series and the chapters are looked up.

import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/book_text.dart';
import '../core/cast_list.dart';
import '../core/lookup.dart';
import '../core/store.dart';
import 'book_cover.dart';
import 'list_page.dart';
import 'theme.dart';
import 'widgets.dart';

class BookPage extends StatefulWidget {
  const BookPage({super.key, this.bookId, this.half});
  final String? bookId;

  /// Half filled in, then left.
  final HalfBook? half;
  @override
  State<BookPage> createState() => _BookPageState();
}

typedef HalfBook = ({
  List<String> typed, int? hue, bool handHue, bool more, bool series1, BookIndex? text, FoundBook? chosen, Uint8List? cover, List<String> names, //
});

class _BookPageState extends State<BookPage> {
  final _title = TextEditingController(), _author = TextEditingController();
  final _chapters = TextEditingController(), _at = TextEditingController();
  final _series = TextEditingController(), _number = TextEditingController(text: '1');
  int? _hue;
  bool _more = false, _busy = false, _ready = false;
  BookIndex? _text;
  String? _problem;

  // Looking the book up.
  Timer? _wait;
  int _asked = 0;
  List<FoundBook> _hits = const [];
  bool _looking = false, _offline = false;
  FoundBook? _chosen;
  Uint8List? _cover;
  bool _handHue = false;
  List<String> _names = const [];
  bool _series1 = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final b = StoreScope.read(context).lib.book(widget.bookId);
    if (b != null) {
      _title.text = b.title;
      _author.text = b.author;
      _chapters.text = b.chapters?.toString() ?? '';
      _series.text = b.series ?? '';
      _number.text = '${b.seriesIndex}';
      _hue = b.hue % 6;
      _more = b.series != null;
    }
    _was = [for (final c in _boxes) c.text];
    if (widget.half case final h?) {
      for (final (i, c) in _boxes.indexed) {
        c.text = h.typed[i];
      }
      _hue = h.hue;
      _handHue = h.handHue;
      _more = h.more;
      _series1 = h.series1;
      _text = h.text;
      _chosen = h.chosen;
      _cover = h.cover;
      _names = h.names;
    }
    for (final c in _boxes.skip(1)) {
      c.addListener(() => setState(() {}));
    }
    _title.addListener(() => setState(() {}));
  }

  late final _boxes = [_title, _author, _chapters, _at, _series, _number];
  List<String> _was = const [];
  bool get _changed => _text != null || _chosen != null || _handHue || [for (final (i, c) in _boxes.indexed) c.text != _was[i]].contains(true);

  Future<void> _list(String s) async {
    final id = await openPage<String>(
        context, _hue ?? StoreScope.read(context).freeHue, ListPage(text: s, title: _title.text.trim(), at: _at.text.trim()));
    if (id != null && mounted) Navigator.pop(context, id);
  }

  void _typed(String v) {
    _wait?.cancel();
    final q = v.trim();
    if (q.length < 3 || q == _chosen?.title) {
      return setState(() {
        _asked++;
        _looking = false;
        _hits = const [];
      });
    }
    _wait = Timer(const Duration(milliseconds: 450), () => _look(q));
  }

  Future<void> _look(String q) async {
    final mine = ++_asked;
    final lookup = StoreScope.read(context).lookup;
    setState(() {
      _looking = true;
      _offline = false;
    });
    try {
      final hits = await lookup.search(q);
      if (mounted && mine == _asked) setState(() => _hits = hits);
    } on LookupError {
      if (mounted && mine == _asked) setState(() => _offline = true);
    } finally {
      if (mounted && mine == _asked) setState(() => _looking = false);
    }
  }

  Future<void> _choose(FoundBook f) async {
    FocusScope.of(context).unfocus();
    final lookup = StoreScope.read(context).lookup;
    final mine = ++_asked;
    setState(() {
      _chosen = f;
      _hits = const [];
      _cover = null;
      _names = const [];
      _title.text = f.title;
      _author.text = f.author;
      _looking = true;
    });
    final cover = f.coverId == null ? null : lookup.cover(f.coverId!);
    final facts = lookup.facts(f);
    final art = await cover;
    final hue = art == null ? null : await paperFor(art);
    if (!mounted || mine != _asked) return;
    setState(() {
      _cover = art;
      if (!_handHue && hue != null) _hue = hue;
    });
    final got = await facts;
    if (!mounted || mine != _asked) return;
    setState(() {
      _looking = false;
      // What the reader typed, or their own file, knows better.
      if (_text == null && got.chapters.isNotEmpty && (_chapters.text.isEmpty || _chapters.text == '${got.chapters.length}')) {
        _names = got.chapters;
        _chapters.text = '${got.chapters.length}';
      }
      if (_series.text.trim().isEmpty && got.series != null) {
        _series.text = got.series!;
        _number.text = '${got.number ?? 1}';
        _series1 = true;
      }
    });
  }

  void _notThis() => setState(() {
        _asked++;
        _looking = false;
        if (_names.isNotEmpty) _chapters.clear();
        if (_series1) _series.clear();
        _chosen = null;
        _cover = null;
        _names = const [];
        _series1 = false;
        _author.clear();
      });

  @override
  void dispose() {
    _wait?.cancel();
    for (final c in [_title, _author, _chapters, _at, _series, _number]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _file() async {
    setState(() => _problem = null);
    try {
      final picked = await FilePicker.pickFiles();
      if (picked.isEmpty || !mounted) return;
      setState(() => _busy = true);
      final bytes = await picked.first.readAsBytes();
      if (widget.bookId == null && bytes.length < 400000 && !bytes.take(4000).contains(0)) {
        // A list of the characters, not the book itself.
        final s = readText(bytes);
        if (readCastList(s).convincing) {
          if (mounted) setState(() => _busy = false);
          if (mounted) await _list(s);
          return;
        }
      }
      final (t, ix) = await openBookFile(bytes, picked.first.name);
      if (!mounted) return;
      _text = ix;
      if (_title.text.trim().isEmpty) _title.text = t.title;
      if (_author.text.trim().isEmpty) _author.text = t.author;
      _chapters.text = '${ix.chapters.length}';
    } on BookTextError catch (e) {
      _problem = e.message;
    } catch (_) {
      _problem = "SYL couldn't open that file.";
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _save(Store store) {
    final had = widget.bookId == null ? store.sameBook(_title.text) : null;
    if (had != null) return Navigator.pop(context, had.id);
    final title = _title.text.trim(), series = _series.text.trim();
    var chapters = int.tryParse(_chapters.text.trim());
    if (chapters != null && chapters < 1) chapters = null;
    final on = int.tryParse(_at.text.trim());
    if (_text == null && chapters != null && on != null && on > chapters) chapters = on;
    var number = int.tryParse(_number.text.trim()) ?? 1;
    final b = store.lib.book(widget.bookId);
    if (series.isNotEmpty) {
      // Books in one series need different numbers, or their order is lost.
      final taken = {
        for (final x in store.lib.books)
          if (x.id != b?.id && (x.series ?? '').trim().toLowerCase() == series.toLowerCase()) x.seriesIndex
      };
      while (taken.contains(number)) {
        number++;
      }
    }
    if (b == null) {
      final made = store.addBook(
        title: title,
        author: _author.text,
        chapters: chapters,
        // On chapter 5 means four are read, but what you remember from it
        // belongs to 5.
        chapter: int.tryParse(_at.text.trim()) ?? 0,
        series: series,
        seriesIndex: number,
        hue: _hue,
        text: _text,
        coverId: _chosen?.coverId,
        cover: _cover,
        chapterNames: chapters == _names.length ? _names : null,
      );
      return Navigator.pop(context, made.id);
    }
    store.asOne(() {
      store.updateBook(b, (b) => b
        ..title = title
        ..author = _author.text.trim()
        ..chapters = chapters
        ..series = series.isEmpty ? null : series
        ..seriesIndex = number
        ..hue = _hue ?? b.hue);
      if (_chosen != null) {
        if (_names.isNotEmpty && chapters == _names.length) store.updateBook(b, (b) => b.chapterNames = _names);
        if (_chosen!.coverId != null) store.setCover(b, _chosen!.coverId, _cover);
      }
      if (_text != null) store.attachText(b, _text!);
    });
    if (_changed) showSlip(context, 'Book details changed.', onUndo: store.undo);
    Navigator.pop(context);
  }

  /// What the name turned up: a few books to tap, then the one you tapped.
  Widget _found(BuildContext context, int hue) {
    final p = Paper.of(context);
    if (_chosen case final f?) {
      final n = int.tryParse(_chapters.text);
      final series = _series.text.trim();
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          DrawnCover(title: f.title, hue: hue, width: 104, bytes: _cover),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (f.author.isNotEmpty) Text(f.author, style: text(20, weight: FontWeight.w700, color: p.ink)),
              if (f.year != null) Text('First published ${f.year}', style: text(17, color: p.ink)),
              if (series.isNotEmpty) Text('Book ${_number.text} of $series', style: text(17, color: p.ink)),
              if (n != null) Text(plural(n, 'chapter'), style: text(17, color: p.ink)),
              if (_looking) Text('Finding the rest…', style: text(17, color: p.soft)),
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 44)),
                onPressed: _notThis,
                child: Text('Not this one', style: text(17, weight: FontWeight.w700, color: p.ink).copyWith(decoration: TextDecoration.underline)),
              ),
            ]),
          ),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_looking)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(color: p.ink, backgroundColor: p.land, minHeight: 4),
        ),
      for (final (i, f) in _hits.indexed)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Material(
            color: p.field,
            shape: Cut(f.title.length + i, 4),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _choose(f),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(children: [
                  _Thumb(f, key: ValueKey(f.key), hue: (hue + i) % 6),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(f.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: sign(21, color: p.ink)),
                      Text([if (f.author.isNotEmpty) f.author, if (f.year != null) '${f.year}'].join(', '), style: text(17, color: p.ink)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      if (_offline)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text("Couldn't look it up just now. The name is enough to start.", style: text(17.5, color: p.ink)),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final b = store.lib.book(widget.bookId);
    if (widget.bookId != null && b == null) return const SizedBox.shrink();
    final hue = (_hue ?? b?.hue ?? store.freeHue) % 6;
    return OnPaper(
      hue: hue,
      child: Builder(builder: (context) {
        final p = Paper.of(context);
        final linked = _text != null || (b?.hasText ?? false);
        return KeepsWords(
          typed: _changed,
          again: () => BookPage(bookId: widget.bookId, half: (
            typed: [for (final c in _boxes) c.text], hue: _hue, handHue: _handHue, more: _more, series1: _series1, text: _text, chosen: _chosen, cover: _cover, names: _names, //
          )),
          child: Scaffold(
            body: SafeArea(
              child: Column(children: [
                PageTop(b == null ? 'Add a book' : 'Book details', close: true),
                Expanded(
                  child: Narrow(
                    fill: true,
                    child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                      Field(
                          controller: _title,
                          label: 'Title',
                          hint: 'Mistborn',
                          autofocus: b == null,
                          style: sign(28, color: p.ink),
                          caps: TextCapitalization.words,
                          onChanged: _typed,
                          action: TextInputAction.search,
                          onSubmit: (v) {
                            _wait?.cancel();
                            if (v.trim().length > 2 && v.trim() != _chosen?.title) _look(v.trim());
                          }),
                      _found(context, hue),
                      const SizedBox(height: 14),
                      if (store.sameBook(_title.text, except: b?.id) case final twin?) ...[
                        Label(b == null ? '${twin.title} is already on your shelf.' : 'There are two of these on your shelf.'),
                        if (b != null) ...[
                          const SizedBox(height: 6),
                          Slab('Put both on one map', size: 19, onTap: () {
                            final keep = store.joinBooks(b, twin);
                            showSlip(context, 'Both are on one map now.', onUndo: store.undo);
                            Navigator.pop(context, !identical(keep, b));
                          }),
                        ],
                        const SizedBox(height: 14),
                      ],
                      if (b != null && b.coverId == null && _chosen == null && _hits.isEmpty) ...[
                        Slab(_looking ? 'Looking…' : 'Find its cover and chapters', size: 19, onTap: _looking ? null : () => _look(_title.text.trim())),
                        const SizedBox(height: 14),
                      ],
                      if (b == null) ...[
                        Field(controller: _at, label: 'Which chapter are you on?', hint: '1', keyboard: TextInputType.number),
                        const SizedBox(height: 18),
                      ],
                      Material(
                        color: p.land,
                        shape: const Cut(9, 6),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Text(linked ? 'SYL is reading along' : 'Got the EPUB?', style: sign(24, color: p.ink)),
                            const SizedBox(height: 4),
                            Text(
                                linked
                                    ? '${_text == null ? '' : 'Found ${plural(_text!.chapters.length, 'chapter')}. '}Each time you finish one, SYL shows you who was new in it.'
                                    : 'Add the file and SYL finds the characters for you, one chapter at a time. It never looks past where you are.',
                                style: text(18.5, color: p.ink)),
                            if (_problem != null) ...[
                              const SizedBox(height: 8),
                              Text(_problem!, style: text(18.5, weight: FontWeight.w700, color: p.ink)),
                            ],
                            const SizedBox(height: 12),
                            if (_busy)
                              LinearProgressIndicator(color: p.ink, backgroundColor: p.ground, minHeight: 6)
                            else
                              Slab(linked ? 'Use another file' : 'Add the EPUB or text file', size: 20, onTap: _file),
                          ]),
                        ),
                      ),
                      if (b == null) ...[
                        const SizedBox(height: 14),
                        Material(
                          color: p.land,
                          shape: const Cut(5, 6),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Text('Got a list of the characters?', style: sign(24, color: p.ink)),
                              const SizedBox(height: 4),
                              Text('Put them all on the map at once, with their groups and how they are connected.', style: text(18.5, color: p.ink)),
                              const SizedBox(height: 12),
                              Slab('Bring in the list', size: 20, onTap: () => _list('')),
                            ]),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      const Label('Paper'),
                      const SizedBox(height: 6),
                      Row(children: [
                        for (var i = 0; i < 6; i++)
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                              child: Semantics(
                                button: true,
                                label: paperNames[i],
                                selected: hue == i,
                                child: Material(
                                  color: Paper(i, dark: p.dark).land,
                                  shape: Cut(i + 2, 5),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () => setState(() {
                                      _hue = i;
                                      _handHue = true;
                                    }),
                                    child: SizedBox(
                                        height: 54, child: hue == i ? Icon(Icons.check_sharp, color: p.ink, size: 28) : null),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 18),
                      if (!_more)
                        Slab('Author, chapters, series', size: 19, onTap: () => setState(() => _more = true))
                      else ...[
                        Field(controller: _author, label: 'Author', caps: TextCapitalization.words),
                        const SizedBox(height: 14),
                        Field(controller: _chapters, label: 'How many chapters?', hint: "Leave empty if you don't know", keyboard: TextInputType.number),
                        const SizedBox(height: 14),
                        Field(
                            controller: _series,
                            label: 'Series',
                            hint: 'Books in one series share their people',
                            caps: TextCapitalization.words,
                            onChanged: (_) => setState(() {})),
                        if (_series.text.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Field(controller: _number, label: 'Book number in the series', keyboard: TextInputType.number),
                        ],
                      ],
                      if (b != null) ...[
                        const SizedBox(height: 28),
                        Slab('Delete this book and its map', size: 19, ink: p.enemy, onTap: () {
                          showSlip(context, '${b.title} is gone.', onUndo: store.undo);
                          Navigator.pop(context, true);
                          store.deleteBook(b);
                        }),
                      ],
                    ]),
                  ),
                ),
                SaveBar(
                    label: b != null ? 'Save' : (store.sameBook(_title.text) == null ? 'Start the map' : 'Open it'),
                    onTap: _title.text.trim().isEmpty || _busy ? null : () => _save(store)),
              ]),
            ),
          ),
        );
      }),
    );
  }
}

class _Thumb extends StatefulWidget {
  const _Thumb(this.book, {super.key, required this.hue});
  final FoundBook book;
  final int hue;
  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  late final Future<Uint8List?>? _art =
      widget.book.coverId == null ? null : StoreScope.read(context).lookup.cover(widget.book.coverId!, small: true);
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _art,
        builder: (_, s) => DrawnCover(title: widget.book.title, hue: widget.hue, width: 44, bytes: s.data),
      );
}
