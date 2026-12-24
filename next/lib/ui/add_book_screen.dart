import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import 'theme.dart';
import 'widgets.dart';

class _Found {
  _Found(this.title, this.author, this.coverId);
  final String title;
  final String author;
  final int? coverId;
  String? get cover =>
      coverId == null ? null : 'https://covers.openlibrary.org/b/id/$coverId-M.jpg';
}

/// Open Library search. Only titles, authors and covers are used: no
/// descriptions, which can give the plot away.
Future<List<_Found>> _search(String q) async {
  final uri = Uri.https('openlibrary.org', '/search.json', {
    'q': q,
    'fields': 'title,author_name,cover_i',
    'limit': '8',
  });
  final res = await http.get(uri).timeout(const Duration(seconds: 12));
  if (res.statusCode != 200) return const [];
  final docs = (jsonDecode(res.body) as Map)['docs'] as List? ?? const [];
  return [
    for (final d in docs.cast<Map>())
      _Found(
        d['title'] as String? ?? '',
        ((d['author_name'] as List?)?.cast<String>() ?? const []).join(', '),
        (d['cover_i'] as num?)?.toInt(),
      )
  ];
}

class AddBookScreen extends StatefulWidget {
  const AddBookScreen({super.key, this.editing});
  final Book? editing;
  @override
  State<AddBookScreen> createState() => _AddBookScreenState();
}

class _AddBookScreenState extends State<AddBookScreen> {
  late final _title = TextEditingController(text: widget.editing?.title);
  late final _author = TextEditingController(text: widget.editing?.author);
  late final _chapters =
      TextEditingController(text: widget.editing?.chapters?.toString());
  late final _series = TextEditingController(text: widget.editing?.series);
  late final _seriesIndex =
      TextEditingController(text: widget.editing?.seriesIndex.toString() ?? '1');
  late BookStatus status = widget.editing?.status ?? BookStatus.reading;
  late String? cover = widget.editing?.coverUrl;
  final _query = TextEditingController();
  List<_Found> found = const [];
  bool searching = false;
  String? searchError;

  @override
  void dispose() {
    for (final c in [_title, _author, _chapters, _series, _seriesIndex, _query]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _find() async {
    if (_query.text.trim().length < 2) return;
    setState(() {
      searching = true;
      searchError = null;
    });
    try {
      final r = await _search(_query.text.trim());
      setState(() {
        found = r;
        if (r.isEmpty) searchError = 'Nothing found. Type the details below instead.';
      });
    } catch (_) {
      setState(() => searchError = 'No connection. Type the details below instead.');
    } finally {
      setState(() => searching = false);
    }
  }

  void _save() {
    final store = StoreScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final title = _title.text.trim();
    if (title.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Give the book a title first.')));
      return;
    }
    var chapters = int.tryParse(_chapters.text.trim());
    if (chapters != null && chapters <= 0) chapters = null;
    var idx = int.tryParse(_seriesIndex.text.trim()) ?? 1;
    if (idx < 1) idx = 1;
    final e = widget.editing;
    final series = _series.text.trim().toLowerCase();
    // Books in one series need different numbers, or the shield can't tell
    // which comes first. A new book takes the next free number.
    if (series.isNotEmpty) {
      final taken = {
        for (final b in store.lib.books)
          if (b.id != e?.id && (b.series ?? '').trim().toLowerCase() == series) b.seriesIndex
      };
      if (taken.contains(idx)) {
        if (e == null && _seriesIndex.text.trim() == '1') {
          idx = taken.reduce((a, b) => a > b ? a : b) + 1;
        } else {
          messenger.showSnackBar(SnackBar(
              content: Text('Book $idx of that series is already on your shelf. Pick another number.')));
          return;
        }
      }
    }
    if (e != null && chapters != null) {
      final highest = store.lib.notes
          .where((n) => n.bookId == e.id)
          .fold<int>(0, (m, n) => n.chapter > m ? n.chapter : m);
      if (chapters < highest) {
        messenger.showSnackBar(SnackBar(
            content: Text('You have notes up to chapter $highest, so it has at least $highest chapters.')));
        return;
      }
    }
    if (e == null) {
      final b = store.addBook(
        title: title,
        author: _author.text,
        chapters: chapters,
        series: _series.text,
        seriesIndex: idx,
        status: status,
        coverUrl: cover,
      );
      if (status == BookStatus.finished) store.finishBook(b);
    } else {
      store.updateBook(e, (b) {
        b.title = title;
        b.author = _author.text.trim();
        b.chapters = chapters;
        b.series = _series.text.trim().isEmpty ? null : _series.text.trim();
        b.seriesIndex = idx;
        b.coverUrl = cover;
        if (status != b.status) {
          b.status = status;
          if (status == BookStatus.finished) b.finishedAt ??= DateTime.now();
          if (status == BookStatus.reading) b.startedAt ??= DateTime.now();
        }
      });
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final editing = widget.editing != null;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: s.bg,
        surfaceTintColor: Colors.transparent,
        title: Text(editing ? 'Edit book' : 'Add a book', style: serif(22, weight: 450, color: s.ink)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          if (!editing) ...[
            TextField(
              controller: _query,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _find(),
              decoration: InputDecoration(
                hintText: 'Search by title or author',
                prefixIcon: Icon(Icons.search_rounded, color: s.faint),
                suffixIcon: searching
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                    : IconButton(
                        tooltip: 'Search', icon: const Icon(Icons.arrow_forward_rounded), onPressed: _find),
              ),
            ),
            if (searchError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(searchError!, style: sans(14, color: s.dim)),
              ),
            if (found.isNotEmpty)
              SizedBox(
                height: 220,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(top: 14),
                  children: [
                    for (final f in found)
                      Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: InkWell(
                          onTap: () => setState(() {
                            _title.text = f.title;
                            _author.text = f.author;
                            cover = f.cover;
                            found = const [];
                          }),
                          child: SizedBox(
                            width: 90,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                BookCover(
                                  Book(id: 'x', title: f.title, author: f.author, coverUrl: f.cover),
                                  width: 90,
                                ),
                                const SizedBox(height: 6),
                                Text(f.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: sans(12.5, weight: 600, color: s.ink)),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
          ],
          if (_title.text.isNotEmpty || cover != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: BookCover(
                    Book(id: 'p', title: _title.text, author: _author.text, coverUrl: cover),
                    width: 110),
              ),
            ),
          TextField(
            controller: _title,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _author,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Author'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _chapters,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Chapters', helperText: 'From the contents page. You can leave it empty.'),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _series,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Series (optional)'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _seriesIndex,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Book no.'),
              ),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text('Books in one series share a Codex. The shield knows their order.',
                style: sans(13, color: s.faint)),
          ),
          const SizedBox(height: 20),
          SegmentedButton<BookStatus>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: BookStatus.reading, label: Text('Reading')),
              ButtonSegment(value: BookStatus.upNext, label: Text('Up next')),
              ButtonSegment(value: BookStatus.finished, label: Text('Finished')),
            ],
            selected: {status},
            onSelectionChanged: (v) => setState(() => status = v.first),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: Text(editing ? 'Save' : 'Add to the shelf')),
          if (editing) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () async {
                final store = StoreScope.read(context);
                final nav = Navigator.of(context);
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Delete this book?'),
                    content: const Text(
                        'Its notes go with it. Codex entries stay if another book in the series uses them.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                    ],
                  ),
                );
                if (ok == true) {
                  store.deleteBook(widget.editing!);
                  nav.popUntil((r) => r.isFirst);
                }
              },
              child: Text('Delete book', style: sans(15, weight: 600, color: s.ribbon)),
            ),
          ],
        ],
      ),
    );
  }
}
