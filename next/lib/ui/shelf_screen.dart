// A bookshelf. What you're reading stands face out with its people beside it.
// Everything else is spines, as wide as the book is long.

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import '../core/store.dart';
import 'book_cover.dart';
import 'book_page.dart';
import 'book_screen.dart';
import 'face.dart';
import 'open_book.dart';
import 'pop_up.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';
import 'year_screen.dart';

const shelfHue = 5;

class ShelfScreen extends StatelessWidget {
  const ShelfScreen({super.key});

  @override
  Widget build(BuildContext context) => const OnPaper(hue: shelfHue, child: _Shelf());
}

void _open(BuildContext context, Book b) =>
    Navigator.of(context).push(openBook<void>(context, b, BookScreen(bookId: b.id)));

String _where(Book b) => switch (b.status) {
      BookStatus.finished => 'Finished',
      _ when b.chapter == 0 => 'Not started',
      _ => 'Chapter ${b.chapter}${b.chapters != null ? ' of ${b.chapters}' : ''}',
    };

class _Shelf extends StatelessWidget {
  const _Shelf();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final books = store.shelf;
    final reading = [for (final b in books) if (b.status == BookStatus.reading) b];
    final rest = [for (final b in books) if (b.status != BookStatus.reading) b];
    Widget warn(String s) => Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          padding: const EdgeInsets.all(14),
          color: p.ink,
          child: Text(s, style: text(18, weight: FontWeight.w700, color: p.ground)),
        );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(padding: EdgeInsets.only(bottom: 20 + MediaQuery.of(context).padding.bottom), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 8, 14),
                child: Row(children: [
                  // The name is a logo: it doesn't grow with the text size.
                  Text('SYL', textScaler: TextScaler.noScaling, style: sign(48, color: p.ink)),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => openPage<void>(context, shelfHue, const YearScreen()),
                        child: Text('Everyone you met', textAlign: TextAlign.right, style: sign(20, color: p.ink)),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Settings',
                    icon: Icon(Icons.settings_sharp, color: p.ink, size: 27),
                    onPressed: () => openPage<void>(context, shelfHue, const SettingsScreen()),
                  ),
                ]),
              ),
              if (store.saveError != null) warn("SYL couldn't save your last change. Is the phone's storage full?"),
              if (store.recoveredFrom != null)
                warn("Your library file couldn't be read, so SYL started a new one. The old file is kept."),
              for (final b in reading) _Reading(b),
              if (rest.isNotEmpty) _Spines(rest),
              if (books.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 30, 22, 20),
                  child: Column(children: [
                    const PopUp(width: 220),
                    const SizedBox(height: 14),
                    Text('What are you reading?', textAlign: TextAlign.center, style: sign(44, color: p.ink)),
                  ]),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Slab('Add a book', icon: Icons.add_sharp, strong: true, size: 25, height: 64, onTap: () async {
                    final id = await openPage<Object>(context, store.freeHue, const BookPage());
                    if (id is! String || !context.mounted) return;
                    if (store.lib.book(id) case final b?) _open(context, b);
                  }),
                  if (store.hasSamples) ...[
                    const SizedBox(height: 8),
                    Slab('Clear away the sample books', size: 19, onTap: () => _clear(context, store)),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  void _clear(BuildContext context, Store store) {
    store.removeSamples();
    showSlip(context, 'Samples cleared away.', onUndo: store.addSamples);
  }
}

/// The board the books stand on.
class _Board extends StatelessWidget {
  const _Board();
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(height: 11, color: p.dark ? p.field : p.soft),
      Container(height: 5, color: p.land),
      const SizedBox(height: 20),
    ]);
  }
}

class _Reading extends StatelessWidget {
  const _Reading(this.book);
  final Book book;

  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final cast = StoreScope.of(context).cast(book);
    final people = [for (final x in cast.find('')) if (x.kind == Kind.person) x];
    // Whoever leads the story is on the drawn cover already.
    final beside = StoreScope.of(context).cover(book) == null ? people.skip(1).toList() : people;
    final line = [_where(book), if (book.sample) 'sample'].join(', ');
    return Semantics(
      button: true,
      label: '${book.title}. $line. ${peopleCount(people.length)}',
      excludeSemantics: true,
      onTap: () => _open(context, book),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        InkWell(
          onTap: () => _open(context, book),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 10, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              BookCover(book, width: 112),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: sign(26, color: p.ink)),
                  const SizedBox(height: 2),
                  Text(line, style: text(17, weight: FontWeight.w700, color: p.ink)),
                  Text(people.isEmpty ? 'Nobody met yet' : peopleCount(people.length), style: text(17, color: p.ink)),
                  const SizedBox(height: 6),
                  LayoutBuilder(builder: (context, box) {
                    const size = 68.0, step = 47.0;
                    final n = min(beside.length, max(1, ((box.maxWidth - size) / step).floor() + 1));
                    return SizedBox(
                      height: beside.isEmpty ? 0 : size,
                      child: Stack(clipBehavior: Clip.none, children: [
                        for (var i = n - 1; i >= 0; i--)
                          Positioned(left: i * step, bottom: 0, child: Face(cast.look(beside[i]), size: size)),
                      ]),
                    );
                  }),
                ]),
              ),
            ]),
          ),
        ),
        const _Board(),
      ]),
    );
  }
}

class _Spines extends StatelessWidget {
  const _Spines(this.books);
  final List<Book> books;

  double _wide(Book b) => (30 + (b.chapters ?? 20) * .62).clamp(b.title.length > 15 ? 46 : 38, 66);
  double _tall(Book b) => 158 + b.title.length * 37 % 34;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // As many boards as it takes.
        final rows = <List<Book>>[[]];
        var x = 0.0;
        for (final b in books) {
          final w = _wide(b) + 3;
          if (x + w > box.maxWidth - 34 && rows.last.isNotEmpty) {
            rows.add([]);
            x = 0;
          }
          rows.last.add(b);
          x += w;
        }
        return Column(children: [
          for (final r in rows) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final b in r) _Spine(b, width: _wide(b), height: _tall(b).toDouble()),
              ]),
            ),
            const _Board(),
          ],
        ]);
      });
}

class _Spine extends StatelessWidget {
  const _Spine(this.book, {required this.width, required this.height});
  final Book book;
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final p = Paper(book.hue, dark: Paper.of(context).dark);
    final line = [
      _where(book),
      if (book.rating != null) '${book.rating} out of 5',
      if (book.sample) 'sample',
    ].join(', ');
    return Semantics(
      button: true,
      label: '${book.title}. $line',
      excludeSemantics: true,
      onTap: () => _open(context, book),
      child: Padding(
        padding: const EdgeInsets.only(right: 3),
        child: Tooltip(
          message: book.title,
          excludeFromSemantics: true,
          child: Material(
            // The room is slate, so a slate book is a shade off it.
            color: p.dark ? p.field : (book.hue % 6 == shelfHue ? p.land : p.ground),
            shape: Cut(book.title.length, 3),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _open(context, book),
              child: SizedBox(
                width: width,
                height: height,
                child: Column(children: [
                  const SizedBox(height: 9),
                  Container(height: 4, color: p.ink.withValues(alpha: .55)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: RotatedBox(
                        quarterTurns: 1,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(book.title,
                              maxLines: book.title.length > 15 ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: TextScaler.noScaling,
                              style: sign(book.title.length > 15 ? 18 : 21, color: p.ink, height: .98)),
                        ),
                      ),
                    ),
                  ),
                  Container(height: 4, color: p.ink.withValues(alpha: .55)),
                  const SizedBox(height: 9),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
