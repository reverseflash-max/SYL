// The map: everyone in the book, where they stand, and what's between them.

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../core/cast.dart';
import '../core/model.dart';
import '../core/patchwork.dart' show colW;
import '../core/relations.dart';
import 'face.dart';
import 'map_plan.dart';
import 'theme.dart';
import 'widgets.dart';

class MapView extends StatefulWidget {
  const MapView({
    super.key,
    required this.cast,
    this.focus,
    this.onPerson,
    this.onEmpty,
    this.onMoved,
    this.insets = EdgeInsets.zero,
  });

  final Cast cast;

  /// The one being looked at. Their ties light up, the rest fade.
  final String? focus;
  final ValueChanged<Person>? onPerson;
  final VoidCallback? onEmpty;
  final void Function(Person, double x, double y)? onMoved;

  /// Room taken by bars and panels, so nobody stands behind them.
  final EdgeInsets insets;

  @override
  State<MapView> createState() => MapViewState();
}

class MapViewState extends State<MapView> with TickerProviderStateMixin {
  Offset center = Offset.zero;
  double zoom = 1;
  Size size = Size.zero;
  bool _placed = false;

  late final AnimationController _cam =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 480))
        ..addListener(_onCam);
  late final AnimationController _pop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  late final AnimationController _fade =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  Offset _fromC = Offset.zero, _toC = Offset.zero;
  double _fromZ = 1, _toZ = 1;

  Set<String> _known = {}, _new = {};
  String? _lit;

  /// Where people were, while they walk to a new place.
  Map<String, Offset> _was = {}, _at = {};
  late final AnimationController _walk =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: 1);

  // Dragging a person.
  String? _held, _dropped;
  Offset _heldAt = Offset.zero;

  // Dragging the map.
  double _startZoom = 1;
  Offset _grab = Offset.zero;

  @override
  void initState() {
    super.initState();
    _known = {for (final p in widget.cast.people) p.id};
    _at = _places();
    _lit = widget.focus;
    if (_lit != null) _fade.value = 1;
    // Cut the faces out a few at a time, so the first zoom in doesn't have to
    // make sixty of them in one frame.
    final cast = widget.cast;
    void warm(int from) {
      if (!mounted || from >= cast.people.length) return;
      for (final p in cast.people.skip(from).take(4)) {
        lookPicture(cast.look(p), p.kind);
      }
      SchedulerBinding.instance.addPostFrameCallback((_) => warm(from + 4));
      SchedulerBinding.instance.scheduleFrame();
    }

    if (cast.people.length > 12) SchedulerBinding.instance.addPostFrameCallback((_) => warm(0));
  }

  @override
  void dispose() {
    _cam.dispose();
    _pop.dispose();
    _walk.dispose();
    _fade.dispose();
    super.dispose();
  }

  void _onCam() {
    final t = Curves.easeInOutCubic.transform(_cam.value);
    setState(() {
      center = Offset.lerp(_fromC, _toC, t)!;
      zoom = _fromZ * pow(_toZ / _fromZ, t);
    });
  }

  void _fly(Offset c, double z) {
    if (MediaQuery.of(context).disableAnimations) {
      setState(() {
        center = c;
        zoom = z;
      });
      return;
    }
    _fromC = center;
    _fromZ = zoom;
    _toC = c;
    _toZ = z;
    _cam.forward(from: 0);
  }

  @override
  void didUpdateWidget(MapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = {for (final p in widget.cast.people) p.id};
    final fresh = now.difference(_known);
    if (fresh.isNotEmpty) {
      _new = fresh;
      _pop.forward(from: 0);
    }
    _known = now;
    final places = _places();
    if (places.entries.any((e) => _at[e.key] != null && _at[e.key] != e.value && e.key != _dropped)) {
      _was = _at;
      _walk.forward(from: 0);
    }
    if (widget.cast.asOf != oldWidget.cast.asOf && widget.focus == null) {
      // Looking back, the view closes in on whoever was there. They stand
      // where they always stand.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) fit();
      });
    }
    _dropped = null;
    _at = places;
    if (widget.focus != oldWidget.focus) {
      if (widget.focus != null) {
        _lit = widget.focus;
        _fade.forward();
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.focus != null) showPerson(widget.focus!);
        });
      } else {
        _fade.reverse();
      }
    }
  }

  Map<String, Offset> _places() => {for (final p in widget.cast.people) p.id: Offset(p.x ?? 0, p.y ?? 0)};

  Offset _pos(Person p) => p.id == _held ? _heldAt : Offset(p.x ?? 0, p.y ?? 0);

  /// The part of the screen that isn't under a panel.
  Rect get _open => widget.insets.deflateRect(Offset.zero & size);

  Offset toScreen(Offset w) => (w - center) * zoom + size.center(Offset.zero);
  Offset toWorld(Offset s) => (s - size.center(Offset.zero)) / zoom + center;

  ({Offset c, double z}) _fitFor(Iterable<Person> who, {double maxZoom = 1.15}) {
    if (who.isEmpty) return (c: Offset.zero, z: 1);
    var r = Rect.fromCenter(center: _pos(who.first), width: 1, height: 1);
    for (final p in who) {
      r = r.expandToInclude(Rect.fromCenter(center: _pos(p).translate(0, -6), width: 132, height: 196));
    }
    final open = _open;
    final z = min(open.width / (r.width + 10), open.height / (r.height + 16)).clamp(.24, maxZoom);
    // The middle of the crowd goes in the middle of the open part.
    return (c: r.center - (open.center - size.center(Offset.zero)) / z, z: z);
  }

  void fit({bool jump = false}) {
    final f = _fitFor(widget.cast.people);
    if (jump) {
      center = f.c;
      zoom = f.z;
    } else {
      _fly(f.c, f.z);
    }
  }

  /// Brings someone, and the people they know if they fit, into view.
  void showPerson(String id) {
    final p = widget.cast.person(id);
    if (p == null) return;
    final f = _fitFor([
      p,
      for (final t in widget.cast.tiesOf(id))
        ?widget.cast.person(t.tie.other(id))
    ], maxZoom: 1.1);
    if (f.z > .5) return _fly(f.c, f.z);
    final z = zoom.clamp(.6, 1.0);
    _fly(_pos(p) - (_open.center - size.center(Offset.zero)) / z, z);
  }

  MapPlan _plan() => MapPlan(
        widget.cast,
        {for (final p in widget.cast.people) p.id: _pos(p)},
        max(detailAt(widget.cast, zoom), widget.focus != null ? 1 : 0),
      );

  /// Whether someone is on screen, with their name if there's room.
  bool sees(Person p) {
    final st = _plan().of(p);
    return st.alpha > .5 && _open.contains(toScreen(st.at));
  }

  /// People who are neither shown nor counted. Always empty, or it's a bug.
  List<Person> get unseen {
    final plan = _plan();
    final out = [for (final p in widget.cast.people) if (plan.of(p).alpha < .5) p];
    return [
      for (final p in out)
        if (out.where((q) => q.group == p.group).length != (plan.hidden[p.group] ?? 0)) p
    ];
  }

  Person? _hit(Offset at) {
    Person? best;
    var bestD = double.infinity;
    final plan = _plan();
    for (final p in widget.cast.people) {
      final st = plan.of(p);
      if (st.alpha < .5) continue;
      final s = toScreen(st.at);
      final d = Offset(at.dx - s.dx, (at.dy - s.dy) * .82).distance;
      if (d < max(26, 52 * st.scale * zoom) && d < bestD) {
        best = p;
        bestD = d;
      }
    }
    return best;
  }

  /// From far away, tapping a patch goes to it.
  bool _enter(Offset at) {
    final plan = _plan();
    if (plan.detail > .5) return false;
    final w = toWorld(at);
    for (final e in plan.patches.entries) {
      if (!e.value.contains(w)) continue;
      final f = _fitFor(widget.cast.people.where((p) => p.group == e.key));
      _fly(f.c, max(f.z, near + .04));
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final paper = Paper.of(context);
    return LayoutBuilder(builder: (context, box) {
      if (box.biggest != size) {
        size = box.biggest;
        if (!_placed && size.width > 0) {
          _placed = true;
          fit(jump: true);
        }
      }
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: (d) {
          _cam.stop();
          _startZoom = zoom;
          _grab = toWorld(d.localFocalPoint);
        },
        onScaleUpdate: (d) => setState(() {
          zoom = (_startZoom * d.scale).clamp(.22, 2.4);
          center = _grab - (d.localFocalPoint - size.center(Offset.zero)) / zoom;
        }),
        onTapUp: (d) {
          final p = _hit(d.localPosition);
          if (p != null) {
            widget.onPerson?.call(p);
          } else if (!_enter(d.localPosition)) {
            widget.onEmpty?.call();
          }
        },
        onLongPressStart: widget.onMoved == null
            ? null
            : (d) {
                final p = _hit(d.localPosition);
                if (p == null) return;
                setState(() {
                  _held = p.id;
                  _heldAt = toWorld(d.localPosition);
                });
              },
        onLongPressMoveUpdate: (d) {
          if (_held != null) setState(() => _heldAt = toWorld(d.localPosition));
        },
        onLongPressEnd: (_) {
          final p = _held == null ? null : widget.cast.person(_held!);
          final at = _heldAt;
          _dropped = p?.id;
          setState(() => _held = null);
          if (p != null) widget.onMoved?.call(p, at.dx, at.dy);
        },
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: MapPainter(
              cast: widget.cast,
              paper: paper,
              center: center,
              zoom: zoom,
              focus: widget.focus ?? _lit,
              fade: _fade,
              pop: _pop,
              fresh: _new,
              walk: _walk,
              was: _was,
              held: _held,
              heldAt: _heldAt,
              textScale: MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.4),
            ),
          ),
        ),
      );
    });
  }
}

class MapPainter extends CustomPainter {
  MapPainter({
    required this.cast,
    required this.paper,
    required this.center,
    required this.zoom,
    this.focus,
    this.fade,
    this.pop,
    this.fresh = const {},
    this.walk,
    this.was = const {},
    this.held,
    this.heldAt = Offset.zero,
    this.textScale = 1,
    this.everyone = false,
  }) : super(repaint: Listenable.merge([fade, pop, walk]));

  final Cast cast;
  final Paper paper;
  final Offset center;
  final double zoom;
  final String? focus;
  final Animation<double>? fade, pop, walk;
  final Map<String, Offset> was;
  final Set<String> fresh;
  final String? held;
  final Offset heldAt;
  final double textScale;

  /// Leave nobody out, however far away: a poster can't be zoomed.
  final bool everyone;

  Offset _pos(Person p) {
    if (p.id == held) return heldAt;
    final to = Offset(p.x ?? 0, p.y ?? 0), from = was[p.id];
    if (from == null || walk == null || walk!.value >= 1) return to;
    return Offset.lerp(from, to, Curves.easeInOutCubic.transform(walk!.value))!;
  }

  /// Someone who has just arrived pops up.
  double _grow(String id) {
    final a = pop;
    if (a == null || !a.isAnimating || !fresh.contains(id)) return 1;
    return Curves.easeOutBack.transform(a.value).clamp(0, 1.2);
  }

  double _bend(LiveTie t) => t.tie.id.codeUnits.fold(0, (a, b) => a + b).isEven ? .07 : -.07;

  /// The last drawing of everything but the names. Panning moves it, and a
  /// pinch only draws it again when the zoom has changed enough to notice, so
  /// a hundred people move as easily as five.
  static (Cast, Color, double, double, String?, double, bool, ui.Picture)? _drawn;

  @override
  void paint(Canvas c, Size size) {
    final f = focus == null ? 0.0 : (fade?.value ?? 1);
    c.drawRect(Offset.zero & size, Paint()..color = paper.ground);
    // While people step out of their groups every little step shows. Before
    // and after that the same drawing will do until the lines would look too
    // thick or thin: five percent.
    var detail = detailAt(cast, zoom);
    final steps = detail > 0 && detail < 1 ? 60 : 20;
    final z = exp((log(zoom) * steps).round() / steps);
    if (steps == 60) detail = detailAt(cast, z);
    final still = held == null && !(pop?.isAnimating ?? false) && !(walk?.isAnimating ?? false);
    final pos = {for (final p in cast.people) p.id: _pos(p)};
    final plan = MapPlan(cast, pos, everyone ? 1 : max(detail, f));
    final near = {
      ?focus,
      if (focus != null)
        for (final t in cast.tiesOf(focus!)) t.tie.other(focus!)
    };

    c.save();
    c.translate(size.width / 2, size.height / 2);
    c.scale(zoom);
    c.translate(-center.dx, -center.dy);
    final d = _drawn;
    if (still && d != null && identical(d.$1, cast) && d.$2 == paper.ground && d.$3 == z && d.$4 == plan.detail && d.$5 == focus && d.$6 == f && d.$7 == everyone) {
      c.drawPicture(d.$8);
    } else {
      final rec = ui.PictureRecorder();
      _world(Canvas(rec), plan, pos, near, f, z);
      final pic = rec.endRecording();
      c.drawPicture(pic);
      _drawn = still ? (cast, paper.ground, z, plan.detail, focus, f, everyone, pic) : null;
    }
    c.restore();
    _names(c, size, plan, near, f);
  }

  void _world(Canvas c, MapPlan plan, Map<String, Offset> pos, Set<String> near, double f, double z) {
    final who = {for (final p in cast.people) p.id: p};
    _lands(c, plan, pos, z);

    final w = (2.5 / z).clamp(1.6, 5.5);
    void tie(LiveTie t, double alpha, double width) {
      final from = plan.of(who[t.tie.a]!), to = plan.of(who[t.tie.b]!);
      final a = from.at, b = to.at;
      alpha *= min(from.alpha, to.alpha) * (from.main && to.main ? 1 : plan.detail);
      if (alpha < .02) return;
      final d = b - a, len = max(d.distance, 1.0), u = d / len;
      final ra = 36 * from.scale, rb = 36 * to.scale;
      if (len < ra + rb + 8) return;
      final g = min(_grow(t.tie.a), _grow(t.tie.b)).clamp(0.0, 1.0);
      drawTie(c, a + u * ra, b - u * rb, t.now.type,
          paper.tie(t.now.type).withValues(alpha: alpha * g), width,
          bend: _bend(t), reverse: firstLeads(t.now.label));
    }

    final crowd = cast.people.length > 14;
    // From far away only the main players' ties cross the map.
    final stars = plan.stars;
    for (final t in cast.ties) {
      if (focus != null && t.tie.touches(focus!)) continue;
      final met = t.now.type == TieType.met;
      // SYL's guesses from a book's text wait until you ask about someone.
      if (cast.people.length > 6 && t.now.label == 'seen with') continue;
      // In a crowd, ties inside a group speak up and the long ones step back.
      final far = crowd && who[t.tie.a]!.group != who[t.tie.b]!.group;
      final quiet = far && !(stars.contains(t.tie.a) && stars.contains(t.tie.b));
      tie(t, (met ? .5 : .85) * (far ? .5 : 1) * (quiet ? plan.detail : 1), w * (met || far ? .75 : 1));
    }

    // Faces, the nearest in front.
    final order = [...cast.people]..sort((a, b) => pos[a.id]!.dy.compareTo(pos[b.id]!.dy));
    void face(Person p) {
      final st = plan.of(p);
      // Coming and going they grow and shrink. Fading that many faces is what
      // makes a phone stutter.
      final k = st.scale * st.alpha * _grow(p.id) * (p.id == held ? 1.15 : 1) * .92;
      if (k < .03) return;
      c.save();
      c.translate(st.at.dx, st.at.dy);
      c.scale(k);
      c.drawPicture(lookPicture(cast.look(p), p.kind));
      c.restore();
    }

    for (final p in order) {
      if (!near.contains(p.id)) face(p);
    }
    if (focus == null) return;
    // One sheet of thin paper over everybody else.
    c.drawColor(paper.ground.withValues(alpha: f * .76), BlendMode.srcOver);
    for (final t in cast.tiesOf(focus!)) {
      tie(t, .82 + .18 * f, w * (1 + .35 * f));
    }
    for (final p in order) {
      if (near.contains(p.id)) face(p);
    }
  }

  /// Words on the map, set once and kept.
  static final _set = <(String, TextStyle, double, int, bool), TextPainter>{};
  static TextPainter _words(String s, TextStyle style, double room, {int lines = 1, bool rim = false}) {
    if (_set.length > 700) _set.clear();
    return _set[(s, style, room, lines, rim)] ??= TextPainter(
      text: TextSpan(
          text: s,
          style: !rim
              ? style
              : TextStyle(
                  fontFamily: style.fontFamily,
                  fontWeight: style.fontWeight,
                  fontSize: style.fontSize,
                  height: style.height,
                  letterSpacing: style.letterSpacing,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeJoin = StrokeJoin.round
                    ..strokeWidth = 4
                    ..color = style.color!)),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: lines,
      ellipsis: '…',
    )..layout(maxWidth: room);
  }

  /// Names stay at a size you can read however far out you are. When there
  /// isn't room for all of them, the people who matter most keep theirs.
  void _names(Canvas c, Size size, MapPlan plan, Set<String> near, double f) {
    final pos = plan.where;
    Offset scr(Offset w) => (w - center) * zoom + size.center(Offset.zero);
    final order = [...cast.people]..sort((a, b) {
        final x = near.contains(a.id) ? 1 : 0, y = near.contains(b.id) ? 1 : 0;
        return y != x ? y - x : cast.weight(b).compareTo(cast.weight(a));
      });
    final faces = {
      for (final p in cast.people)
        if (plan.of(p).alpha > .5)
          p.id: Rect.fromCenter(center: scr(pos[p.id]!), width: 52 * zoom * plan.of(p).scale, height: 70 * zoom * plan.of(p).scale)
    };
    final fs = (13.5 + 4.5 * (zoom - .4) + 2.5 * (1 - plan.detail)).clamp(13.0, 19.0) * textScale;
    double half(double v) => (v * 2).round() / 2;
    final said = <Rect>[];
    // Two short lines beat one long one that runs into the neighbours.
    final room = ((colW * (2 - .8 * plan.detail) * zoom).clamp(82.0 * textScale, 150.0) / 4).round() * 4.0;
    for (final p in order) {
      if (_grow(p.id) < .5) continue;
      final st = plan.of(p);
      if (!st.main && plan.detail < .6) continue;
      final at = scr(pos[p.id]!);
      if (at.dx < -80 || at.dx > size.width + 80 || at.dy < -80 || at.dy > size.height + 80) continue;
      final lit = near.contains(p.id) && f > .5;
      final dim = near.contains(p.id) ? 0.0 : (f * 12).round() / 12;
      final fit = half(p.id == focus && f > .5 ? fs * 1.25 : fs);
      final tp = _words(cast.short(p), sign(fit, color: paper.ink.withValues(alpha: 1 - dim * .8)), room, lines: 2);
      var o = at + Offset(-tp.width / 2, 47 * st.scale * max(st.alpha, .4) * zoom + 2);
      // Nobody loses half their name to the edge of the screen.
      if (at.dx > 0 && at.dx < size.width && tp.width < size.width - 8) {
        o = Offset(o.dx.clamp(4.0, size.width - 4 - tp.width), o.dy);
      }
      final r = o & tp.size;
      final clash = said.any(r.overlaps) ||
          faces.entries.any((q) => q.key != p.id && q.value.overlaps(r.deflate(2)));
      if (clash && !lit) continue;
      said.add(r);
      // A rim of paper keeps the lines from running through the letters.
      _words(cast.short(p), sign(fit, color: (p.group.isEmpty ? paper.ground : paper.land).withValues(alpha: 1 - dim)), room,
              lines: 2, rim: true)
          .paint(c, o);
      tp.paint(c, o);
    }

    // What each of their ties is, written on the line.
    if (focus == null || f <= .6) return;
    for (final t in cast.tiesOf(focus!)) {
      final a = pos[t.tie.a]!, b = pos[t.tie.b]!;
      final d = b - a;
      if (d.distance * zoom < 120 || t.now.label.isEmpty || t.now.label == 'seen with') continue;
      final n = Offset(-d.dy, d.dx) / max(d.distance, 1);
      final tp = TextPainter(
        text: TextSpan(
            text: t.now.label,
            style: text(14.5 * textScale,
                weight: FontWeight.w800,
                height: 1.1,
                color: paper.tie(t.now.type).withValues(alpha: (f - .6) * 2.5))),
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: 150);
      // Somewhere along the line that isn't on a face or another word.
      Rect? spot;
      for (final u in const [.5, .4, .6, .32, .68]) {
        final m = scr(a + d * u + n * d.distance * _bend(t) * 2 * u * (1 - u));
        final r = Rect.fromCenter(center: m, width: tp.width + 12, height: tp.height + 5);
        if (said.any(r.overlaps) || faces.entries.any((q) => near.contains(q.key) && q.value.overlaps(r))) continue;
        spot = r;
        break;
      }
      if (spot == null) continue;
      final r = spot;
      said.add(r);
      c.drawPath(Cut(t.now.label.length, 3).getOuterPath(r), Paint()..color = paper.ground);
      tp.paint(c, r.topLeft + const Offset(6, 2.5));
    }
  }

  /// A patch of darker paper under each group, with its name on it.
  void _lands(Canvas c, MapPlan plan, Map<String, Offset> pos, double zoom) {
    final detail = plan.detail;
    final names = <(TextPainter, Offset, double)>[];
    for (final g in cast.groups) {
      final mates = [for (final p in cast.people) if (p.group == g) p];
      if (mates.length < 2) continue;
      final at = [for (final p in mates) pos[p.id]!];
      var box = Rect.fromCircle(center: at.first, radius: 1);
      final pts = <Offset>[];
      for (final p in mates) {
        final o = pos[p.id]!;
        // Hats need headroom.
        final up = 60.0 * cast.weight(p) + 6;
        box = box.expandToInclude(Rect.fromLTRB(o.dx - 66, o.dy - up, o.dx + 66, o.dy + 86));
        final n = Random((o.dx * 7 + o.dy).round());
        for (final (x, y) in const [(-66, -44), (-46, -62), (46, -62), (66, -44), (66, 66), (48, 86), (-48, 86), (-66, 66)]) {
          pts.add(o + Offset(x + n.nextDouble() * 5, y + n.nextDouble() * 5));
        }
      }
      final more = plan.hidden[g] ?? 0;
      final tp = TextPainter(
        text: TextSpan(
            // A single row has no room for the count underneath.
            text: detail < .5 && more > 0 && box.height < 230 ? '$g +$more' : g,
            style: sign((21 / zoom).clamp(24.0, 46.0), color: paper.ink.withValues(alpha: .72))),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 2,
      )..layout();
      // The name sits over the top row, never wider than the patch.
      final top = [for (final o in at) if (o.dy < at.map((q) => q.dy).reduce(min) + 70) o.dx];
      final cx = (top.reduce(min) + top.reduce(max)) / 2;
      final room = max(top.reduce(max) - top.reduce(min) + 118, 118.0);
      // On a narrow patch a long name takes two lines before it shrinks.
      if (tp.width > room * 1.25 && g.contains(' ')) tp.layout(maxWidth: max(room, tp.minIntrinsicWidth + 1));
      final k = min(1.0, min(room / tp.width, 78 / tp.height));
      final w = tp.width * k, h = tp.height * k;
      final o = Offset(cx - w / 2, box.top - 2 - h);
      pts.addAll([
        o + const Offset(-8, -5),
        o + Offset(w + 8, -8),
        Offset(cx + room / 2 + 6, box.top + 10),
        Offset(cx - room / 2 - 6, box.top + 10),
      ]);
      c.drawPath(Path()..addPolygon(_hull(pts), true), Paint()..color = paper.land);
      names.add((tp, o, k));
      // Nobody just disappears: a patch says how many more are in it.
      if (more > 0 && detail < .5 && box.height >= 230) {
        final t = _words(box.width < 170 ? '+$more' : 'and $more more', text((15 / zoom).clamp(17.0, 60.0), weight: FontWeight.w700, color: paper.ink, height: 1), 600);
        final s = min(1.0, min((box.width - 12) / t.width, 44 / t.height));
        names.add((t, Offset(box.center.dx - t.width * s / 2, box.bottom - 8 - t.height * s), s));
      }
    }
    for (final (tp, o, k) in names) {
      c.save();
      c.translate(o.dx, o.dy);
      c.scale(k);
      tp.paint(c, Offset.zero);
      c.restore();
    }
  }

  static List<Offset> _hull(List<Offset> pts) {
    final p = [...pts]..sort((a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy));
    double cross(Offset o, Offset a, Offset b) =>
        (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
    List<Offset> half(Iterable<Offset> it) {
      final h = <Offset>[];
      for (final q in it) {
        while (h.length >= 2 && cross(h[h.length - 2], h.last, q) <= 0) {
          h.removeLast();
        }
        h.add(q);
      }
      return h..removeLast();
    }

    return [...half(p), ...half(p.reversed)];
  }

  @override
  bool shouldRepaint(MapPainter o) => true;
}
