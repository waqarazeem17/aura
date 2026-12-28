import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path_provider/path_provider.dart';

/// Resolves a `file://` artwork URI for the media notification / lock screen.
///
/// A bare `content://media/external/audio/albumart/...` URI (what MediaStore
/// hands back regardless of whether a song actually has embedded art) renders
/// as blank/transparent on the lock screen when there's no real art — so we
/// hand the system a file we know exists: the song's cached artwork if we
/// already wrote it, otherwise a generated accent tile.
///
/// [prepare] runs once before the UI starts and warms the cache directory plus
/// the placeholder tile, which lets [resolve] stay synchronous. Loading a
/// queue of songs used to await MediaStore for every row, delaying playback
/// by seconds on large queues; now missing covers warm up in the background
/// and show the placeholder immediately.
class NotificationArt {
  static final _query = OnAudioQuery();
  static final Map<int, Uri> _songCache = {};
  static final Set<int> _artInFlight = {};

  static String? _artDirPath;
  static Uri? _placeholderUri;
  static int? _placeholderColorValue;

  /// Warms the cache directory and writes the placeholder tile for [accent].
  /// Safe to call more than once; cheap when the colour matches.
  static Future<void> prepare(Color accent) async {
    final colorValue = accent.toARGB32();
    try {
      final String? dirPath =
          _artDirPath ?? (await _ensureArtDir())?.path;
      if (dirPath == null) return;
      if (_placeholderUri != null && _placeholderColorValue == colorValue) {
        return;
      }
      final file = File('$dirPath/placeholder_${colorValue.toRadixString(16)}.png');
      if (!file.existsSync()) {
        await file.writeAsBytes(await _drawPlaceholder(accent));
      }
      _placeholderUri = Uri.file(file.path);
      _placeholderColorValue = colorValue;
    } catch (_) {
      // No cache dir (or canvas unavailable in tests): art falls back to null.
    }
  }

  static Future<Directory?> _ensureArtDir() async {
    if (_artDirPath != null) return Directory(_artDirPath!);
    try {
      final dir = await getTemporaryDirectory();
      final artDir = Directory('${dir.path}/aura_art');
      if (!artDir.existsSync()) artDir.createSync(recursive: true);
      _artDirPath = artDir.path;
      return artDir;
    } catch (_) {
      return null;
    }
  }

  /// Synchronous lookup for the MediaItem tag. Never blocks playback: a cover
  /// that is not cached yet is fetched in the background and starts showing on
  /// the next time this song is queued.
  static Uri? resolve(SongModel song, Color accent) {
    final cached = _songCache[song.id];
    if (cached != null) return cached;

    final dirPath = _artDirPath;
    if (dirPath != null) {
      final file = File('$dirPath/${song.id}.png');
      if (file.existsSync()) {
        final uri = Uri.file(file.path);
        _songCache[song.id] = uri;
        return uri;
      }
      _warmArt(song, file);
    }

    _ensurePlaceholder(accent);
    return _placeholderUri;
  }

  /// Kicks off a best-effort MediaStore fetch for a song's real cover.
  static void _warmArt(SongModel song, File target) {
    if (!_artInFlight.add(song.id)) return;
    Future(() async {
      try {
        final bytes = await _query
            .queryArtwork(song.id, ArtworkType.AUDIO, size: 512, quality: 90)
            .timeout(const Duration(seconds: 3));
        if (bytes != null && bytes.isNotEmpty) {
          try {
            target.writeAsBytesSync(bytes);
            _songCache[song.id] = Uri.file(target.path);
          } catch (_) {
            // Cache write failed; keep using the placeholder.
          }
        }
      } catch (_) {
        // No artwork or MediaStore unavailable.
      } finally {
        _artInFlight.remove(song.id);
      }
    });
  }

  /// When the accent changes at runtime, build the new placeholder in the
  /// background so the next queue picks it up.
  static void _ensurePlaceholder(Color accent) {
    final colorValue = accent.toARGB32();
    if (_placeholderUri != null && _placeholderColorValue == colorValue) return;
    Future(() => prepare(accent));
  }

  /// A gradient tile with a soft ring — pure Canvas drawing, no font
  /// dependency, so it renders reliably this early in the app lifecycle.
  static Future<Uint8List> _drawPlaceholder(Color accent) async {
    const size = 512.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final darker = Color.lerp(accent, const Color(0xFF000000), 0.35)!;

    final gradient = ui.Gradient.linear(
      const Offset(0, 0),
      const Offset(size, size),
      [accent, darker],
    );
    canvas.drawRect(
        const Rect.fromLTWH(0, 0, size, size), Paint()..shader = gradient);

    const center = Offset(size / 2, size / 2);
    canvas.drawCircle(
      center,
      size * 0.28,
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * 0.03,
    );
    canvas.drawCircle(
        center, size * 0.06, Paint()..color = const Color(0x59FFFFFF));

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }
}
