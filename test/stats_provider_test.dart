import 'package:aura/features/insights/state/stats_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.now();
  PlayEvent ago(int songId, {int days = 0, int hours = 0}) => PlayEvent(
      songId, now.subtract(Duration(days: days, hours: hours)));

  test('encode/decode round-trips', () {
    final e = PlayEvent(42, DateTime.fromMillisecondsSinceEpoch(1700000000000));
    final back = PlayEvent.decode(e.encode())!;
    expect(back.songId, 42);
    expect(back.at, e.at);
    expect(PlayEvent.decode('garbage'), isNull);
  });

  test('topSongIds ranks by play count', () {
    final stats = StatsProvider.withEvents([
      ago(1), ago(1), ago(1),
      ago(2), ago(2),
      ago(3),
    ]);
    final top = stats.topSongIds(limit: 2);
    expect(top.map((e) => e.key), [1, 2]);
    expect(top.first.value, 3);
  });

  test('recentSongIds is newest-first and de-duplicated', () {
    final stats = StatsProvider.withEvents([
      ago(1, days: 3),
      ago(2, days: 2),
      ago(1, days: 1), // song 1 again, more recently
    ]);
    expect(stats.recentSongIds(), [1, 2]);
  });

  test('dailyCounts buckets by day, oldest first, ignoring older events', () {
    final stats = StatsProvider.withEvents([
      ago(1), ago(2), // today
      ago(3, days: 1), // yesterday
      ago(4, days: 30), // outside the window
    ]);
    final week = stats.dailyCounts();
    expect(week.length, 7);
    expect(week.last, 2, reason: 'today is the final bucket');
    expect(week[5], 1, reason: 'yesterday is second-to-last');
    expect(week.reduce((a, b) => a + b), 3, reason: '30-day-old play excluded');
  });

  test('byTimeOfDay splits into four six-hour buckets', () {
    final stats = StatsProvider.withEvents([
      PlayEvent(1, DateTime(2026, 1, 1, 2)), // night
      PlayEvent(2, DateTime(2026, 1, 1, 9)), // morning
      PlayEvent(3, DateTime(2026, 1, 1, 13)), // afternoon
      PlayEvent(4, DateTime(2026, 1, 1, 21)), // evening
    ]);
    expect(stats.byTimeOfDay(), [1, 1, 1, 1]);
  });

  test('streak counts consecutive days back from today, else zero', () {
    expect(StatsProvider.withEvents([ago(1), ago(2, days: 1)]).streakDays, 2);
    expect(StatsProvider.withEvents([ago(1, days: 1)]).streakDays, 0,
        reason: 'no play today breaks the streak');
    expect(StatsProvider.withEvents([]).streakDays, 0);
  });
}
