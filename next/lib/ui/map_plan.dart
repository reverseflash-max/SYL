// How the map copes with a crowd. From far away you see the groups, each with
// its leading faces drawn large, and the ties between those. Come closer and
// everyone steps out to their own place. Small casts are always shown whole.

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/cast.dart';
import '../core/model.dart';

/// At this zoom and closer, everybody is on show.
const near = .66;
const _far = .52;

/// 0 is groups only, 1 is everyone.
double detailAt(Cast cast, double zoom) {
  if (cast.people.length <= 12) return 1;
  final t = ((zoom - _far) / (near - _far)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

typedef Stand = ({Offset at, double scale, double alpha, bool main});

class MapPlan {
  MapPlan(this.cast, Map<String, Offset> home, this.detail) {
    final byGroup = <String, List<Person>>{};
    for (final p in cast.people) {
      byGroup.putIfAbsent(p.group, () => []).add(p);
    }
    final alone = [
      for (final e in byGroup.entries)
        if (e.key.isEmpty || e.value.length < 2) ...e.value
    ]..sort((a, b) => cast.weight(b).compareTo(cast.weight(a)));
    for (final (i, p) in alone.indexed) {
      final w = cast.weight(p), main = i < 6;
      _put(p, home[p.id]!, w, main ? max(w, 1.12) : w * .62, home[p.id]!, main, 1);
    }
    for (final e in byGroup.entries) {
      if (e.key.isEmpty || e.value.length < 2) continue;
      final at = [for (final p in e.value) home[p.id]!];
      var box = Rect.fromCircle(center: at.first, radius: 1);
      for (final o in at) {
        box = box.expandToInclude(Rect.fromLTRB(o.dx - 66, o.dy - 66, o.dx + 66, o.dy + 86));
      }
      // Its name counts as part of it.
      patches[e.key] = Rect.fromLTRB(box.left, box.top - 66, box.right, box.bottom);
      final who = [...e.value]..sort((a, b) => cast.weight(b).compareTo(cast.weight(a)));
      final lead = who.take(who.length < 4 ? who.length : min(3, who.length ~/ 2)).toList();
      if (who.length > lead.length) {
        // Whoever was added last is always in sight.
        final latest = who.reduce((a, b) => b.metAt.isAfter(a.metAt) ? b : a);
        if (!lead.contains(latest)) {
          lead.last = latest;
          who
            ..remove(latest)
            ..insert(lead.length - 1, latest);
        }
        hidden[e.key] = who.length - lead.length;
        // Room for "and 9 more".
        box = Rect.fromLTRB(box.left, box.top, box.right, box.bottom - 50);
      }
      // The arrangement of the leads that lets their faces be biggest.
      var cols = 1;
      var size = 0.0;
      for (var c = 1; c <= lead.length; c++) {
        final r = (lead.length / c).ceil();
        final k = min(box.width / c / 118, box.height / r / 158);
        if (k > size) {
          size = k;
          cols = c;
        }
      }
      final rows = (lead.length / cols).ceil();
      size = size.clamp(.9, 1.9);
      for (final (i, p) in who.indexed) {
        final w = cast.weight(p);
        if (i >= lead.length) {
          _put(p, home[p.id]!, w, w * .4, home[p.id]!, false, detail);
          continue;
        }
        final r = i ~/ cols;
        final inRow = r == rows - 1 ? lead.length - r * cols : cols;
        final spot = who.length < 4
            ? home[p.id]!
            : Offset(box.center.dx + (i % cols - (inRow - 1) / 2) * box.width / cols,
                box.top + box.height * (r + .5) / rows - 8 * size);
        _put(p, home[p.id]!, w, who.length < 4 ? max(w, 1.1) : size, spot, true, 1);
      }
    }
  }

  final Cast cast;
  final double detail;
  final Map<String, Rect> patches = {};

  /// How many of each group are not shown from far away.
  final Map<String, int> hidden = {};
  final Map<String, Stand> _stand = {};

  void _put(Person p, Offset home, double scale, double farScale, Offset far, bool main, double alpha) {
    _stand[p.id] = (
      at: Offset.lerp(far, home, detail)!,
      scale: farScale + (scale - farScale) * detail,
      alpha: alpha,
      main: main,
    );
  }

  Stand of(Person p) => _stand[p.id]!;
  /// The six people the story hangs on.
  late final Set<String> stars = {
    for (final p in ([...cast.people]..sort((a, b) => cast.weight(b).compareTo(cast.weight(a)))).take(6)) p.id
  };
  late final Map<String, Offset> where = {for (final e in _stand.entries) e.key: e.value.at};
}
