// The shelf: a stack of books seen from the spine, with their people sitting
// on top of the ones you're reading.

import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import 'book_page.dart';
import 'book_screen.dart';
import 'face.dart';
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

class _Shelf extends StatelessWidget {
  const _Shelf();

  void _open(BuildContext context, String id) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookScreen(bookId: id)));

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final books = store.shelf;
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
              for (var i = 0; i < books.length; i++)
                _Spine(book: books[i], index: i, onTap: () => _open(context, books[i].id)),
              if (books.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 60, 22, 20),
                  child: Text('What are you reading?', style: sign(44, color: p.ink)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Slab('Add a book', icon: Icons.add_sharp, strong: true, size: 25, height: 64, onTap: () async {
                    final id = await openPage<Object>(context, store.freeHue, const BookPage());
                    if (id is String && context.mounted) _open(context, id);
                  }),
                  if (store.hasSamples) ...[
                    const SizedBox(height: 8),
                    Slab('Clear away the sample books', size: 19, onTap: () {
                      store.removeSamples();
                      showSlip(context, 'Samples cleared away.', onUndo: store.addSamples);
                    }),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Spine extends StatelessWidget {
  const _Spine({required this.book, required this.index, required this.onTap});
  final Book book;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cast = StoreScope.of(context).cast(book);
    final p = Paper(book.hue, dark: Paper.of(context).dark);
    final reading = book.status == BookStatus.reading;
    final cast0 = [for (final x in cast.find('')) if (x.kind == Kind.person) x];
    final where = switch (book.status) {
      BookStatus.finished => 'Finished',
      _ when book.chapter == 0 => 'Not started',
      _ => 'Chapter ${book.chapter}${book.chapters != null ? ' of ${book.chapters}' : ''}',
    };
    final line = [where, if (cast0.isNotEmpty) peopleCount(cast0.length), if (book.sample) 'sample'].join(', ');
    // Books in a stack never line up perfectly.
    final (l, r) = const [(0.0, 12.0), (10.0, 4.0), (4.0, 16.0), (14.0, 0.0), (2.0, 8.0)][index % 5];
    const size = 74.0, step = size * .66;

    return Semantics(
      button: true,
      label: '${book.title}. $line',
      excludeSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.only(left: l, right: r, bottom: 3),
        child: LayoutBuilder(builder: (context, box) {
          final n = reading ? cast0.length.clamp(0, ((box.maxWidth - 60) / step).floor()) : 0;
          return Stack(children: [
            for (var i = 0; i < n; i++)
              Positioned(left: 12 + i * step, top: 0, child: Face(cast.look(cast0[i]), size: size)),
            Padding(
              padding: EdgeInsets.only(top: n > 0 ? size - 8 : 0),
              child: Material(
                // The shelf itself is slate, so a slate book is a shade off it.
                color: book.hue % 6 == shelfHue ? p.land : p.ground,
                shape: Cut(book.title.length + index, reading ? 6 : 4),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(18, reading ? 18 : 11, 16, reading ? 18 : 11),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(book.title,
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: sign(reading ? 31 : 23, color: p.ink)),
                          const SizedBox(height: 3),
                          Text(line, style: text(17.5, weight: FontWeight.w700, color: p.ink)),
                        ]),
                      ),
                      if (book.isFinished && book.rating != null)
                        Text('${book.rating}/5', style: sign(24, color: p.ink)),
                    ]),
                  ),
                ),
              ),
            ),
          ]);
        }),
      ),
    );
  }
}
