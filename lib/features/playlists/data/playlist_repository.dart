import 'package:uuid/uuid.dart';

import '../../../core/storage/hive_boxes.dart';
import '../models/playlist.dart';

class PlaylistRepository {
  static const _uuid = Uuid();

  List<Playlist> all() => HiveBoxes.playlistBox.values.toList();

  Future<Playlist> create(String name) async {
    final playlist = Playlist(id: _uuid.v4(), name: name);
    await HiveBoxes.playlistBox.put(playlist.id, playlist);
    return playlist;
  }

  Future<void> delete(String id) => HiveBoxes.playlistBox.delete(id);

  Future<void> save(Playlist playlist) =>
      HiveBoxes.playlistBox.put(playlist.id, playlist);
}
