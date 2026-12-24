import 'dart:math';
import 'package:flutter/gestures.dart';

import 'package:material_ui/material_ui.dart';

import '../core/mentions.dart';
import '../core/model.dart';
import '../core/store.dart';
import 'theme.dart';

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child})
      : super(notifier: store);

  static Store of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  static Store read(BuildContext c) =>
      c.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

IconData kindIcon(EntryKind k) => switch (k) {
      EntryKind.person => Icons.person_outline_rounded,
      EntryKind.place => Icons.place_outlined,
      EntryKind.thing => Icons.diamond_outlined,
      EntryKind.idea => Icons.lightbulb_outline_rounded,
    };

/// Book cloth colours for covers drawn by SYL. Chosen from the title so a
/// book keeps its colour, like a spine you recognise on a shelf.
const _cloth = [
  Color(0xFF3B2A4A), Color(0xFF1F3A3D), Color(0xFF4A2626), Color(0xFF2C3A26),
  Color(0xFF243049), Color(0xFF4A3A22), Color(0xFF33302C), Color(0xFF2B2E44),
];

Color clothFor(String title) {
  var h = 0;
  for (final c in title.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return _cloth[h % _cloth.length];
}

class BookCover extends StatelessWidget {
  const BookCover(this.book, {super.key, this.width = 96, this.showRibbon = false});
  final Book book;
  final double width;
  final bool showRibbon;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final h = width * 1.5;
    final cloth = clothFor(book.title);
    final drawn = Container(
      color: cloth,
      padding: EdgeInsets.all(width * 0.09),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(
              color: const Color(0xFFE9DFC9).withValues(alpha: 0.55),
              width: max(0.8, width / 120)),
        ),
        padding: EdgeInsets.all(width * 0.07),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Spacer(),
            Text(
              book.title,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.fade,
              style: serif(_titleSize(book.title, width),
                  weight: 500, color: const Color(0xFFF1E8D6), height: 1.1),
            ),
            SizedBox(height: width * 0.06),
            Container(
                width: width * 0.18,
                height: 1,
                color: const Color(0xFFE9DFC9).withValues(alpha: 0.6)),
            SizedBox(height: width * 0.06),
            if (width >= 70)
              Text(
                book.author.split(' ').last.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 1,
                style: sans(max(7, width * 0.065),
                    weight: 600,
                    spacing: 1.2,
                    color: const Color(0xFFE9DFC9).withValues(alpha: 0.75)),
              ),
            const Spacer(),
          ],
        ),
      ),
    );
    final url = book.coverUrl;
    Widget face = url == null || url.isEmpty
        ? drawn
        : Image.network(url,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => drawn,
            loadingBuilder: (c, child, p) => p == null ? child : drawn);
    return Semantics(
      label: 'Cover of ${book.title}',
      child: SizedBox(
        width: width,
        height: h,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(width * 0.04),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: s.dark ? 0.5 : 0.18),
                        blurRadius: width * 0.12,
                        offset: Offset(0, width * 0.05)),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(width * 0.04),
                  child: Stack(fit: StackFit.expand, children: [
                    face,
                    // The spine's crease.
                    Positioned(
                      left: width * 0.045,
                      top: 0,
                      bottom: 0,
                      width: width * 0.025,
                      child: ColoredBox(
                          color: Colors.black.withValues(alpha: 0.18)),
                    ),
                  ]),
                ),
              ),
            ),
            if (showRibbon && !book.isFinished)
              Positioned(
                right: width * 0.035,
                top: -3,
                child: RibbonTail(
                    width: width * 0.09,
                    length: h * (0.12 + 0.5 * book.progress)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Big enough to read, small enough that no word is split across lines.
double _titleSize(String title, double width) {
  final inner = width * (1 - 2 * 0.09 - 2 * 0.07) - 4;
  final longest = title
      .split(RegExp(r'\s+'))
      .fold<int>(1, (m, w) => w.length > m ? w.length : m);
  // Fraunces averages a little over half an em per letter.
  final fit = inner / (longest * 0.56);
  return max(7, min(width * 0.14, fit));
}

/// The ribbon bookmark, with its swallowtail cut.
class RibbonTail extends StatelessWidget {
  const RibbonTail({super.key, required this.width, required this.length});
  final double width;
  final double length;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(width, length),
        painter: _RibbonPainter(Syl.of(context).ribbon),
      );
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final notch = size.width * 0.55;
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2, size.height - notch)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawShadow(p, Colors.black, 2, false);
    canvas.drawPath(p, Paint()..color = color);
    // A faint woven sheen down the middle.
    canvas.drawLine(
        Offset(size.width / 2, 0),
        Offset(size.width / 2, size.height - notch - 1),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.12)
          ..strokeWidth = max(0.6, size.width * 0.12));
  }

  @override
  bool shouldRepaint(_RibbonPainter o) => o.color != color;
}

/// A note, with names you've filed underlined and tappable.
class NoteText extends StatefulWidget {
  const NoteText(this.text,
      {super.key,
      required this.matcher,
      this.onName,
      this.style,
      this.maxLines});
  final String text;
  final NameMatcher matcher;
  final void Function(String entryId)? onName;
  final TextStyle? style;
  final int? maxLines;

  @override
  State<NoteText> createState() => _NoteTextState();
}

class _NoteTextState extends State<NoteText> {
  final _recognizers = <TapGestureRecognizer>[];

  void _clear() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final s = Syl.of(context);
    final base = widget.style ?? serif(17, color: s.ink, height: 1.45);
    final spans = <InlineSpan>[];
    for (final seg in widget.matcher.segments(widget.text)) {
      if (seg.entryId == null) {
        spans.add(TextSpan(text: seg.text));
        continue;
      }
      final id = seg.entryId!;
      TapGestureRecognizer? tap;
      if (widget.onName != null) {
        tap = TapGestureRecognizer()..onTap = () => widget.onName!(id);
        _recognizers.add(tap);
      }
      spans.add(TextSpan(
        text: seg.text,
        style: base.copyWith(
          decoration: TextDecoration.underline,
          decorationColor: s.ink.withValues(alpha: 0.38),
          decorationThickness: 1.4,
          fontVariations: [
            ...?base.fontVariations?.where((v) => v.axis != 'wght'),
            const FontVariation('wght', 540),
          ],
          fontWeight: FontWeight.w500,
        ),
        recognizer: tap,
      ));
    }
    return Text.rich(TextSpan(style: base, children: spans),
        maxLines: widget.maxLines,
        overflow: widget.maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis);
  }
}

/// The hatched edge that stands for "folded past your ribbon".
class FoldedEdge extends StatelessWidget {
  const FoldedEdge({super.key, required this.label, this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Semantics(
      button: onTap != null,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: s.line),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: CustomPaint(
              painter: _Hatch(s.line.withValues(alpha: 0.7)),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(children: [
                  Icon(Icons.visibility_off_outlined, size: 18, color: s.dim),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(label,
                          style: sans(14, color: s.dim, weight: 500))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hatch extends CustomPainter {
  _Hatch(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = -size.height; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_Hatch o) => o.color != color;
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
      child: Row(children: [
        Text(text.toUpperCase(),
            style: sans(12, weight: 650, spacing: 1.4, color: s.faint)),
        const Spacer(),
        ?trailing,
      ]),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  const RoundIconButton(
      {super.key, required this.icon, required this.label, this.onTap, this.filled = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool filled;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: filled ? s.raised : Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(icon, size: 22, color: s.ink)),
          ),
        ),
      ),
    );
  }
}

String chapterWord(int ch) => ch == 0 ? 'Not started' : 'Chapter $ch';

String ago(DateTime t, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 2) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes} min ago';
  if (d.inHours < 20) return '${d.inHours} h ago';
  if (d.inDays < 2) return 'yesterday';
  if (d.inDays < 14) return '${d.inDays} days ago';
  if (d.inDays < 60) return '${(d.inDays / 7).round()} weeks ago';
  return '${(d.inDays / 30).round()} months ago';
}
