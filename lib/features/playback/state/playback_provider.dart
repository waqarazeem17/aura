import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../../../core/media/notification_art.dart';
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

  /// Id of the playlist the current queue was built from, if any — lets a
  /// manual reorder in that playlist's screen update the live queue too.
  String? _contextPlaylistId;
  String? get contextPlaylistId => _contextPlaylistId;

  /// Current theme accent — used to color the generated lock-screen art
  /// fallback for songs with no embedded artwork. Set by the app root.
  Color accentColor = const Color(0xFF1ED760);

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
    String? contextPlaylistId,
  }) async {
    _sourceSongs = songs;
    _repeatCounts = repeatCounts;
    _contextTitle = contextTitle;
    _contextPlaylistId = contextPlaylistId;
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
    // Tag id is unique per repeat instance so the media session keeps them apart.
    // Artwork resolution is synchronous (cached or placeholder), so building
    // the source list no longer waits on MediaStore per song.
    final sources = [
      for (final e in _queue.asMap().entries)
        _sourceFor(e.value, '${e.value.song.id}_${e.key}'),
    ];

    await _player.setAudioSources(
      sources,
      initialIndex: sources.isEmpty ? null : initialIndex,
      initialPosition: Duration.zero,
    );
    notifyListeners();
  }

  /// Flips shuffle by reordering the live player in place, so the current
  /// song keeps playing from the same position instead of restarting.
  Future<void> toggleShuffle() async {
    if (_sourceSongs.isEmpty) {
      _shuffle = !_shuffle;
      notifyListeners();
      return;
    }
    final current = currentItem;
    final target = buildQueue(_sourceSongs,
        repeatCounts: _repeatCounts, shuffle: !_shuffle);
    _shuffle = !_shuffle;
    if (_queue.isEmpty) {
      _queue = target;
      await _loadQueue();
      return;
    }
    // Match slots by song + repeat occurrence; buildQueue never changes which
    // (song, repeatIndex) pairs exist, only their order.
    await _reorderQueueTo(
      target,
      matchBy: (a, b) =>
          a.song.id == b.song.id &&
          a.repeatIndex == b.repeatIndex &&
          a.repeatTotal == b.repeatTotal,
    );
    // Keep the same logical song playing. _reorderQueueTo preserves the live
    // index; if something drifted, re-seek to the matching slot.
    if (current != null) {
      final live = currentItem;
      if (live == null ||
          live.song.id != current.song.id ||
          live.repeatIndex != current.repeatIndex) {
        final idx = _queue.indexWhere((q) =>
            q.song.id == current.song.id &&
            q.repeatIndex == current.repeatIndex);
        if (idx >= 0 && idx != _player.currentIndex) {
          await _player.seek(Duration.zero, index: idx);
        }
      }
    }
    notifyListeners();
  }

  /// Re-rolls the shuffle order: the currently playing song stays on top,
  /// everything else gets a fresh random order. Reorders the live player in
  /// place (via moveAudioSource) rather than reloading, so playback doesn't
  /// restart or glitch.
  Future<void> reshuffle() async {
    if (!_shuffle) return;
    final currentIdx = _player.currentIndex;
    if (currentIdx == null || _queue.isEmpty) return;

    final current = _queue[currentIdx];
    final rest = List<QueueItem>.of(_queue)..removeAt(currentIdx);
    rest.shuffle();
    await _reorderQueueTo([current, ...rest], matchBy: identical);
  }

  /// Re-syncs the live queue after [playlistId]'s song order changed by a
  /// manual drag — but only if that playlist is what's actually playing;
  /// editing a playlist that isn't live is a no-op here. Skipped while
  /// shuffled, since the live order is intentionally randomized then.
  /// [newOrder]/[repeatCounts] must describe the same songs as before, just
  /// reordered — this doesn't handle additions or removals.
  Future<void> syncQueueOrder(
    String playlistId,
    List<SongModel> newOrder,
    Map<int, int>? repeatCounts,
  ) async {
    if (_contextPlaylistId != playlistId || _shuffle) return;
    _sourceSongs = newOrder;
    _repeatCounts = repeatCounts;
    final target = buildQueue(newOrder, repeatCounts: repeatCounts, shuffle: false);
    // Matched by (song, occurrence) rather than identity — buildQueue makes
    // fresh QueueItem instances, but repeat counts are unchanged here, so the
    // same slots exist, just reordered.
    await _reorderQueueTo(target,
        matchBy: (a, b) => a.song.id == b.song.id && a.repeatIndex == b.repeatIndex);
  }

  /// Transforms the live queue into [target] order via a sequence of
  /// moveAudioSource calls — no reload, so playback position stays intact.
  /// [target] must be a reordering of the same slots as the current queue,
  /// matched pairwise by [matchBy]. Any slots not present in [target] (e.g.
  /// songs added on the fly) keep their relative order at the end.
  Future<void> _reorderQueueTo(
    List<QueueItem> target,
    {required bool Function(QueueItem a, QueueItem b) matchBy}
  ) async {
    final working = List<QueueItem>.of(_queue);
    for (var i = 0; i < target.length; i++) {
      final from = working.indexWhere((q) => matchBy(q, target[i]), i);
      if (from == -1) continue; // not a slot in the live queue
      if (from != i) {
        await _player.moveAudioSource(from, i);
        final item = working.removeAt(from);
        working.insert(i, item);
      }
    }
    _queue = working;
    _lastPlayedIndex = _player.currentIndex;
    notifyListeners();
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

  Future<void> pause() => _player.pause();

  Future<void> next() => _player.seekToNext();
  Future<void> previous() => _player.seekToPrevious();
  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> skipToQueueIndex(int index) async {
    await _player.seek(Duration.zero, index: index);
    await _player.play();
  }

  AudioSource _sourceFor(QueueItem item, String tagId) {
    final song = item.song;
    final uri = song.uri != null ? Uri.parse(song.uri!) : Uri.file(song.data);
    final artUri = NotificationArt.resolve(song, accentColor);
    return AudioSource.uri(
      uri,
      tag: MediaItem(
        id: tagId,
        title: song.title,
        artist: song.artist ?? 'Unknown artist',
        album: song.album,
        artUri: artUri,
      ),
    );
  }

  /// Append songs to the end of the queue. Starts a new queue if idle.
  Future<void> addToQueue(List<SongModel> songs) async {
    if (songs.isEmpty) return;
    if (_queue.isEmpty) {
      await playSongs(songs, contextTitle: 'Queue');
      return;
    }
    final items = [for (final s in songs) QueueItem(s)];
    final sources = [
      for (var i = 0; i < items.length; i++)
        _sourceFor(items[i], '${items[i].song.id}_add${_queue.length + i}'),
    ];
    _queue.addAll(items);
    _sourceSongs.addAll(songs);
    await _player.addAudioSources(sources);
    notifyListeners();
  }

  /// Insert songs directly after whatever is playing.
  Future<void> playNext(List<SongModel> songs) async {
    if (songs.isEmpty) return;
    if (_queue.isEmpty) {
      await playSongs(songs, contextTitle: 'Queue');
      return;
    }
    final at = (_player.currentIndex ?? -1) + 1;
    final items = [for (final s in songs) QueueItem(s)];
    final sources = [
      for (var i = 0; i < items.length; i++)
        _sourceFor(items[i],
            '${items[i].song.id}_next${DateTime.now().microsecondsSinceEpoch}$i'),
    ];
    _queue.insertAll(at, items);
    // Keep the source list in the same order so toggling shuffle later keeps
    // these songs in the queue instead of silently dropping them.
    final currentId = currentItem?.song.id;
    final sourceAt = currentId == null
        ? -1
        : _sourceSongs.indexWhere((s) => s.id == currentId);
    if (sourceAt >= 0) {
      _sourceSongs.insertAll(sourceAt + 1, songs);
    } else {
      _sourceSongs.addAll(songs);
    }
    await _player.insertAudioSources(at, sources);
    _lastPlayedIndex = _player.currentIndex;
    notifyListeners();
  }

  /// Drop any queued entries for these songs (used after their files are gone).
  Future<void> dropSongs(Set<int> songIds) async {
    for (var i = _queue.length - 1; i >= 0; i--) {
      if (songIds.contains(_queue[i].song.id)) {
        _queue.removeAt(i);
        await _player.removeAudioSourceAt(i);
      }
    }
    _sourceSongs.removeWhere((s) => songIds.contains(s.id));
    _lastPlayedIndex = _player.currentIndex;
    notifyListeners();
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
    final removed = _queue.removeAt(index);
    if (!_queue.any((q) => q.song.id == removed.song.id)) {
      _sourceSongs.removeWhere((s) => s.id == removed.song.id);
    }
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
