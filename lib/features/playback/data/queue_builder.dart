import 'package:on_audio_query/on_audio_query.dart';

import '../models/queue_item.dart';

/// Expands a song list into the actual play sequence, honoring per-song repeat
/// counts as sequential blocks: A(x2), B(x3) -> A, A, B, B, B.
///
/// [repeatCounts] maps songId -> count (absent = 1). Pass null for plain
/// library playback (every song once). Shuffle happens at the song level here
/// (before expansion) so repeat blocks stay glued together.
List<QueueItem> buildQueue(
  List<SongModel> songs, {
  Map<int, int>? repeatCounts,
  bool shuffle = false,
}) {
  final order = List<SongModel>.of(songs);
  if (shuffle) order.shuffle();

  final items = <QueueItem>[];
  for (final song in order) {
    final n = repeatCounts?[song.id] ?? 1;
    for (var i = 0; i < n; i++) {
      items.add(QueueItem(song, repeatIndex: i + 1, repeatTotal: n));
    }
  }
  return items;
}
