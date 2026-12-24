// The reading log, derived from ribbon moves. Nothing here is typed in.

import 'model.dart';

/// A reading "night" runs from 4 AM to 4 AM, so turning a page at 1 AM
/// counts for the evening you started, not the next day.
DateTime nightOf(DateTime t) {
  final shifted = t.toLocal().subtract(const Duration(hours: 4));
  return DateTime(shifted.year, shifted.month, shifted.day);
}

class ReadingStats {
  ReadingStats(Library lib, {DateTime? now}) : now = now ?? DateTime.now() {
    for (final e in lib.events) {
      if (e.chapters <= 0) continue;
      final n = nightOf(e.at);
      chaptersByNight[n] = (chaptersByNight[n] ?? 0) + e.chapters;
    }
    final y = this.now.year;
    finishedThisYear = lib.books
        .where((b) => b.isFinished && b.finishedAt?.year == y)
        .toList()
      ..sort((a, b) => a.finishedAt!.compareTo(b.finishedAt!));
    chaptersThisYear = chaptersByNight.entries
        .where((e) => e.key.year == y)
        .fold(0, (s, e) => s + e.value);
    nightsThisYear =
        chaptersByNight.keys.where((k) => k.year == y).length;
    final rated = lib.books.where((b) => b.rating != null).toList();
    averageRating = rated.isEmpty
        ? null
        : rated.fold<int>(0, (s, b) => s + b.rating!) / rated.length;
  }

  final DateTime now;
  final Map<DateTime, int> chaptersByNight = {};
  late final List<Book> finishedThisYear;
  late final int chaptersThisYear;
  late final int nightsThisYear;
  late final double? averageRating;

  DateTime get tonight => nightOf(now);

  /// The last 7 nights, oldest first: chapters read each night.
  List<MapEntry<DateTime, int>> week() => [
        for (var i = 6; i >= 0; i--)
          () {
            // Calendar days, not 24-hour steps, so a clock change can't
            // skip or repeat a day.
            final day = DateTime(tonight.year, tonight.month, tonight.day - i);
            return MapEntry(day, chaptersByNight[day] ?? 0);
          }()
      ];

  int get nightsThisWeek => week().where((e) => e.value > 0).length;

  /// Nights in a row with some reading, ending tonight or last night.
  /// Shown as a fact, never as a streak you can lose.
  int get currentRun {
    var d = tonight;
    if ((chaptersByNight[d] ?? 0) == 0) {
      d = DateTime(d.year, d.month, d.day - 1);
    }
    var run = 0;
    while ((chaptersByNight[d] ?? 0) > 0) {
      run++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return run;
  }

  int get longestRun {
    final days = chaptersByNight.keys.toList()..sort();
    var best = 0, run = 0;
    DateTime? prev;
    for (final d in days) {
      if (prev != null &&
          DateTime(prev.year, prev.month, prev.day + 1) == d) {
        run++;
      } else {
        run = 1;
      }
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }
}
