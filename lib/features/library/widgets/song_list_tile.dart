import 'dart:collection';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';

/// Artwork bytes cached per (song, size). MediaStore lookups are re-run on every
/// widget build otherwise, which made every cover flash its placeholder each
/// time playback state changed. Songs with no art cache a null so we stop asking.
class _ArtCache {
  static final _query = OnAudioQuery();
  static final LinkedHashMap<String, Uint8List?> _done = LinkedHashMap();
  static final Map<String, Future<Uint8List?>> _inflight = {};

  // ponytail: fixed-size LRU; raise if big libraries start re-fetching often.
  static const _max = 300;

  static String keyFor(int id, ArtworkType type, int size) =>
      '$id@$size@${type.index}';

  static bool isResolved(String key) => _done.containsKey(key);
  static Uint8List? resolved(String key) => _done[key];

  static Future<Uint8List?> load(
      String key, int id, ArtworkType type, int size) {
    return _inflight.putIfAbsent(key, () async {
      Uint8List? bytes;
      try {
        bytes = await _query.queryArtwork(id, type, size: size, quality: 100);
      } catch (_) {
        bytes = null;
      }
      _done[key] = (bytes != null && bytes.isNotEmpty) ? bytes : null;
      if (_done.length > _max) _done.remove(_done.keys.first);
      _inflight.remove(key);
      return _done[key];
    });
  }
}

class SongArtwork extends StatelessWidget {
  const SongArtwork({
    super.key,
    required this.id,
    this.size = 48,
    this.radius = 8,
    this.type = ArtworkType.AUDIO,
    this.heroTag,
  });

  final int id;
  final double size;
  final double radius;
  final ArtworkType type;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    // Ask MediaStore for more pixels than we show, so large art stays sharp.
    final request = size <= 120 ? 256 : 1024;
    final key = _ArtCache.keyFor(id, type, request);

    Widget art;
    if (_ArtCache.isResolved(key)) {
      // Synchronous path — no FutureBuilder, so rebuilds never flash.
      art = _build(context, _ArtCache.resolved(key));
    } else {
      art = FutureBuilder<Uint8List?>(
        future: _ArtCache.load(key, id, type, request),
        builder: (context, snapshot) => _build(context, snapshot.data),
      );
    }

    if (heroTag != null) art = Hero(tag: heroTag!, child: art);
    return art;
  }

  Widget _build(BuildContext context, Uint8List? bytes) {
    if (bytes == null) return _placeholder(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        cacheWidth: (size * dpr).round(),
      ),
    );
  }

  Widget _placeholder(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.surfaceContainerHighest, scheme.surfaceContainer],
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(Icons.music_note,
          color: scheme.onSurfaceVariant, size: size * 0.42),
    );
  }
}

class SongListTile extends StatelessWidget {
  const SongListTile({
    super.key,
    required this.song,
    required this.onTap,
    this.trailing,
    this.selected = false,
  });

  final SongModel song;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      leading: SongArtwork(id: song.id),
      title: Text(
        song.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color: selected ? scheme.primary : null,
        ),
      ),
      subtitle: Text(
        song.artist ?? 'Unknown artist',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: trailing,
    );
  }
}
