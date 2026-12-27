import 'package:flutter/foundation.dart';

import '../data/playlist_repository.dart';
import '../models/playlist.dart';

class PlaylistsProvider extends ChangeNotifier {
  PlaylistsProvider(this._repo) {
    _playlists = _repo.all();
  }

  final PlaylistRepository _repo;
  List<Playlist> _playlists = [];

  List<Playlist> get playlists => _playlists;

  /// Re-read from storage (e.g. after a backup restore).
  void reload() => _refresh();

  void _refresh() {
    _playlists = _repo.all();
    notifyListeners();
  }

  Future<Playlist> create(String name) async {
    final p = await _repo.create(name);
    _refresh();
    return p;
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    _refresh();
  }

  Future<void> rename(Playlist playlist, String name) async {
    playlist.name = name;
    await _repo.save(playlist);
    _refresh();
  }

  Future<void> addSong(Playlist playlist, int songId) async {
    if (!playlist.songIds.contains(songId)) {
      playlist.songIds.add(songId);
      await _repo.save(playlist);
      _refresh();
    }
  }

  Future<void> removeSong(Playlist playlist, int songId) async {
    playlist.songIds.remove(songId);
    playlist.repeatCounts.remove(songId);
    await _repo.save(playlist);
    _refresh();
  }

  Future<void> reorder(Playlist playlist, int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final id = playlist.songIds.removeAt(oldIndex);
    playlist.songIds.insert(newIndex, id);
    await _repo.save(playlist);
    _refresh();
  }

  Future<void> setRepeatCount(Playlist playlist, int songId, int count) async {
    if (count <= 1) {
      playlist.repeatCounts.remove(songId);
    } else {
      playlist.repeatCounts[songId] = count;
    }
    await _repo.save(playlist);
    _refresh();
  }
}
