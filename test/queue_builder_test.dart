import 'package:flutter_test/flutter_test.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:aura/features/playback/data/queue_builder.dart';

SongModel _song(int id, String title) => SongModel({
      '_id': id,
      'title': title,
      '_data': '/music/$title.mp3',
      '_display_name': '$title.mp3',
      '_display_name_wo_ext': title,
      'is_music': true,
      'duration': 180000,
      'artist': 'Artist',
      'album': 'Album',
    });

void main() {
  final a = _song(1, 'A');
  final b = _song(2, 'B');
  final c = _song(3, 'C');

  test('expands per-song repeat counts into sequential blocks', () {
    final queue = buildQueue([a, b, c], repeatCounts: {1: 2, 2: 3, 3: 1});
    expect(queue.map((q) => q.song.title).toList(),
        ['A', 'A', 'B', 'B', 'B', 'C']);
    // repeatIndex/Total metadata is correct within each block.
    expect(queue[1].repeatIndex, 2);
    expect(queue[1].repeatTotal, 2);
    expect(queue[4].repeatIndex, 3);
  });

  test('absent count defaults to one (plain library playback)', () {
    final queue = buildQueue([a, b, c]);
    expect(queue.length, 3);
    expect(queue.every((q) => q.repeatTotal == 1), isTrue);
  });

  test('shuffle keeps each song\'s repeat block intact', () {
    final queue =
        buildQueue([a, b, c], repeatCounts: {1: 2, 2: 2, 3: 2}, shuffle: true);
    // Every song appears exactly twice, back-to-back.
    for (final song in [a, b, c]) {
      final positions = <int>[];
      for (var i = 0; i < queue.length; i++) {
        if (queue[i].song.id == song.id) positions.add(i);
      }
      expect(positions.length, 2);
      expect(positions[1] - positions[0], 1, reason: 'block must be adjacent');
    }
  });
}
