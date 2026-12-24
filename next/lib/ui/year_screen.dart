// Everyone you met this year, in one group photo.

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/relations.dart';
import '../core/year.dart';
import 'book_screen.dart';
import 'face.dart';
import 'poster.dart';
import 'theme.dart';
import 'widgets.dart';

class YearScreen extends StatefulWidget {
  const YearScreen({super.key});
  @override
  State<YearScreen> createState() => _YearScreenState();
}

class _YearScreenState extends State<YearScreen> with SingleTickerProviderStateMixin {
  int _year = DateTime.now().year;
  late final _walk = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  Guest? _who;

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final y = ReadingYear(store.lib, _year);
    final years = {DateTime.now().year, for (final x in store.lib.people) x.metAt.year}.toList()..sort();
    if (MediaQuery.of(context).disableAnimations) _walk.value = 1;
    final lines = [
      if (y.finished.isNotEmpty)
        '${plural(y.finished.length, 'book')} finished, ${plural(y.chapters, 'chapter')} read on ${plural(y.evenings, 'evening')}.'
      else if (y.chapters > 0)
        '${plural(y.chapters, 'chapter')} read on ${plural(y.evenings, 'evening')}.',
      if (y.dead > 0) y.dead == 1 ? 'One of them is dead.' : '${y.dead} of them are dead.',
      if (y.knowsEveryone case final g?) '${shortName(g.person.name)} knows the most people: ${g.ties}.',
      if (y.mostHated case final g? when g.person.id != y.knowsEveryone?.person.id)
        '${shortName(g.person.name)} has the most enemies: ${g.enemies}.',
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          PageTop('Everyone you met', actions: [
            if (y.guests.length > 1)
              IconButton(
                tooltip: 'Share the photo',
                icon: Icon(Icons.ios_share_sharp, color: p.ink),
                onPressed: () async {
                  final png = await drawCrowd(y, p);
                  if (context.mounted) await sharePng(context, png, 'syl-$_year');
                },
              ),
          ]),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final plan = CrowdPlan(y.guests, box.biggest);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => setState(() => _who = plan.hit(d.localPosition)),
                child: Semantics(
                  label: 'A group photo of ${peopleCount(y.guests.length)}',
                  child: CustomPaint(size: box.biggest, painter: CrowdPainter(y, plan, p, _walk, _who?.person.id)),
                ),
              );
            }),
          ),
          Container(
            width: double.infinity,
            color: p.sheet,
            // The same height for a person as for the year, so nobody in the
            // photo shifts when you tap someone.
            constraints: const BoxConstraints(minHeight: 178),
            padding: EdgeInsets.fromLTRB(18, 14, 14, 14 + MediaQuery.of(context).padding.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (_who case final g?)
                Row(children: [
                  Face(g.look, size: 70, edge: p.field),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(g.person.name, style: sign(25, color: p.ink)),
                      Text(g.book.title, style: text(17, weight: FontWeight.w700, color: p.ink)),
                      if (g.person.about.isNotEmpty)
                        Text(g.person.about, maxLines: 2, overflow: TextOverflow.ellipsis, style: text(17, color: p.ink, height: 1.2)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Slab('Go', size: 20, height: 50, semantics: 'Go to their map', onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => BookScreen(bookId: g.book.id, focus: g.person.id)))),
                ])
              else if (y.guests.isEmpty)
                Text('Nobody in the photo yet. Everyone you add to a map this year lines up here.', style: text(20, color: p.ink))
              else ...[
                Text('${peopleCount(y.guests.length)} in $_year', style: sign(33, color: p.ink)),
                const SizedBox(height: 2),
                for (final l in lines) Text(l, style: text(18.5, color: p.ink)),
              ],
              if (years.length > 1) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 7, children: [
                  for (final v in years)
                    Pick('$v', on: v == _year, onTap: () {
                      setState(() {
                        _year = v;
                        _who = null;
                      });
                      _walk.forward(from: 0);
                    }),
                ]),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Where everyone stands for the photo: rows from back to front, each row in
/// the gaps of the one behind.
class CrowdPlan {
  CrowdPlan(List<Guest> guests, this.size) {
    final n = guests.length;
    if (n == 0) return;
    var rows = 1;
    for (var r = 1; r <= n && r < 30; r++) {
      final f = min(size.width / ((n / r).ceil() * .68 + .4), size.height * .9 / (r * .58 + .7));
      if (f > face) {
        face = f;
        rows = r;
      }
    }
    face = min(face, 132);
    final per = (n / rows).ceil();
    final top = size.height - ((rows - 1) * .58 + 1) * face;
    var i = 0;
    for (var r = 0; r < rows; r++) {
      // The back row takes what's left over, so the front one is full.
      final count = r == 0 ? n - per * (rows - 1) : per;
      final gap = min(face * .82, (size.width - face * .9) / max(1, per - .5));
      final x0 = size.width / 2 - gap * (count - 1) / 2 + (rows > 1 ? (r.isOdd ? gap / 4 : -gap / 4) : 0);
      for (var k = 0; k < count && i < n; k++, i++) {
        final g = guests[i];
        // Nobody stands quite still.
        final jig = ((g.look.seed >> 5) % 9 - 4) * face * .012;
        spots.add((g, Offset(x0 + k * gap, top + r * face * .58 + face * .54 + jig)));
      }
    }
  }
  final Size size;
  double face = 0;
  final spots = <(Guest, Offset)>[];

  Guest? hit(Offset p) {
    for (final (g, at) in spots.reversed) {
      if (Rect.fromCenter(center: at.translate(0, -face * .06), width: face * .64, height: face * .8).contains(p)) return g;
    }
    return null;
  }
}

class CrowdPainter extends CustomPainter {
  CrowdPainter(this.year, this.plan, this.paper, this.walk, this.picked) : super(repaint: walk);
  final ReadingYear year;
  final CrowdPlan plan;
  final Paper paper;
  final Animation<double>? walk;
  final String? picked;

  @override
  void paint(Canvas c, Size s) {
    // The year hangs on the wall behind them.
    final tp = TextPainter(
      text: TextSpan(text: '${year.year}', style: sign(200, color: paper.land)),
      textDirection: TextDirection.ltr,
    )..layout();
    c.save();
    c.translate(s.width * .03, 0);
    c.scale(s.width * .94 / tp.width);
    tp.paint(c, Offset.zero);
    c.restore();

    final t = walk?.value ?? 1;
    final n = plan.spots.length;
    for (var i = 0; i < n; i++) {
      final (g, at) = plan.spots[i];
      final in_ = Curves.easeOutBack.transform(((t - i / n * .78) / .22).clamp(0, 1));
      if (in_ <= 0) continue;
      final up = g.person.id == picked ? plan.face * .16 : 0.0;
      c.save();
      c.translate(at.dx, at.dy + (1 - in_) * plan.face * .9 - up);
      c.scale(plan.face / 106);
      // Everyone wears their book's colour.
      c.drawPicture(lookPicture(g.look, g.person.kind, cloth: Paper(g.book.hue, dark: false).ground));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(CrowdPainter o) => true;
}

Future<Uint8List> drawCrowd(ReadingYear y, Paper paper) async {
  const w = 1440.0, h = 1800.0, foot = 170.0, area = Size(w, h - foot);
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)..drawColor(paper.ground, BlendMode.src);
  CrowdPainter(y, CrowdPlan(y.guests, area), paper, null, null).paint(c, area);
  c.drawRect(const Rect.fromLTWH(0, h - foot, w, foot), Paint()..color = paper.sheet);
  final tp = TextPainter(
    text: TextSpan(text: 'The ${peopleCount(y.guests.length)} I met in books in ${y.year}', style: sign(70, color: paper.ink)),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: w - 120);
  tp.paint(c, Offset(60, h - foot / 2 - tp.height / 2));
  final img = await rec.endRecording().toImage(w.round(), h.round());
  return (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}
