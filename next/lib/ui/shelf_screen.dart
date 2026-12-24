import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import '../core/stats.dart';
import 'add_book_screen.dart';
import 'book_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';
import 'year_screen.dart';

class ShelfScreen extends StatelessWidget {
  const ShelfScreen({super.key});

  static Future<void> openBook(BuildContext context, Book b) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => BookScreen(bookId: b.id)));

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = Syl.of(context);
    final current = store.currentBook;
    final otherReading = store
        .booksWith(BookStatus.reading)
        .where((b) => b.id != current?.id)
        .toList();
    final upNext = store.booksWith(BookStatus.upNext);
    final finished = store.booksWith(BookStatus.finished);
    final stats = ReadingStats(store.lib);
    final empty = store.lib.books.isEmpty;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              sliver: SliverToBoxAdapter(
                child: Row(children: [
                  Text('SYL',
                      style: serif(22, weight: 600, italic: true, color: s.ink, spacing: 0.5)),
                  const Spacer(),
                  RoundIconButton(
                    icon: Icons.insights_rounded,
                    label: 'Your year in reading',
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const YearScreen())),
                  ),
                  RoundIconButton(
                    icon: Icons.tune_rounded,
                    label: 'Settings',
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const SettingsScreen())),
                  ),
                ]),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_greeting(),
                        style: serif(38, weight: 380, color: s.ink, height: 1.05, spacing: -0.5)),
                    const SizedBox(height: 8),
                    Text(
                      empty
                          ? 'Every book gets a margin. Start with the one on your nightstand.'
                          : _subline(stats),
                      style: sans(16, color: s.dim),
                    ),
                  ],
                ),
              ),
            ),
            if (store.saveError != null)
              const SliverToBoxAdapter(
                child: _Banner(
                  'Your last change couldn\'t be saved. Your phone may be out of space. '
                  'Free some up, then export a backup from Settings.',
                ),
              ),
            if (store.sampleMode)
              SliverToBoxAdapter(
                child: _Banner(
                  'You\'re looking around the sample library. Yours is set aside, untouched. '
                  'Anything you change here is thrown away when you go back.',
                  icon: Icons.auto_stories_outlined,
                  action: ('Back to my library', store.leaveSample),
                ),
              ),
            if (store.recoveredFrom != null)
              const SliverToBoxAdapter(
                child: _Banner(
                  'SYL couldn\'t read its saved library, so it set that file aside untouched '
                  'and started fresh. If you have a backup, import it from Settings.',
                ),
              ),
            if (empty)
              const SliverToBoxAdapter(child: _EmptyShelf())
            else ...[
              if (current != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                  sliver: SliverToBoxAdapter(child: _NowReading(current)),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                sliver: SliverToBoxAdapter(child: _Week(stats)),
              ),
              if (otherReading.isNotEmpty)
                _shelfRow(context, 'Also reading', otherReading),
              _shelfRow(context, 'Up next', upNext, addTile: true),
              if (finished.isNotEmpty)
                _shelfRow(context, 'Finished', finished),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 48)),
          ],
        ),
      ),
    );
  }

  Widget _shelfRow(BuildContext context, String label, List<Book> books,
      {bool addTile = false}) {
    return SliverPadding(
      padding: const EdgeInsets.only(top: 28),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SectionLabel(label),
            ),
            SizedBox(
              height: 236,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final b in books)
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: _ShelfBook(b),
                    ),
                  if (addTile) const _AddTile(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 4 || h >= 21) return 'Late pages.';
    if (h < 12) return 'Good morning.';
    if (h < 17) return 'Good afternoon.';
    return 'Good evening.';
  }

  static String _subline(ReadingStats st) {
    final n = st.nightsThisWeek;
    if (n == 0) return 'No reading logged this week yet. The ribbon is waiting.';
    if (n == 1) return 'One night of reading this week.';
    return '$n nights of reading this week.';
  }
}

class _NowReading extends StatelessWidget {
  const _NowReading(this.book);
  final Book book;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = Syl.of(context);
    final lens = store.lens(book);
    final thisBook =
        lens.visibleNotes.where((n) => n.bookId == book.id).toList();
    final last = thisBook.isEmpty ? null : thisBook.last;
    final total = book.chapters;

    return Semantics(
      button: true,
      label: 'Open ${book.title}',
      child: Material(
        color: s.surface,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => ShelfScreen.openBook(context, book),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                        tag: 'cover-${book.id}',
                        child: BookCover(book, width: 104, showRibbon: true)),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('NOW READING',
                              style: sans(11.5, weight: 650, spacing: 1.4, color: s.ribbon)),
                          const SizedBox(height: 8),
                          Text(book.title,
                              style: serif(24, weight: 450, color: s.ink, height: 1.12)),
                          const SizedBox(height: 6),
                          Text(book.author, style: sans(14, color: s.dim)),
                          const SizedBox(height: 16),
                          Text.rich(
                            TextSpan(children: [
                              TextSpan(
                                  text: '${book.ribbon}',
                                  style: serif(30, weight: 500, color: s.ink, height: 1)),
                              TextSpan(
                                  text: total == null ? '  chapters in' : '  of $total',
                                  style: sans(14, color: s.dim)),
                            ]),
                          ),
                          const SizedBox(height: 10),
                          _Progress(value: book.progress),
                        ],
                      ),
                    ),
                  ],
                ),
                if (last != null) ...[
                  const SizedBox(height: 20),
                  Divider(color: s.line),
                  const SizedBox(height: 14),
                  Text('LAST TIME · CH. ${last.chapter} · ${ago(last.createdAt).toUpperCase()}',
                      style: sans(11.5, weight: 650, spacing: 1.2, color: s.faint)),
                  const SizedBox(height: 8),
                  NoteText(last.text,
                      matcher: lens.matcher,
                      maxLines: 3,
                      style: serif(17, italic: true, color: s.ink, height: 1.45)),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => ShelfScreen.openBook(context, book),
                      icon: const Icon(Icons.menu_book_rounded, size: 20),
                      label: const Text('Open the margin'),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.value});
  final double value;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Semantics(
      value: '${(value * 100).round()} percent',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 6,
          child: Stack(children: [
            Positioned.fill(child: ColoredBox(color: s.raised)),
            FractionallySizedBox(
              widthFactor: value.clamp(0.0, 1.0),
              heightFactor: 1,
              child: ColoredBox(color: s.ribbon),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Week extends StatelessWidget {
  const _Week(this.stats);
  final ReadingStats stats;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final week = stats.week();
    final run = stats.currentRun;
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Semantics(
      label: 'This week: ${stats.nightsThisWeek} nights read',
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(
          border: Border.all(color: s.line),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Text('This week', style: sans(15, weight: 600, color: s.ink)),
              const Spacer(),
              Text(
                run >= 2 ? '$run nights in a row' : '${week.fold<int>(0, (a, e) => a + e.value)} chapters',
                style: sans(14, color: s.dim, features: tabular),
              ),
            ]),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final d in week)
                  Column(children: [
                    SizedBox(
                      width: 30,
                      height: 30,
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: d.value == 0 ? 8 : (14 + 4.0 * d.value.clamp(0, 4)),
                          height: d.value == 0 ? 8 : (14 + 4.0 * d.value.clamp(0, 4)),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: d.value == 0 ? s.line : s.ribbon,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(letters[d.key.weekday - 1],
                        style: sans(12,
                            weight: d.key == stats.tonight ? 700 : 500,
                            color: d.key == stats.tonight ? s.ink : s.faint)),
                  ]),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ShelfBook extends StatelessWidget {
  const _ShelfBook(this.book);
  final Book book;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Semantics(
      button: true,
      label: book.title,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => ShelfScreen.openBook(context, book),
        child: SizedBox(
          width: 104,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hero(tag: 'cover-${book.id}', child: BookCover(book, width: 104, showRibbon: book.status == BookStatus.reading)),
              const SizedBox(height: 10),
              Text(book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: sans(13, weight: 600, color: s.ink, height: 1.2)),
              const SizedBox(height: 2),
              if (book.isFinished && book.rating != null)
                Text('★' * book.rating!,
                    style: sans(12, color: s.ribbon, spacing: 1))
              else if (book.series != null)
                Text('${book.series} ${book.seriesIndex}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sans(12, color: s.faint)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile();
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Semantics(
      button: true,
      label: 'Add a book',
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AddBookScreen())),
        child: Container(
          width: 104,
          height: 156,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: s.line, width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_rounded, color: s.dim, size: 28),
              const SizedBox(height: 6),
              Text('Add a book', style: sans(13, weight: 600, color: s.dim)),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyShelf extends StatelessWidget {
  const _EmptyShelf();
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final store = StoreScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: s.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const RibbonTail(width: 14, length: 44),
                const SizedBox(height: 16),
                Text('How SYL works',
                    style: serif(24, weight: 450, color: s.ink)),
                const SizedBox(height: 14),
                for (final line in const [
                  'Jot a line whenever something happens. That\'s the whole job.',
                  'Names you write become a Codex of people, places and things, on their own.',
                  'The ribbon marks your chapter. Anything written past it stays folded.',
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 9, right: 12),
                          child: Container(width: 5, height: 5, color: s.ribbon),
                        ),
                        Expanded(
                            child: Text(line,
                                style: sans(15.5, color: s.dim, height: 1.45))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddBookScreen())),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add the book you\'re reading'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: store.trySample,
            child: const Text('Look around with a sample library'),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.text, {this.icon = Icons.error_outline_rounded, this.action});
  final String text;
  final IconData icon;
  final (String, VoidCallback)? action;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: s.ribbonWash,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: s.ribbon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text, style: sans(15, color: s.ink, height: 1.45)),
                    if (action != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: FilledButton(
                          onPressed: action!.$2,
                          child: Text(action!.$1),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
