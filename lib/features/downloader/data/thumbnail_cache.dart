import 'dart:async';
import 'dart:io';

import 'ytdlp.dart';

/// Keeps downloaded thumbnails on disk so the library still shows covers
/// offline. Network images are only a fallback while the local copy warms up.
class ThumbnailCache {
  static String? _dirPath;
  static final Map<String, Future<void>> _inFlight = {};
  static final List<({String url, String id, Completer<void> done})> _queue = [];
  static int _active = 0;
  static const _maxParallel = 2;

  static Future<void> init() async {
    try {
      final dir = await dataDir();
      if (dir.isEmpty) return;
      final path = '$dir/thumbs';
      final directory = Directory(path);
      if (!directory.existsSync()) directory.createSync(recursive: true);
      _dirPath = path;
    } catch (_) {
      // Caching is best-effort; downloads still work without it.
    }
  }

  static String? _fileFor(String id) {
    final dir = _dirPath;
    if (dir == null) return null;
    final safe = id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return '$dir/$safe.jpg';
  }

  /// Local cached thumbnail path if it is already on disk.
  static String? cachedPath(String? url, String id) {
    if (url == null || url.isEmpty) return null;
    final path = _fileFor(id);
    if (path == null) return null;
    return File(path).existsSync() ? path : null;
  }

  /// Downloads and stores the thumbnail if it isn't cached yet. Completes when
  /// the cache entry is ready (or the attempt failed); never throws.
  static Future<void> warm(String? url, String id) {
    if (url == null || url.isEmpty) return Future.value();
    final path = _fileFor(id);
    if (path == null) return Future.value();
    if (File(path).existsSync()) return Future.value();
    return _inFlight.putIfAbsent(id, () {
      final done = Completer<void>();
      _queue.add((url: url, id: id, done: done));
      _drain();
      return done.future;
    });
  }

  static void _drain() {
    while (_active < _maxParallel && _queue.isNotEmpty) {
      final task = _queue.removeAt(0);
      _active++;
      unawaited(_download(task.url, task.id).whenComplete(() {
        _active--;
        _inFlight.remove(task.id);
        if (!task.done.isCompleted) task.done.complete();
        _drain();
      }));
    }
  }

  static Future<void> _download(String url, String id) async {
    final path = _fileFor(id);
    if (path == null) return;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) return;
      final bytes =
          await response.fold<List<int>>(<int>[], (b, chunk) => b..addAll(chunk));
      if (bytes.isEmpty || bytes.length > 4 * 1024 * 1024) return;
      final tmp = File('$path.tmp');
      tmp.writeAsBytesSync(bytes);
      tmp.renameSync(path);
    } catch (_) {
      // Offline or invalid image - the UI falls back to the placeholder.
    } finally {
      client.close(force: true);
    }
  }

  static void evict(String id) {
    final path = _fileFor(id);
    if (path == null) return;
    try {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
    } catch (_) {}
  }
}
