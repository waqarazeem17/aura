import 'package:flutter/foundation.dart';

import '../../../core/storage/hive_boxes.dart';

/// One recorded listen: which song, and when.
class PlayEvent {
  const PlayEvent(this.songId, this.at);
  final int songId;
  final DateTime at;

  String encode() => '$songId|${at.millisecondsSinceEpoch}';

  static PlayEvent? decode(String raw) {
    final parts = raw.split('|');
    if (parts.length != 2) return null;
    final id = int.tryParse(parts[0]);
    final ms = int.tryParse(parts[1]);
    if (id == null || ms == null) return null;
    return PlayEvent(id, DateTime.fromMillisecondsSinceEpoch(ms));
  }
}

/// Listening history, stored as encoded strings so it needs no Hive adapter.
/// Everything on the Insights screen is derived from this one list.
class StatsProvider extends ChangeNotifier {
  StatsProvider() {
    _load();
  }

  /// Builds from an in-memory list, skipping Hive — used by tests.
  StatsProvider.withEvents(List<PlayEvent> events) : _events = events;

  // ponytail: keep the last N listens only; plenty for stats, bounded storage.
  static const _maxEvents = 3000;

  List<PlayEvent> _events = [];
  List<PlayEvent> get events => _events;

  /// Re-read from storage (e.g. after a backup restore).
  void reload() {
    _load();
    notifyListeners();
  }

  void _load() {
    _events = HiveBoxes.playHistoryBox.values
        .map(PlayEvent.decode)
        .whereType<PlayEvent>()
        .toList()
      ..sort((a, b) => a.at.compareTo(b.at));
  }

  Future<void> record(int songId) async {
    final event = PlayEvent(songId, DateTime.now());
    final box = HiveBoxes.playHistoryBox;
    await box.add(event.encode());
    if (box.length > _maxEvents) {
      final excess = box.length - _maxEvents;
      await box.deleteAll(box.keys.take(excess).toList());
    }
    _events.add(event);
    if (_events.length > _maxEvents) {
      _events = _events.sublist(_events.length - _maxEvents);
    }
    notifyListeners();
  }

  Future<void> clear() async {
    await HiveBoxes.playHistoryBox.clear();
    _events = [];
    notifyListeners();
  }

  bool get isEmpty => _events.isEmpty;
  int get totalPlays => _events.length;

  /// Song ids by play count, most played first.
  List<MapEntry<int, int>> topSongIds({int limit = 5}) {
    final counts = <int, int>{};
    for (final e in _events) {
      counts[e.songId] = (counts[e.songId] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(limit).toList();
  }

  /// Most recently played song ids, de-duplicated, newest first.
  List<int> recentSongIds({int limit = 10}) {
    final seen = <int>{};
    final out = <int>[];
    for (var i = _events.length - 1; i >= 0 && out.length < limit; i--) {
      final id = _events[i].songId;
      if (seen.add(id)) out.add(id);
    }
    return out;
  }

  /// Play counts for the last [days] days, oldest bucket first.
  List<int> dailyCounts({int days = 7}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final buckets = List<int>.filled(days, 0);
    for (final e in _events) {
      final day = DateTime(e.at.year, e.at.month, e.at.day);
      final diff = today.difference(day).inDays;
      if (diff >= 0 && diff < days) buckets[days - 1 - diff]++;
    }
    return buckets;
  }

  /// Plays bucketed into 4 six-hour parts of the day (night → evening).
  List<int> byTimeOfDay() {
    final buckets = List<int>.filled(4, 0);
    for (final e in _events) {
      buckets[e.at.hour ~/ 6]++;
    }
    return buckets;
  }

  /// Consecutive days ending today that have at least one play.
  int get streakDays {
    if (_events.isEmpty) return 0;
    final days = _events
        .map((e) => DateTime(e.at.year, e.at.month, e.at.day))
        .toSet();
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!days.contains(cursor)) return 0;
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}
