import 'package:flutter/foundation.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../../../core/permissions/permission_service.dart';
import '../../settings/data/settings_repository.dart';
import '../data/library_repository.dart';
import '../models/song_sort.dart';

enum LibraryStatus { initial, loading, denied, ready }

/// Folder path helper: directory portion of a file path.
String folderOf(String filePath) {
  final i = filePath.replaceAll('\\', '/').lastIndexOf('/');
  return i <= 0 ? filePath : filePath.substring(0, i);
}

class LibraryProvider extends ChangeNotifier {
  LibraryProvider(this._repo, this._permissions, this._settings)
      : _sort = _settings.songSort,
        _ascending = _settings.sortAscending;

  final LibraryRepository _repo;
  final PermissionService _permissions;
  final SettingsRepository _settings;

  LibraryStatus status = LibraryStatus.initial;
  List<SongModel> _all = [];
  List<SongModel> _songs = [];

  SongSort _sort;
  bool _ascending;

  SongSort get sort => _sort;
  bool get sortAscending => _ascending;

  List<SongModel> get songs => _songs;

  Future<void> setSort(SongSort sort, {required bool ascending}) async {
    _sort = sort;
    _ascending = ascending;
    await _settings.saveSort(sort, ascending);
    _applyFilter();
    notifyListeners();
  }

  Future<void> init() async {
    status = LibraryStatus.loading;
    notifyListeners();
    final granted = await _permissions.hasAudioPermission();
    if (!granted) {
      status = LibraryStatus.denied;
      notifyListeners();
      return;
    }
    await scan();
  }

  Future<bool> requestPermissionAndScan() async {
    final granted = await _permissions.requestAudioPermission();
    if (!granted) {
      status = LibraryStatus.denied;
      notifyListeners();
      return false;
    }
    // Non-blocking: lock-screen controls need this, but playback works without.
    await _permissions.requestNotificationPermission();
    await scan();
    return true;
  }

  Future<void> scan() async {
    status = LibraryStatus.loading;
    notifyListeners();
    _all = await _repo.querySongs();
    _applyFilter();
    status = LibraryStatus.ready;
    notifyListeners();
  }

  /// Re-run the hidden-folder filter over the cached songs (no re-query).
  void reapplyHiddenFilter() {
    _applyFilter();
    notifyListeners();
  }

  /// Re-read sort preferences from storage (e.g. after a backup restore).
  void reloadPreferences() {
    _sort = _settings.songSort;
    _ascending = _settings.sortAscending;
    _applyFilter();
    notifyListeners();
  }

  void _applyFilter() {
    final hidden = _settings.hiddenFolders
        .map((p) => p.replaceAll('\\', '/'))
        .toList();
    final visible = _all.where((s) {
      final path = (s.data).replaceAll('\\', '/');
      return !hidden.any((h) => path == h || path.startsWith('$h/'));
    }).toList();
    _songs = sortSongs(visible, sort: _sort, ascending: _ascending);
  }

  /// Removes songs from the in-memory library after their files are deleted,
  /// so the list updates without a full MediaStore rescan.
  void forgetSongs(Set<int> ids) {
    _all.removeWhere((s) => ids.contains(s.id));
    _applyFilter();
    notifyListeners();
  }

  SongModel? songById(int id) {
    for (final s in _songs) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// All distinct folders present in the (filtered) library, sorted.
  List<String> get folders {
    final set = <String>{for (final s in _songs) folderOf(s.data)};
    final list = set.toList()..sort();
    return list;
  }

  /// All folders across the full (unfiltered) library — for the hide picker.
  List<String> get allFolders {
    final set = <String>{for (final s in _all) folderOf(s.data)};
    final list = set.toList()..sort();
    return list;
  }

  List<SongModel> songsInFolder(String folder) =>
      _songs.where((s) => folderOf(s.data) == folder).toList();

  /// Albums grouped from filtered songs: albumId -> (name, songs).
  Map<int, List<SongModel>> get albumsById {
    final map = <int, List<SongModel>>{};
    for (final s in _songs) {
      final id = s.albumId ?? -1;
      map.putIfAbsent(id, () => []).add(s);
    }
    return map;
  }

  Map<String, List<SongModel>> get artists {
    final map = <String, List<SongModel>>{};
    for (final s in _songs) {
      final name = s.artist ?? 'Unknown artist';
      map.putIfAbsent(name, () => []).add(s);
    }
    return map;
  }

  List<SongModel> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return _songs.where((s) {
      return s.title.toLowerCase().contains(q) ||
          (s.artist ?? '').toLowerCase().contains(q) ||
          (s.album ?? '').toLowerCase().contains(q);
    }).toList();
  }
}
