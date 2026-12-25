import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/model.dart';
import '../core/store.dart';
import 'theme.dart';

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child}) : super(notifier: store);
  static Store of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
  static Store read(BuildContext c) => c.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

/// The button. A slab of paper with a word on it.
class Slab extends StatelessWidget {
  const Slab(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.strong = false,
    this.color,
    this.ink,
    this.size = 21,
    this.height = 54,
    this.expand = false,
    this.semantics,
    this.shape,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final OutlinedBorder? shape;

  /// The one thing to do here.
  final bool strong;
  final Color? color, ink;
  final double size, height;
  final bool expand;
  final String? semantics;

  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final off = onTap == null;
    final bg = color ?? (strong ? p.ink : p.field);
    final fg = ink ?? (strong ? p.ground : p.ink);
    final row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: size + 3, color: fg),
          if (label.isNotEmpty) const SizedBox(width: 8),
        ],
        if (label.isNotEmpty)
          Flexible(
            child: Text(label,
                maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: sign(size, color: fg)),
          ),
      ],
    );
    return Opacity(
      opacity: off ? .38 : 1,
      child: Semantics(
        button: true,
        enabled: !off,
        label: semantics,
        excludeSemantics: semantics != null,
        child: Material(
          color: bg,
          shape: shape ?? Cut(label.length * 13 + 5),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: row),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small choice: on or off.
class Pick extends StatelessWidget {
  const Pick(this.label, {super.key, required this.on, required this.onTap, this.lead, this.bg});
  final String label;
  final bool on;
  final VoidCallback onTap;
  final Widget? lead;
  final Color? bg;

  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? p.ink : (bg ?? p.field),
        shape: Cut(label.length * 5 + 3, 3),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: EdgeInsets.fromLTRB(lead == null ? 14 : 8, 6, 14, 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (lead != null) ...[lead!, const SizedBox(width: 8)],
                Flexible(child: Text(label, style: text(17, weight: FontWeight.w700, color: on ? p.ground : p.ink))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A text box: a lighter patch with a label that stays put.
class Field extends StatelessWidget {
  const Field({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.style,
    this.focus,
    this.lines = 1,
    this.autofocus = false,
    this.keyboard,
    this.action,
    this.onSubmit,
    this.onChanged,
    this.caps = TextCapitalization.sentences,
    this.secret = false,
  });
  final TextEditingController controller;
  final String? label, hint;
  final TextStyle? style;
  final FocusNode? focus;
  final int lines;
  final bool autofocus, secret;
  final TextInputType? keyboard;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmit, onChanged;
  final TextCapitalization caps;

  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final st = style ?? text(19, color: p.ink);
    final box = Material(
      color: p.field,
      shape: Cut((label ?? hint ?? '').length + 2, 3),
      clipBehavior: Clip.antiAlias,
      child: TextField(
        controller: controller,
        focusNode: focus,
        autofocus: autofocus,
        minLines: lines,
        maxLines: secret ? 1 : max(lines, lines == 1 ? 1 : 6),
        obscureText: secret,
        keyboardType: keyboard,
        textInputAction: action,
        onSubmitted: onSubmit,
        onChanged: onChanged,
        textCapitalization: caps,
        style: st,
        decoration: InputDecoration(
          hintText: hint,
          hintMaxLines: 3,
          hintStyle: st.copyWith(color: p.soft.withValues(alpha: p.dark ? .85 : .78)),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
      ),
    );
    if (label == null) return box;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 5),
        child: Text(label!, style: text(17, weight: FontWeight.w700, color: p.ink)),
      ),
      Semantics(label: label, child: box),
    ]);
  }
}

/// How a tie looks on the map, as a short sample line.
class TieLine extends StatelessWidget {
  const TieLine(this.type, {super.key, this.width = 34, this.color});
  final TieType type;
  final double width;
  final Color? color;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size(width, 18),
          painter: _LinePainter(type, color ?? Paper.of(context).tie(type)),
        ),
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.type, this.color);
  final TieType type;
  final Color color;
  @override
  void paint(Canvas c, Size s) =>
      drawTie(c, Offset(1, s.height / 2), Offset(s.width - 1, s.height / 2), type, color, 2.6, bend: 0);
  @override
  bool shouldRepaint(_LinePainter o) => o.type != type || o.color != color;
}

/// Each kind of tie has its own line, so the map can be read without colour:
/// family is a double line, enemies a jagged one, a servant's points at the
/// master, love carries a heart, and people who have only met get dashes.
void drawTie(Canvas c, Offset a, Offset b, TieType type, Color color, double w,
    {double bend = .07, bool reverse = false, double unit = 1}) {
  final d = b - a;
  final len = d.distance;
  if (len < 4) return;
  final n = Offset(-d.dy, d.dx) / len;
  final mid = (a + b) / 2 + n * len * bend;
  Offset at(double t) {
    final u = 1 - t;
    return a * (u * u) + mid * (2 * u * t) + b * (t * t);
  }

  Offset normal(double t) {
    final e = at(min(1, t + .02)) - at(max(0, t - .02));
    return Offset(-e.dy, e.dx) / max(e.distance, .001);
  }

  final p = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeJoin = StrokeJoin.miter;
  Path along(double off, [double from = 0, double to = 1]) {
    final path = Path();
    final steps = max(2, (len / (14 * unit)).round());
    for (var i = 0; i <= steps; i++) {
      final t = from + (to - from) * i / steps;
      final q = at(t) + normal(t) * off;
      i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
    }
    return path;
  }

  switch (type) {
    case TieType.family:
      c.drawPath(along(w * 1.15), p..strokeWidth = w * .8);
      c.drawPath(along(-w * 1.15), p);
    case TieType.friend:
      c.drawPath(along(0), p..strokeWidth = w * 1.25);
    case TieType.love:
      c.drawPath(along(0), p);
      final m = at(.5), k = w * 2.5;
      c.drawPath(
          Path()
            ..moveTo(m.dx, m.dy + k * 1.15)
            ..lineTo(m.dx - k * 1.15, m.dy - k * .1)
            ..lineTo(m.dx - k * .85, m.dy - k * .85)
            ..lineTo(m.dx - k * .3, m.dy - k * .9)
            ..lineTo(m.dx, m.dy - k * .4)
            ..lineTo(m.dx + k * .3, m.dy - k * .9)
            ..lineTo(m.dx + k * .85, m.dy - k * .85)
            ..lineTo(m.dx + k * 1.15, m.dy - k * .1)
            ..close(),
          Paint()..color = color);
    case TieType.serves:
      c.drawPath(along(0), p);
      final t = reverse ? .30 : .70;
      final dir = (at(t + .02) - at(t - .02)) * (reverse ? -1 : 1);
      final u = dir / max(dir.distance, .001), v = Offset(-u.dy, u.dx), tip = at(t) + u * w * 2.6;
      c.drawPath(
          Path()
            ..moveTo(tip.dx, tip.dy)
            ..lineTo((tip - u * w * 5 + v * w * 2.4).dx, (tip - u * w * 5 + v * w * 2.4).dy)
            ..lineTo((tip - u * w * 5 - v * w * 2.4).dx, (tip - u * w * 5 - v * w * 2.4).dy)
            ..close(),
          Paint()..color = color);
    case TieType.enemy:
      final step = w * 3.1;
      final teeth = max(4, (len / step).round());
      final path = Path()..moveTo(a.dx, a.dy);
      for (var i = 1; i < teeth; i++) {
        final t = i / teeth;
        final q = at(t) + n * (i.isOdd ? w * 1.7 : -w * 1.7);
        path.lineTo(q.dx, q.dy);
      }
      path.lineTo(b.dx, b.dy);
      c.drawPath(path, p);
    case TieType.met:
      final dash = w * 2.6, gap = w * 2.6;
      final path = Path();
      for (var x = 0.0; x < len; x += dash + gap) {
        final p1 = at(x / len), p2 = at(min(x + dash, len) / len);
        path
          ..moveTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy);
      }
      c.drawPath(path, p..strokeWidth = w * .8);
  }
}

OverlayEntry? _slip;
Timer? _slipTimer;

/// A line near the top of the screen, never over what you're typing. One with
/// something to tap stays a while, so it leaves the buttons at the top free.
void showSlip(BuildContext context, String message, {VoidCallback? onUndo, String action = 'Undo', VoidCallback? onGone}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final p = Paper.of(context);
  hideSlip();
  final e = OverlayEntry(
    builder: (c) => Positioned(
      left: 10,
      right: 10,
      top: MediaQuery.of(c).padding.top + (onUndo == null ? 6 : 64),
      child: PaperScope(
        paper: p,
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: p.ink,
            shape: Cut(message.length, 3),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
              child: Row(children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Text(message, style: text(17, weight: FontWeight.w700, color: p.ground)),
                  ),
                ),
                if (onUndo != null)
                  TextButton(
                    onPressed: () {
                      _slipGone = null;
                      hideSlip();
                      onUndo();
                    },
                    child: Text(action, style: sign(19, color: p.ground)),
                  ),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
  _slip = e;
  _slipGone = onGone;
  _slipNew = true;
  Timer(const Duration(milliseconds: 300), () => _slipNew = false);
  overlay.insert(e);
  _slipTimer = Timer(Duration(seconds: onUndo == null ? 3 : 8), hideSlip);
}

bool _slipNew = false;

/// Told when the message goes away unanswered.
VoidCallback? _slipGone;

/// A message stays with the screen it was about. One that was shown as its
/// page closed ("Vin is off the map") belongs to the screen underneath.
class SlipKeeper extends NavigatorObserver {
  /// Counts the pages that came and went.
  final turns = ValueNotifier(0);
  void _turned() {
    turns.value++;
    if (!_slipNew) hideSlip();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _turned();
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _turned();
}

void hideSlip() {
  _slipTimer?.cancel();
  _slip?.remove();
  _slip = null;
  final gone = _slipGone;
  _slipGone = null;
  gone?.call();
}

Future<T?> openSheet<T>(BuildContext context, Widget child) {
  hideSlip();
  final p = Paper.of(context);
  final theme = Theme.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: p.sheet,
    barrierColor: p.ink.withValues(alpha: p.dark ? .0 : .38).withValues(alpha: .4),
    shape: const Cut(3, 7),
    clipBehavior: Clip.antiAlias,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (c) => PaperScope(
      paper: p,
      child: Theme(
        data: theme,
        child: Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom), child: child),
      ),
    ),
  );
}

/// What a page hands back when it was left with something typed in it:
/// how to open it again exactly as it was.
class LeftHalfway {
  const LeftHalfway(this.again);
  final Widget Function() again;
}

/// Leaving by the back button or the cross never throws words away. The page
/// closes at once, and the screen underneath offers to go back to it.
class KeepsWords extends StatelessWidget {
  const KeepsWords({super.key, required this.typed, required this.again, required this.child});
  final bool typed;
  final Widget Function() again;
  final Widget child;
  @override
  Widget build(BuildContext context) => PopScope<Object?>(
        canPop: !typed,
        onPopInvokedWithResult: (did, _) {
          if (!did) Navigator.pop<Object?>(context, LeftHalfway(again));
        },
        child: child,
      );
}

/// The second tap of a double tap would land on whatever just slid in, or on
/// what was under the page that closed. For a moment after either, taps go
/// nowhere.
class SteadyHand extends StatefulWidget {
  const SteadyHand({super.key, required this.turned, required this.child});
  final Listenable turned;
  final Widget child;
  @override
  State<SteadyHand> createState() => _SteadyHandState();
}

class _SteadyHandState extends State<SteadyHand> with SingleTickerProviderStateMixin {
  late final _rest = AnimationController(vsync: this, duration: const Duration(milliseconds: 280), value: 1)
    ..addStatusListener((s) => setState(() => _wait = s == AnimationStatus.forward));
  bool _wait = false;

  @override
  void initState() {
    super.initState();
    widget.turned.addListener(_go);
  }

  void _go() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _rest.forward(from: 0);
      });

  @override
  void dispose() {
    widget.turned.removeListener(_go);
    _rest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AbsorbPointer(absorbing: _wait, child: widget.child);
}

/// Opens a page on the same colour of paper.
Future<T?> openPage<T>(BuildContext context, int hue, Widget page) async {
  // A message belongs to the screen it was about.
  hideSlip();
  Future<Object?> go(Widget page) => Navigator.of(context).push<Object?>(
      MaterialPageRoute(builder: (_) => OnPaper(hue: hue, child: page)),
    );
  var r = await go(page);
  while (r is LeftHalfway) {
    if (!context.mounted) return null;
    final back = Completer<bool>();
    showSlip(context, "You left before it was saved.",
        action: 'Go back to it', onUndo: () => back.complete(true), onGone: () => back.complete(false));
    if (!await back.future || !context.mounted) return null;
    r = await go(r.again());
  }
  return r as T?;
}

/// The top of a page: a way back, and what this is.
class PageTop extends StatelessWidget {
  const PageTop(this.title, {super.key, this.actions = const [], this.close = false});
  final String title;
  final List<Widget> actions;
  final bool close;
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    return SizedBox(
      height: 58,
      child: Row(children: [
        const SizedBox(width: 4),
        IconButton(
          tooltip: close ? 'Close' : 'Back',
          icon: Icon(close ? Icons.close_sharp : Icons.arrow_back_sharp, color: p.ink),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 2),
        Expanded(
          child: Semantics(
            header: true,
            // A long title takes two smaller lines, not three dots.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: title.length > 16 ? 1.25 : 1.6,
              child: Text(title,
                  maxLines: title.length > 16 ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: sign(title.length > 34 ? 17 : (title.length > 16 ? 20 : 25), color: p.ink, height: 1)),
            ),
          ),
        ),
        ...actions,
        const SizedBox(width: 6),
      ]),
    );
  }
}

String plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : many ?? '${one}s'}';
String peopleCount(int n) => plural(n, 'person', 'people');

class Label extends StatelessWidget {
  const Label(this.s, {super.key});
  final String s;
  @override
  Widget build(BuildContext context) =>
      Text(s, style: text(17, weight: FontWeight.w700, color: Paper.of(context).ink));
}

/// Keeps a column readable on a tablet.
class Narrow extends StatelessWidget {
  const Narrow({super.key, required this.child, this.fill = false});
  final Widget child;
  final bool fill;
  @override
  Widget build(BuildContext context) => Center(
        heightFactor: fill ? null : 1,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: child),
      );
}

/// The save button, always above the keyboard.
class SaveBar extends StatelessWidget {
  const SaveBar({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Narrow(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: SizedBox(
            width: double.infinity,
            child: Slab(label, strong: true, size: 24, height: 60, onTap: onTap),
          ),
        ),
      );
}
