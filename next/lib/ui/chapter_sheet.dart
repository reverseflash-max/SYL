import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import 'theme.dart';
import 'widgets.dart';

enum ChapterChoice { moved, lookBack }

/// Where are you in the book? Finishing a chapter is one tap.
class ChapterSheet extends StatefulWidget {
  const ChapterSheet({super.key, required this.bookId});
  final String bookId;
  @override
  State<ChapterSheet> createState() => _ChapterSheetState();
}

class _ChapterSheetState extends State<ChapterSheet> {
  int? _to;
  bool _finishing = false;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final b = store.lib.book(widget.bookId);
    if (b == null) return const SizedBox.shrink();
    final at = _to ?? b.chapter;
    final last = b.chapters;

    void go(int c) {
      // Counts differ between editions. The book in your hands is right.
      store.asOne(() {
        if (last != null && c > last) store.updateBook(b, (b) => b.chapters = c);
        store.setChapter(b, c);
      });
      Navigator.pop(context, ChapterChoice.moved);
    }

    if (_finishing) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('You finished it. How was it?', style: sign(30, color: p.ink)),
            const SizedBox(height: 16),
            for (final (n, word) in const [(5, 'Loved it'), (4, 'Really good'), (3, 'Fine'), (2, 'Not for me'), (1, 'Awful')])
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Slab(word, onTap: () {
                  store.finish(b, rating: n);
                  Navigator.pop(context, ChapterChoice.moved);
                }),
              ),
          ]),
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Label(at == 0 ? 'Just starting' : "You've read up to"),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
              child: Text(at == 0 ? 'Chapter 1 is next' : 'Chapter $at${last != null ? ' of ${at > last ? at : last}' : ''}',
                  style: sign(35, color: p.ink)),
            ),
            Slab('', icon: Icons.remove_sharp, semantics: 'One chapter back', onTap: at <= 0 ? null : () => setState(() => _to = at - 1)),
            const SizedBox(width: 6),
            Slab('', icon: Icons.add_sharp, semantics: 'One chapter on', onTap: b.hasText && last != null && at >= last ? null : () => setState(() => _to = at + 1)),
          ]),
          if (last != null && last > 1)
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 6,
                activeTrackColor: p.ink,
                inactiveTrackColor: p.field,
                thumbColor: p.ink,
                trackShape: const RectangularSliderTrackShape(),
                tickMarkShape: SliderTickMarkShape.noTickMark,
              ),
              child: Slider(
                value: at.toDouble().clamp(0, last.toDouble()),
                max: last.toDouble(),
                divisions: last,
                semanticFormatterCallback: (v) => 'Chapter ${v.round()}',
                onChanged: (v) => setState(() => _to = v.round()),
              ),
            ),
          const SizedBox(height: 14),
          if (_to != null && _to != b.chapter)
            Slab(_to == 0 ? "I haven't started" : "I've read chapter $_to", strong: true, height: 60, size: 24, onTap: () => go(_to!))
          else if (last == null || b.chapter < last)
            Slab('Finished chapter ${b.chapter + 1}', icon: Icons.check_sharp, strong: true, height: 60, size: 24, onTap: () => go(b.chapter + 1)),
          if (b.hasText) ...[
            const SizedBox(height: 10),
            Text("SYL reads along and finds who's new, only in chapters you've finished.", style: text(17.5, color: p.soft)),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Slab('Look back', icon: Icons.history_sharp, size: 19, onTap: () => Navigator.pop(context, ChapterChoice.lookBack)),
            ),
            if (!b.isFinished) ...[
              const SizedBox(width: 8),
              Expanded(child: Slab('Finished the book', size: 19, onTap: () => setState(() => _finishing = true))),
            ],
          ]),
        ]),
      ),
    );
  }
}

/// Which chapter was that? For filing something under an earlier one.
class ChapterPicker extends StatelessWidget {
  const ChapterPicker({super.key, required this.book, required this.value});
  final Book book;
  final int value;
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final n = book.chapters ?? (book.now + 10);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Which chapter?', style: sign(28, color: p.ink)),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              child: Wrap(spacing: 7, runSpacing: 7, children: [
                for (var i = 1; i <= n; i++)
                  SizedBox(
                    width: 62,
                    child: Slab('$i', height: 50, strong: i == value, semantics: 'Chapter $i', onTap: () => Navigator.pop(context, i)),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
