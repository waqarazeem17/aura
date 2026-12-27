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
/// check for real bytes first and always hand the system a file we know
/// exists: the song's real artwork if present, otherwise a generated
/// accent-colored tile.
///
/// ponytail: cached files are never purged; the OS cache dir gets cleared
/// under storage pressure, so add an LRU sweep if that's not enough for very
/// large libraries.
class NotificationArt {
  static final _query = OnAudioQuery();
  static final Map<int, Uri> _songCache = {};
  static String? _placeholderPath;
  static int? _placeholderColorValue;

  static Future<Uri> resolve(SongModel song, Color accent) async {
    final cached = _songCache[song.id];
    if (cached != null) return cached;

    final artDir = await _artDir();
    final file = File('${artDir.path}/${song.id}.png');
    if (await file.exists()) {
      final uri = Uri.file(file.path);
      _songCache[song.id] = uri;
      return uri;
    }

    Uint8List? bytes;
    try {
      bytes = await _query
          .queryArtwork(song.id, ArtworkType.AUDIO, size: 512, quality: 90)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      bytes = null;
    }

    Uri uri;
    if (bytes != null && bytes.isNotEmpty) {
      await file.writeAsBytes(bytes);
      uri = Uri.file(file.path);
    } else {
      uri = await _placeholder(accent, artDir.path);
    }
    _songCache[song.id] = uri;
    return uri;
  }

  static Future<Directory> _artDir() async {
    final dir = await getTemporaryDirectory();
    final artDir = Directory('${dir.path}/aura_art');
    if (!await artDir.exists()) await artDir.create(recursive: true);
    return artDir;
  }

  static Future<Uri> _placeholder(Color accent, String dirPath) async {
    final colorValue = accent.toARGB32();
    if (_placeholderPath != null && _placeholderColorValue == colorValue) {
      return Uri.file(_placeholderPath!);
    }
    final file =
        File('$dirPath/placeholder_${colorValue.toRadixString(16)}.png');
    if (!await file.exists()) {
      await file.writeAsBytes(await _drawPlaceholder(accent));
    }
    _placeholderPath = file.path;
    _placeholderColorValue = colorValue;
    return Uri.file(file.path);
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
