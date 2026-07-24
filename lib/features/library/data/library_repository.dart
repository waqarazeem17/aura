import 'package:on_audio_query/on_audio_query.dart';

class LibraryRepository {
  final OnAudioQuery _q = OnAudioQuery();

  /// Raw device songs (no filtering). Only tracks with a real duration and
  /// path are returned to avoid ringtones/notification blips showing as music.
  Future<List<SongModel>> querySongs() async {
    final songs = await _q.querySongs(
      sortType: SongSortType.TITLE,
      orderType: OrderType.ASC_OR_SMALLER,
      uriType: UriType.EXTERNAL,
    );
    return songs
        .where((s) => s.isMusic == true && (s.duration ?? 0) > 5000)
        .toList();
  }
}
