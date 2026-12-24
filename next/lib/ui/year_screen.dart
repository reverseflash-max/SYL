import 'package:material_ui/material_ui.dart';

import '../core/stats.dart';
import 'theme.dart';
import 'widgets.dart';

class YearScreen extends StatelessWidget {
  const YearScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = Syl.of(context);
    final st = ReadingStats(store.lib);
    final goal = store.lib.settings.yearGoal;
    final done = st.finishedThisYear.length;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 40),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [
                RoundIconButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Back',
                    onTap: () => Navigator.of(context).maybePop()),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('YOUR YEAR IN READING',
                      style: sans(12, weight: 650, spacing: 1.4, color: s.ribbon)),
                  Text('${st.now.year}',
                      style: serif(96, weight: 350, color: s.ink, height: 1.0, spacing: -3)),
                  const SizedBox(height: 10),
                  Semantics(
                    button: true,
                    label: '$done of $goal books. Change goal',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _editGoal(context, goal),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: '$done', style: serif(30, weight: 500, color: s.ink)),
                          TextSpan(text: ' of $goal books', style: serif(22, color: s.dim)),
                          WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Icon(Icons.edit_outlined, size: 16, color: s.faint),
                              )),
                        ])),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _GoalBar(done: done, goal: goal),
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(child: _Big('${st.chaptersThisYear}', 'chapters')),
                    Expanded(child: _Big('${st.nightsThisYear}', 'nights read')),
                    Expanded(child: _Big('${st.longestRun}', 'longest run')),
                  ]),
                  const SizedBox(height: 28),
                  const SectionLabel('Every night this year'),
                ],
              ),
            ),
            _Heatmap(stats: st),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Text('One square per night. Darker means more chapters. A night runs until 4 AM.',
                  style: sans(13, color: s.faint)),
            ),
            if (st.finishedThisYear.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                child: SectionLabel('Finished',
                    trailing: st.averageRating == null
                        ? null
                        : Text('avg ${st.averageRating!.toStringAsFixed(1)} ★',
                            style: sans(13, weight: 600, color: s.dim))),
              ),
              SizedBox(
                height: 230,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  children: [
                    for (final b in st.finishedThisYear)
                      Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: SizedBox(
                          width: 110,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BookCover(b, width: 110),
                              const SizedBox(height: 8),
                              Text(_month(b.finishedAt!.month),
                                  style: sans(12, weight: 650, spacing: 1, color: s.faint)),
                              if (b.rating != null)
                                Text('★' * b.rating!, style: sans(13, color: s.ribbon)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _month(int m) => const [
        'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
        'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'
      ][m - 1];

  Future<void> _editGoal(BuildContext context, int goal) async {
    final store = StoreScope.read(context);
    final c = TextEditingController(text: '$goal');
    final v = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Books this year'),
        content: TextField(controller: c, keyboardType: TextInputType.number, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(d, int.tryParse(c.text.trim())),
              child: const Text('Save')),
        ],
      ),
    );
    if (v != null && v > 0) store.updateSettings((s) => s.yearGoal = v);
  }
}

class _Big extends StatelessWidget {
  const _Big(this.value, this.label);
  final String value, label;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: serif(34, weight: 450, color: s.ink, height: 1.1)),
      Text(label, style: sans(13, color: s.dim)),
    ]);
  }
}

class _GoalBar extends StatelessWidget {
  const _GoalBar({required this.done, required this.goal});
  final int done, goal;
  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    // One notch per book in the goal: a row of spines.
    final n = goal.clamp(1, 60);
    return SizedBox(
      height: 28,
      child: Row(children: [
        for (var i = 0; i < n; i++)
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: i < done ? s.ribbon : s.raised,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.stats});
  final ReadingStats stats;

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final year = stats.now.year;
    final jan1 = DateTime(year, 1, 1);
    final offset = jan1.weekday - 1; // Monday first
    final days = DateTime(year + 1, 1, 1).difference(jan1).inDays;
    final weeks = ((days + offset) / 7).ceil();
    const cell = 13.0, gap = 3.0;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        width: weeks * (cell + gap),
        height: 7 * (cell + gap),
        child: CustomPaint(
          painter: _HeatPainter(
            year: year,
            offset: offset,
            days: days,
            data: stats.chaptersByNight,
            today: stats.tonight,
            empty: s.raised,
            full: s.ribbon,
            cell: cell,
            gap: gap,
          ),
        ),
      ),
    );
  }
}

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.year,
    required this.offset,
    required this.days,
    required this.data,
    required this.today,
    required this.empty,
    required this.full,
    required this.cell,
    required this.gap,
  });
  final int year, offset, days;
  final Map<DateTime, int> data;
  final DateTime today;
  final Color empty, full;
  final double cell, gap;

  @override
  void paint(Canvas canvas, Size size) {
    for (var d = 0; d < days; d++) {
      final date = DateTime(year, 1, 1 + d);
      final i = d + offset;
      final x = (i ~/ 7) * (cell + gap);
      final y = (i % 7) * (cell + gap);
      final v = data[date] ?? 0;
      final future = date.isAfter(today);
      final color = v == 0
          ? (future ? empty.withValues(alpha: 0.4) : empty)
          : Color.lerp(full.withValues(alpha: 0.4), full, (v.clamp(1, 4) - 1) / 3)!;
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, y, cell, cell), const Radius.circular(3)),
          Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_HeatPainter o) => o.data != data || o.full != full;
}
