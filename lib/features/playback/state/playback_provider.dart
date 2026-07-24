import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../data/queue_builder.dart';
import '../models/queue_item.dart';

enum AuraRepeatMode { off, all, one }

class PlaybackProvider extends ChangeNotifier {
  PlaybackProvider() {
    _player.currentIndexStream.listen((_) {
      _reportPlay();
      notifyListeners();
    });
    _player.playerStateStream.listen((_) => notifyListeners());
  }

  final AudioPlayer _player = AudioPlayer();

  /// Set by the app root so listens can be recorded without this provider
  /// having to know about the stats layer.
  void Function(int songId)? onSongStarted;

  int? _lastPlayedIndex;

  void _reportPlay() {
    // currentIndexStream also fires when the queue is (re)loaded, so key on the
    // queue position: a genuine advance moves it, a reload does not. Repeats
    // occupy distinct positions, so they still each count.
    final index = _player.currentIndex;
    final id = currentSong?.id;
    if (id == null || index == null || index == _lastPlayedIndex) return;
    _lastPlayedIndex = index;
    onSongStarted?.call(id);
  }

  List<QueueItem> _queue = [];
  List<SongModel> _sourceSongs = [];
  Map<int, int>? _repeatCounts;
  bool _shuffle = false;
  AuraRepeatMode _repeatMode = AuraRepeatMode.off;
  String _contextTitle = '';

  AudioPlayer get player => _player;
  List<QueueItem> get queue => _queue;
  bool get shuffle => _shuffle;
  AuraRepeatMode get repeatMode => _repeatMode;
  String get contextTitle => _contextTitle;
  bool get isPlaying => _player.playing;
  bool get hasQueue => _queue.isNotEmpty;

  int? get currentIndex => _player.currentIndex;

  QueueItem? get currentItem {
    final i = _player.currentIndex;
    if (i == null || i < 0 || i >= _queue.length) return null;
    return _queue[i];
  }

  SongModel? get currentSong => currentItem?.song;

  /// Start playback of [songs]. [repeatCounts] enables custom per-song repeats
  /// (playlist mode); pass null for plain library playback. [startIndex] is the
  /// index into [songs] to begin at (used for "tap song N in a list").
  Future<void> playSongs(
    List<SongModel> songs, {
    int startIndex = 0,
    Map<int, int>? repeatCounts,
    String contextTitle = '',
  }) async {
    _sourceSongs = songs;
    _repeatCounts = repeatCounts;
    _contextTitle = contextTitle;
    // Tapping a specific song shouldn't shuffle; explicit shuffle re-enables it.
    _shuffle = false;

    _queue = buildQueue(songs, repeatCounts: repeatCounts, shuffle: false);
    await _loadQueue(initialIndex: _queueIndexForSong(startIndex));
    await _player.play();
  }

  int _queueIndexForSong(int songIndex) {
    if (songIndex <= 0) return 0;
    // With sequential-block expansion, find the first queue item whose song is
    // the requested song in source order.
    if (songIndex >= _sourceSongs.length) return 0;
    final targetId = _sourceSongs[songIndex].id;
    final idx = _queue.indexWhere((q) => q.song.id == targetId);
    return idx < 0 ? 0 : idx;
  }

  Future<void> _loadQueue({int initialIndex = 0}) async {
    final sources = _queue.asMap().entries.map((e) {
      final item = e.value;
      final uri = item.song.uri != null
          ? Uri.parse(item.song.uri!)
          : Uri.file(item.song.data);
      final albumId = item.song.albumId;
      return AudioSource.uri(
        uri,
        tag: MediaItem(
          // Unique per repeat instance so the media session treats them apart.
          id: '${item.song.id}_${e.key}',
          title: item.song.title,
          artist: item.song.artist ?? 'Unknown artist',
          album: item.song.album,
          // Album art for the notification / lock screen. MediaStore exposes it
          // at this content URI; audio_service loads it via the ContentResolver.
          artUri: albumId != null
              ? Uri.parse(
                  'content://media/external/audio/albumart/$albumId')
              : null,
        ),
      );
    }).toList();

    await _player.setAudioSources(
      sources,
      initialIndex: sources.isEmpty ? null : initialIndex,
      initialPosition: Duration.zero,
    );
    notifyListeners();
  }

  Future<void> toggleShuffle() async {
    _shuffle = !_shuffle;
    final keepId = currentSong?.id;
    _queue = buildQueue(_sourceSongs,
        repeatCounts: _repeatCounts, shuffle: _shuffle);
    var idx = 0;
    if (keepId != null) {
      final found = _queue.indexWhere((q) => q.song.id == keepId);
      if (found >= 0) idx = found;
    }
    await _loadQueue(initialIndex: idx);
    if (isPlaying) await _player.play();
  }

  Future<void> cycleRepeat() async {
    _repeatMode = AuraRepeatMode.values[(_repeatMode.index + 1) % 3];
    await _player.setLoopMode(switch (_repeatMode) {
      AuraRepeatMode.off => LoopMode.off,
      AuraRepeatMode.all => LoopMode.all,
      AuraRepeatMode.one => LoopMode.one,
    });
    notifyListeners();
  }

  Future<void> togglePlayPause() =>
      _player.playing ? _player.pause() : _player.play();

  Future<void> next() => _player.seekToNext();
  Future<void> previous() => _player.seekToPrevious();
  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> skipToQueueIndex(int index) async {
    await _player.seek(Duration.zero, index: index);
    await _player.play();
  }

  /// Move a queued item. [newIndex] is already adjusted for the removal
  /// (ReorderableListView convention handled by the caller).
  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    final item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);
    await _player.moveAudioSource(oldIndex, newIndex);
    _lastPlayedIndex = _player.currentIndex; // a shuffle isn't a new play
    notifyListeners();
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _queue.removeAt(index);
    await _player.removeAudioSourceAt(index);
    _lastPlayedIndex = _player.currentIndex; // reindex isn't a new play
    notifyListeners();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }
}
