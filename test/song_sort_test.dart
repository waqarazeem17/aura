import 'package:aura/features/library/models/song_sort.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:on_audio_query/on_audio_query.dart';

SongModel song({
  required int id,
  required String title,
  String? artist,
  int? dateModified,
  int? duration,
}) =>
    SongModel({
      '_id': id,
      'title': title,
      'artist': artist,
      'date_modified': dateModified,
      'duration': duration,
      '_data': '/music/$title.mp3',
      'is_music': true,
    });

void main() {
  final a = song(id: 1, title: 'banana', artist: 'Zoe', dateModified: 300, duration: 100);
  final b = song(id: 2, title: 'Apple', artist: 'alice', dateModified: 100, duration: 300);
  final c = song(id: 3, title: 'cherry', artist: 'Mike', dateModified: 200, duration: 200);
  final songs = [a, b, c];

  List<String> titles(List<SongModel> l) => l.map((s) => s.title).toList();

  test('sorts by title case-insensitively', () {
    expect(
      titles(sortSongs(songs, sort: SongSort.title, ascending: true)),
      ['Apple', 'banana', 'cherry'],
    );
  });

  test('descending reverses the order', () {
    expect(
      titles(sortSongs(songs, sort: SongSort.title, ascending: false)),
      ['cherry', 'banana', 'Apple'],
    );
  });

  test('sorts by artist case-insensitively', () {
    expect(
      titles(sortSongs(songs, sort: SongSort.artist, ascending: true)),
      ['Apple', 'cherry', 'banana'], // alice, Mike, Zoe
    );
  });

  test('sorts by date modified', () {
    expect(
      titles(sortSongs(songs, sort: SongSort.dateModified, ascending: true)),
      ['Apple', 'cherry', 'banana'], // 100, 200, 300
    );
  });

  test('sorts by duration', () {
    expect(
      titles(sortSongs(songs, sort: SongSort.duration, ascending: true)),
      ['banana', 'cherry', 'Apple'], // 100, 200, 300
    );
  });

  test('does not mutate the input list', () {
    final original = titles(songs);
    sortSongs(songs, sort: SongSort.title, ascending: true);
    expect(titles(songs), original);
  });
}
