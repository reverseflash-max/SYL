// The map as a patchwork: every group is a patch with its people in rows,
// people without a group fill the gaps, and patches never overlap. A short
// search over the order of the patches, and of the people in them, keeps
// those who know each other close.

import 'dart:math';

import 'layout.dart';

/// Room for one person, room for a patch's name, and the gap between patches.
const colW = 142.0, rowH = 172.0, nameH = 66.0, gutter = 26.0;

class _Patch {
  _Patch(this.who, this.named) : cols = who.length == 1 ? 1 : max(1, (sqrt(who.length * .9)).round());
  final List<int> who;
  final bool named;
  int cols;
  int get rows => (who.length / cols).ceil();
  double get height => (named ? nameH : 0) + rows * rowH + gutter;
}

/// Lays everyone out. [stay] is how much it matters that people keep the
/// place they had.
void patchwork(List<Spot> spots, List<Pull> pulls, {double stay = 0}) {
  final index = {for (var i = 0; i < spots.length; i++) spots[i].id: i};
  final links = [
    for (final p in pulls)
      if (index[p.a] case final a?)
        if (index[p.b] case final b?) (a, b)
  ];
  final groups = <String, List<int>>{};
  for (var i = 0; i < spots.length; i++) {
    final g = spots[i].group;
    groups.putIfAbsent(g.isEmpty ? '\u0000$i' : g, () => []).add(i);
  }
  final patches = [for (final g in groups.values) _Patch(g, g.length > 1)];
  final cells = patches.fold(0.0, (a, p) => a + p.cols * p.height);
  // As wide as fits a tall phone.
  final wide = patches.fold(1, (a, p) => max(a, p.cols));
  final width = max(wide, sqrt(cells * .66 / colW).round());

  final xs = List.filled(spots.length, 0.0), ys = List.filled(spots.length, 0.0);
  final hx = [for (final s in spots) s.x], hy = [for (final s in spots) s.y];

  double lay() {
    final sky = List.filled(width, 0.0);
    for (final p in patches) {
      final c = min(p.cols, width);
      var bestX = 0;
      var bestY = double.infinity;
      for (var x = 0; x + c <= width; x++) {
        var y = 0.0;
        for (var k = x; k < x + c; k++) {
          y = max(y, sky[k]);
        }
        if (y < bestY - 1) {
          bestY = y;
          bestX = x;
        }
      }
      for (var k = bestX; k < bestX + c; k++) {
        sky[k] = bestY + p.height;
      }
      final top = bestY + (p.named ? nameH : 0) + 74;
      final n = p.who.length;
      for (var i = 0; i < n; i++) {
        final r = i ~/ c, k = i % c;
        // A short last row stands in the middle.
        final inRow = r == (n - 1) ~/ c ? n - r * c : c;
        xs[p.who[i]] = (bestX + c / 2 + (k - (inRow - 1) / 2) * (c > 1 ? .94 : 1)) * colW;
        ys[p.who[i]] = top + r * rowH;
      }
    }
    var cost = sky.reduce(max) * 7.0;
    for (final (a, b) in links) {
      final dx = xs[a] - xs[b], dy = ys[a] - ys[b];
      cost += sqrt(dx * dx + dy * dy);
    }
    if (stay > 0) {
      for (var i = 0; i < spots.length; i++) {
        if (!spots[i].placed) continue;
        cost += stay * ((xs[i] - width * colW / 2 - hx[i]).abs() + (ys[i] - sky.reduce(max) / 2 - hy[i]).abs());
      }
    }
    return cost;
  }

  final deg = List.filled(spots.length, 0);
  for (final (a, b) in links) {
    deg[a]++;
    deg[b]++;
  }
  if (stay > 0) {
    double mean(_Patch p) => p.who.fold(0.0, (a, i) => a + spots[i].y * 2 + spots[i].x * .3) / p.who.length;
    patches.sort((a, b) => mean(a).compareTo(mean(b)));
  } else {
    patches.sort((a, b) => b.who.length.compareTo(a.who.length));
  }

  final rnd = Random(11);
  var cost = lay();
  final rounds = patches.length * 260 + spots.length * 90;
  final heat = stay > 0 ? 60.0 : 420.0;
  for (var step = 0; step < rounds; step++) {
    final t = heat * pow(1 - step / rounds, 2) + 1;
    void Function() undo;
    final kind = rnd.nextInt(10);
    if (kind < 3 && patches.length > 1) {
      final i = rnd.nextInt(patches.length), j = rnd.nextInt(patches.length);
      final p = patches.removeAt(i);
      patches.insert(j, p);
      undo = () {
        patches.removeAt(j);
        patches.insert(i, p);
      };
    } else if (kind < 6 && patches.length > 1) {
      final i = rnd.nextInt(patches.length), j = rnd.nextInt(patches.length);
      void swap() {
        final p = patches[i];
        patches[i] = patches[j];
        patches[j] = p;
      }

      swap();
      undo = swap;
    } else {
      final p = patches[rnd.nextInt(patches.length)];
      if (p.who.length < 2) continue;
      if (kind == 6) {
        final was = p.cols;
        final to = was + (rnd.nextBool() ? 1 : -1);
        // Not a queue, and not one long line.
        if (to < 1 || to > min(width, 4) || (p.who.length / to).ceil() > 4) continue;
        p.cols = to;
        undo = () => p.cols = was;
      } else {
        final i = rnd.nextInt(p.who.length), j = rnd.nextInt(p.who.length);
        void swap() {
          final w = p.who[i];
          p.who[i] = p.who[j];
          p.who[j] = w;
        }

        swap();
        undo = swap;
      }
    }
    final next = lay();
    if (next <= cost || rnd.nextDouble() < exp((cost - next) / t)) {
      cost = next;
    } else {
      undo();
    }
  }
  lay();
  final cy = (ys.reduce(max) + ys.reduce(min)) / 2;
  for (var i = 0; i < spots.length; i++) {
    // Cut by hand, not by ruler.
    final j = Random(i * 31 + 5);
    spots[i]
      ..x = xs[i] - width * colW / 2 + (j.nextDouble() - .5) * 14
      ..y = ys[i] - cy + (j.nextDouble() - .5) * 18
      ..placed = true;
  }
}
