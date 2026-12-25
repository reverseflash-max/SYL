// Books open: the cover swings away on its spine and the map is under it.

import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import 'pop_up.dart';
import 'theme.dart';
import 'widgets.dart';

/// [open] 0 is shut, 1 is gone past the edge of the screen.
class Swing extends StatelessWidget {
  const Swing({super.key, required this.open, required this.cover, required this.child});
  final double open;
  final Widget cover, child;
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        child,
        if (open < 1)
          IgnorePointer(
            child: Transform(
              alignment: Alignment.centerLeft,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0011)
                ..rotateY(open * pi / 2),
              child: Material(type: MaterialType.transparency, child: cover),
            ),
          ),
      ]);
}

Route<T> openBook<T>(BuildContext context, Book book, Widget screen) {
  if (MediaQuery.of(context).disableAnimations) return MaterialPageRoute<T>(builder: (_) => screen);
  final art = StoreScope.read(context).cover(book);
  final p = Paper(book.hue, dark: Theme.of(context).brightness == Brightness.dark);
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 620),
    reverseTransitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (_, _, _) => screen,
    transitionsBuilder: (_, a, _, child) => AnimatedBuilder(
      animation: a,
      child: child,
      builder: (context, child) {
        // The first part puts the shut book in front of you, the rest opens it.
        final here = (a.value / .22).clamp(0.0, 1.0);
        final open = Curves.easeInOutCubic.transform(((a.value - .22) / .78).clamp(0, 1));
        return Opacity(
          opacity: here,
          child: Swing(open: open, cover: _Front(title: book.title, paper: p, art: art), child: child!),
        );
      },
    ),
  );
}

class _Front extends StatelessWidget {
  const _Front({required this.title, required this.paper, this.art});
  final String title;
  final Paper paper;
  final Uint8List? art;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: ColoredBox(
          color: paper.land,
          child: art != null ? Image.memory(art!, fit: BoxFit.cover, gaplessPlayback: true) : Row(children: [
            const SizedBox(width: 18),
            const SizedBox(width: 3, height: double.infinity, child: ColoredBox(color: Color(0x30000000))),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Align(
                  alignment: const Alignment(-1, -.35),
                  child: Text(title, maxLines: 5, overflow: TextOverflow.ellipsis, style: sign(58, color: paper.ink, height: .98)),
                ),
              ),
            ),
          ]),
        ),
      );
}

/// The first moment: the same picture Android shows while the app loads, on
/// a cover that then opens onto the shelf.
class Opening extends StatefulWidget {
  const Opening({super.key, required this.child});
  final Widget child;
  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1250))..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    final p = Paper(0, dark: Theme.of(context).brightness == Brightness.dark);
    final cover = ExcludeSemantics(
      child: ColoredBox(
        color: p.ground,
        child: Stack(alignment: Alignment.center, children: [
          const PopUp(width: 146),
          Align(
            alignment: const Alignment(0, .42),
            child: FadeTransition(
              opacity: CurvedAnimation(parent: _a, curve: const Interval(0, .2)),
              child: Text('SYL', textScaler: TextScaler.noScaling, style: sign(74, color: p.ink)),
            ),
          ),
        ]),
      ),
    );
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (_, child) => Swing(
        open: Curves.easeInOutCubic.transform(((_a.value - .42) / .58).clamp(0, 1)),
        cover: cover,
        child: child!,
      ),
    );
  }
}
