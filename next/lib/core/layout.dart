// Where everyone stands.
//
// Two rules make this a map rather than a graph. People already placed never
// move when someone new arrives, so you can remember where they are. And
// anyone you drag stays exactly where you put them.

import 'dart:math';

import 'model.dart';

class Spot {
  Spot(this.id, this.x, this.y, {this.fixed = false, this.group = '', this.size = 1, this.placed = true});
  final String id;
  double x, y;
  bool fixed;
  String group;
  double size;

  /// False for someone who has just arrived and has no place yet.
  bool placed;
}

typedef Pull = ({String a, String b, TieType type});

/// The space a group's patch covers, its name included.
({double l, double t, double r, double b}) _patch(Iterable<Spot> who) {
  var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
  for (final s in who) {
    l = min(l, s.x - 72);
    r = max(r, s.x + 72);
    t = min(t, s.y - 130);
    b = max(b, s.y + 90);
  }
  return (l: l, t: t, r: r, b: b);
}

Map<String, List<Spot>> _groups(Iterable<Spot> spots) {
  final g = <String, List<Spot>>{};
  for (final s in spots) {
    if (s.group.isNotEmpty) (g[s.group] ??= []).add(s);
  }
  return g..removeWhere((_, v) => v.length < 2);
}

/// Finds newcomers the free spot nearest the people they know. Nobody else
/// moves.
void settle(List<Spot> spots, List<Pull> pulls) {
  final at = {for (final s in spots) s.id: s};
  final fresh = [for (final s in spots) if (!s.placed) s];
  int known(Spot s) => pulls.where((l) {
        final o = l.a == s.id ? at[l.b] : (l.b == s.id ? at[l.a] : null);
        return o != null && o.placed;
      }).length;
  while (fresh.isNotEmpty) {
    // Whoever knows the most people here goes first.
    fresh.sort((a, b) => known(b).compareTo(known(a)));
    final s = fresh.removeAt(0);
    final here = [for (final o in spots) if (o.placed) o];
    if (here.isEmpty) {
      s
        ..x = 0
        ..y = 0
        ..placed = true;
      continue;
    }
    final friends = [
      for (final l in pulls)
        if (l.a == s.id || l.b == s.id)
          if (at[l.a == s.id ? l.b : l.a] case final o? when o.placed) o
    ];
    final mates = s.group.isEmpty ? <Spot>[] : [for (final o in here) if (o.group == s.group) o];
    final others = [for (final e in _groups(here).entries) if (e.key != s.group) _patch(e.value)];
    final near = mates.isNotEmpty ? [...mates, ...mates, ...friends] : (friends.isNotEmpty ? friends : here);
    final all = _patch(here);
    final mid = (all.l + all.r) / 2;

    var best = double.infinity, bx = 0.0, by = all.b + 90;
    // A little slack in the search keeps the map from looking ruled.
    final rnd = Random(spots.indexOf(s) * 17 + 3);
    for (var y = all.t - 90; y <= all.b + 170; y += 34) {
      for (var x = all.l - 80; x <= all.r + 80; x += 29) {
        final px = x + rnd.nextDouble() * 16, py = y + rnd.nextDouble() * 16;
        var cost = 0.0;
        for (final o in near) {
          final dx = o.x - px, dy = o.y - py;
          cost += sqrt(dx * dx + dy * dy);
        }
        cost /= near.length;
        // A phone is tall: grow down rather than sideways.
        cost += max(0.0, (px - mid).abs() - max(190.0, (all.r - all.l) / 2 - 60)) * 2.2;
        if (cost >= best) continue;
        bool hit(Spot o) => (o.x - px).abs() < 146 && (o.y - py).abs() < 176;
        bool inside(({double l, double t, double r, double b}) q) =>
            px + 62 > q.l && px - 62 < q.r && py + 88 > q.t && py - 66 < q.b;
        if (here.any(hit) || others.any(inside)) continue;
        if (mates.isNotEmpty) {
          // Their patch grows to take them in, over nobody else.
          final q = _patch([...mates, Spot('', px, py)]);
          if (here.any((o) => o.group != s.group && o.x + 60 > q.l && o.x - 60 < q.r && o.y + 86 > q.t && o.y - 62 < q.b)) continue;
          if (others.any((o) => o.l < q.r && o.r > q.l && o.t < q.b && o.b > q.t)) continue;
        }
        best = cost;
        bx = px;
        by = py;
      }
    }
    s
      ..x = best.isFinite ? bx : mid
      ..y = by
      ..placed = true;
  }
}

/// Whether a group's patch runs over somebody else.
bool trespass(List<Spot> spots) {
  for (final e in _groups(spots).entries) {
    final q = _patch(e.value);
    if (spots.any((s) => s.group != e.key && s.x > q.l - 30 && s.x < q.r + 30 && s.y > q.t && s.y < q.b + 30)) return true;
  }
  return false;
}
