import 'dart:convert';

import 'package:flutter/services.dart';

const _channel = MethodChannel('aura/fetch');
const _events = EventChannel('aura/downloads');

/// Thrown when yt-dlp fails. [message] is already user-facing.
class YtDlpException implements Exception {
  final String message;
  YtDlpException(this.message);
  @override
  String toString() => message;
}

Future<Map<String, dynamic>> _callJson(
  String method, [
  Map<String, dynamic>? args,
]) async {
  try {
    final out = await _channel.invokeMethod<String>(method, args);
    return jsonDecode(out!) as Map<String, dynamic>;
  } on PlatformException catch (e) {
    throw YtDlpException(humanizeYtDlpError(e.message ?? ''));
  } on MissingPluginException {
    throw YtDlpException('The download engine is not available on this device.');
  }
}

/// yt-dlp writes the real reason to stderr; surface it instead of "Error".
/// Order matters. yt-dlp wraps specific causes inside generic wording - a stale link
/// arrives as "unable to download video data: HTTP Error 403", so the generic
/// connectivity check must come last or it swallows everything.
String humanizeYtDlpError(String raw) {
  final lower = raw.toLowerCase();
  if (raw.trim().isEmpty) return 'Something went wrong. Please try again.';
  if (lower.contains('private video')) return 'This video is private.';
  if (lower.contains('video unavailable')) return 'This video is unavailable.';
  if (lower.contains('not available in your country')) {
    return 'This video is blocked in your region.';
  }
  if (lower.contains('unsupported url')) return 'That link is not supported.';
  // Observed on-device: YouTube rate-limits an IP, then demands sign-in.
  if (lower.contains('not a bot') || lower.contains('sign in to confirm')) {
    return 'The source blocked this request as automated. '
        'This often happens on VPNs and shared networks.';
  }
  if (lower.contains('this video is age-restricted') ||
      lower.contains('age-restricted') ||
      lower.contains('sign in to view')) {
    return 'This video requires signing in, which the app does not support.';
  }
  if (lower.contains('429') || lower.contains('too many requests')) {
    return 'The source is rate-limiting this network. Try again in a few minutes.';
  }
  // YouTube's transient session glitch. It arrives doubled ("...reloaded.. The page
  // needs to be reloaded.") and means nothing to a user; retrying usually works.
  if (lower.contains('page needs to be reloaded')) {
    return 'The source had a temporary glitch. Tap retry.';
  }
  // Media URLs are short-lived; a 403 means this one went stale and re-extracting fixes it.
  if (lower.contains('403') || lower.contains('forbidden')) {
    return 'That download link expired. Tap retry to fetch a fresh one.';
  }
  // MediaStore appends "(1)", "(2)"... to avoid collisions but gives up after ~32,
  // and then reports it as an unreadable dump of every column it tried.
  if (lower.contains('failed to build unique file')) {
    return 'A file with this name already exists too many times. '
        'Rename or delete the older copies and try again.';
  }
  if (lower.contains('enospc') || lower.contains('no space left')) {
    return 'Not enough storage space to finish this download.';
  }
  // Genuine connectivity only: no host, no route, or a timeout.
  if (lower.contains('failed to resolve') ||
      lower.contains('no address associated') ||
      lower.contains('network is unreachable') ||
      lower.contains('timed out') ||
      lower.contains('connection refused') ||
      lower.contains('failed to establish a new connection')) {
    return 'No internet connection.';
  }
  if (lower.contains('is not a valid url') || lower.contains('unsupported url')) {
    return 'That link is not supported.';
  }
  // Keep yt-dlp's own last line - it is usually the most specific thing we have.
  final lines = raw.trim().split('\n').where((l) => l.trim().isNotEmpty);
  final line = lines.isEmpty ? raw.trim() : lines.last.trim();
  final cleaned = line.replaceFirst(RegExp(r'^ERROR:\s*', caseSensitive: false), '');
  return cleaned.length > 180 ? '${cleaned.substring(0, 177)}...' : cleaned;
}

Future<String> ytDlpVersion() async {
  try {
    return await _channel.invokeMethod<String>('version') ?? 'unknown';
  } on PlatformException catch (e) {
    throw YtDlpException(humanizeYtDlpError(e.message ?? ''));
  } on MissingPluginException {
    throw YtDlpException('The download engine is not available on this device.');
  }
}

/// Downloads a fresh yt-dlp extractor. Returns the new version string.
Future<String> updateEngine() async {
  try {
    return await _channel.invokeMethod<String>('update') ?? 'unknown';
  } on PlatformException catch (e) {
    throw YtDlpException(humanizeYtDlpError(e.message ?? ''));
  } on MissingPluginException {
    throw YtDlpException('The download engine is not available on this device.');
  }
}

/// True when the typed text is a link rather than a search phrase.
bool looksLikeUrl(String input) {
  final t = input.trim();
  return t.startsWith('http://') || t.startsWith('https://');
}

class SearchResult {
  final String id, title, uploader, url;
  final Duration? duration;
  final String? thumbnail;

  SearchResult.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String? ?? '',
        title = j['title'] as String? ?? 'Untitled',
        uploader = (j['channel'] ?? j['uploader'] ?? '') as String,
        url = (j['url'] ?? 'https://www.youtube.com/watch?v=${j['id']}') as String,
        duration = j['duration'] == null
            ? null
            : Duration(seconds: (j['duration'] as num).round()),
        thumbnail = _pickThumb(j);

  static String? _pickThumb(Map<String, dynamic> j) {
    final thumbs = j['thumbnails'] as List?;
    if (thumbs != null && thumbs.isNotEmpty) {
      final url = (thumbs.first as Map)['url'] as String?;
      if (url != null && url.isNotEmpty) return url;
    }
    final id = j['id'];
    return id == null ? null : 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
  }
}

/// Extraction spawns a Python process and hits the network, so repeating the
/// same lookup is expensive. These caches make going back to a previous search,
/// or re-opening a video, effectively instant. Bounded so a long session cannot
/// grow them without limit; cleared on app restart, which is when staleness
/// would start to matter.
final _searchCache = <String, List<SearchResult>>{};
final _infoCache = <String, MediaInfo>{};
const _maxCacheEntries = 40;

void _remember<T>(Map<String, T> cache, String key, T value) {
  if (cache.length >= _maxCacheEntries) cache.remove(cache.keys.first);
  cache[key] = value;
}

Future<List<SearchResult>> search(String query, {int limit = 20}) async {
  final key = '$limit:$query';
  final cached = _searchCache[key];
  if (cached != null) return cached;
  final json = await _callJson('search', {'query': query, 'limit': limit});
  final entries = json['entries'] as List? ?? const [];
  final results =
      entries.cast<Map<String, dynamic>>().map(SearchResult.fromJson).toList();
  _remember(_searchCache, key, results);
  return results;
}

/// Container extensions that are safe to assume when a site (usually a direct
/// file URL through yt-dlp's generic extractor) reports no codec info at all.
const _videoExts = {'mp4', 'webm', 'mkv', 'mov', 'm4v', '3gp', 'flv', 'avi', 'ts'};
const _audioExts = {'mp3', 'm4a', 'aac', 'opus', 'ogg', 'oga', 'wav', 'flac', 'wma'};

/// One downloadable stream as yt-dlp actually reports it. No invented qualities.
class MediaFormat {
  final String id, ext;
  final String? note;
  final int? height, bitrate, size;
  final bool hasVideo, hasAudio;

  MediaFormat.fromJson(Map<String, dynamic> j)
      : id = j['format_id'] as String? ?? '',
        ext = j['ext'] as String? ?? '',
        note = j['format_note'] as String?,
        height = (j['height'] as num?)?.round(),
        bitrate = ((j['abr'] ?? j['tbr']) as num?)?.round(),
        size = ((j['filesize'] ?? j['filesize_approx']) as num?)?.round(),
        hasVideo = _hasVideo(j),
        hasAudio = _hasAudio(j);

  // Direct file links come back from the generic extractor with both codecs
  // null; fall back to the container extension so those links stay downloadable.
  static bool _hasVideo(Map<String, dynamic> j) {
    final v = j['vcodec'];
    if (v != null && v != 'none') return true;
    if (v == null && j['acodec'] == null) {
      return _videoExts.contains((j['ext'] as String?)?.toLowerCase());
    }
    return false;
  }

  static bool _hasAudio(Map<String, dynamic> j) {
    final a = j['acodec'];
    if (a != null && a != 'none') return true;
    if (a == null && j['vcodec'] == null) {
      return _audioExts.contains((j['ext'] as String?)?.toLowerCase());
    }
    return false;
  }

  String get label => hasVideo
      ? '${height != null ? "${height}p" : note ?? 'Video'} · ${ext.toUpperCase()}'
      : '${bitrate != null ? "${bitrate}kbps" : note ?? 'Audio'} · ${ext.toUpperCase()}';
}

class MediaInfo {
  final String title, url;
  final String? uploader, thumbnail;
  final Duration? duration;
  final List<MediaFormat> video, audio;

  MediaInfo.fromJson(Map<String, dynamic> j)
      : title = j['title'] as String? ?? 'Untitled',
        url = j['webpage_url'] as String? ?? '',
        uploader = (j['channel'] ?? j['uploader']) as String?,
        thumbnail = j['thumbnail'] as String?,
        duration = j['duration'] == null
            ? null
            : Duration(seconds: (j['duration'] as num).round()),
        video = _formats(j, video: true),
        audio = _formats(j, video: false);

  static List<MediaFormat> _formats(
    Map<String, dynamic> j, {
    required bool video,
  }) {
    final all = (j['formats'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(MediaFormat.fromJson);
    final picked = video
        ? all.where((f) => f.hasVideo)
        : all.where((f) => f.hasAudio && !f.hasVideo);
    // One row per resolution/bitrate - yt-dlp lists many codec variants of each.
    final seen = <int>{};
    final out = <MediaFormat>[];
    for (final f in picked) {
      final key = (video ? f.height : f.bitrate) ?? -1;
      if (seen.add(key)) out.add(f);
    }
    out.sort(
      (a, b) => ((video ? b.height : b.bitrate) ?? 0)
          .compareTo((video ? a.height : a.bitrate) ?? 0),
    );
    return out;
  }

  /// What the finished file will actually weigh.
  ///
  /// A video row is a video-only stream: the download merges it with the best
  /// audio, so the file on disk is bigger than the stream yt-dlp reports.
  int? mergedSize(MediaFormat f) {
    if (!f.hasVideo || f.size == null) return f.size;
    final audioSize = audio.isEmpty ? null : audio.first.size;
    return audioSize == null ? f.size : f.size! + audioSize;
  }
}

/// Picks the format row closest to [quality] ('best' or a height cap like
/// '720') without exceeding it, falling back to the lowest row if nothing is
/// small enough - never invents a quality.
MediaFormat? pickDefaultVideoFormat(List<MediaFormat> formats, String quality) {
  if (formats.isEmpty) return null;
  if (quality == 'best') return formats.first;
  final cap = int.tryParse(quality);
  if (cap == null) return formats.first;
  return formats.firstWhere(
    (f) => (f.height ?? 0) <= cap,
    orElse: () => formats.last,
  );
}

Future<MediaInfo> mediaInfo(String url) async {
  final cached = _infoCache[url];
  if (cached != null) return cached;
  final info = MediaInfo.fromJson(await _callJson('info', {'url': url}));
  _remember(_infoCache, url, info);
  return info;
}

// ---------------------------------------------------------------- downloads

/// What was asked for, kept so retry/resume can re-issue the same request.
class DownloadRequest {
  final String url, title;
  final String? formatId, audioFormat, thumbnail, quality;
  const DownloadRequest({
    required this.url,
    required this.title,
    this.formatId,
    this.audioFormat,
    this.thumbnail,
    this.quality,
  });

  // Only the fields the native side understands; thumbnail/quality are display-only.
  Map<String, dynamic> toArgs() => {
        'url': url,
        'title': title,
        'formatId': formatId,
        'audioFormat': audioFormat,
      };
}

class Download {
  Download.fromEvent(Map<dynamic, dynamic> e)
      : id = e['id'] as String,
        title = e['title'] as String,
        status = e['status'] as String,
        speed = (e['speed'] ?? '') as String,
        audio = (e['audio'] ?? false) as bool,
        progress = ((e['progress'] ?? 0) as num).toDouble(),
        eta = ((e['eta'] ?? -1) as num).round(),
        total = ((e['total'] ?? -1) as num).round(),
        uri = e['uri'] as String?,
        error = e['error'] == null
            ? null
            : humanizeYtDlpError(e['error'] as String),
        bytes = ((e['bytes'] ?? -1) as num).round(),
        filename = e['filename'] as String?;

  final String id, title, status, speed;
  final bool audio;
  final double progress;
  final int eta, total;
  final String? uri, error;

  /// Size of the finished file. Differs from [total] whenever ffmpeg converted.
  final int bytes;
  final String? filename;

  bool get active =>
      status == 'running' || status == 'queued' || status == 'converting';
  bool get finished => status == 'done';

  /// Bytes transferred so far. yt-dlp reports a percentage and a total, not a count.
  int get received => total <= 0 ? -1 : (total * progress / 100).round();
}

/// One subscription for the whole app. Each `receiveBroadcastStream()` call opens its
/// own native subscription, and the native side keeps a single sink - so a second
/// listener's `onCancel` can null out a live listener and events are lost silently.
final Stream<Download> _downloads = _events
    .receiveBroadcastStream()
    .map((e) => Download.fromEvent(e as Map))
    // Empty onCancel keeps the native subscription open when the last listener
    // leaves, so progress arriving between listeners is not dropped.
    .asBroadcastStream(onCancel: (_) {});

Stream<Download> downloadEvents() => _downloads;

/// Queue-wide behaviour, supplied by the caller (Settings) rather than imported here
/// to avoid a circular dependency between ytdlp.dart and settings.
class QueueOptions {
  final bool wifiOnly, autoRetry, notifyOnComplete;
  final int maxConcurrent;
  const QueueOptions({
    required this.wifiOnly,
    required this.autoRetry,
    required this.notifyOnComplete,
    required this.maxConcurrent,
  });

  Map<String, dynamic> toArgs() => {
        'wifiOnly': wifiOnly,
        'autoRetry': autoRetry,
        'notifyOnComplete': notifyOnComplete,
        'maxConcurrent': maxConcurrent,
      };
}

Future<String> _invokeString(String method, Map<String, dynamic> args) async {
  try {
    return await _channel.invokeMethod<String>(method, args) ?? '';
  } on PlatformException catch (e) {
    throw YtDlpException(humanizeYtDlpError(e.message ?? ''));
  } on MissingPluginException {
    throw YtDlpException('The download engine is not available on this device.');
  }
}

Future<String> startDownload(DownloadRequest r, QueueOptions q) =>
    _invokeString('download', {...r.toArgs(), ...q.toArgs()});

Future<void> pauseDownload(String id) async {
  try {
    await _channel.invokeMethod('pause', {'id': id});
  } on PlatformException catch (e) {
    throw YtDlpException(humanizeYtDlpError(e.message ?? ''));
  }
}

Future<void> cancelDownload(String id) async {
  try {
    await _channel.invokeMethod('cancel', {'id': id});
  } on PlatformException catch (e) {
    throw YtDlpException(humanizeYtDlpError(e.message ?? ''));
  }
}

/// Resume and retry are the same operation: re-run yt-dlp, which continues any
/// partial file left in the download's directory.
Future<void> resumeDownload(String id, DownloadRequest r, QueueOptions q) async {
  try {
    await _channel.invokeMethod(
        'resume', {'id': id, ...r.toArgs(), ...q.toArgs()});
  } on PlatformException catch (e) {
    throw YtDlpException(humanizeYtDlpError(e.message ?? ''));
  }
}

Future<String> appVersion() async {
  try {
    return await _channel.invokeMethod<String>('appVersion') ?? '';
  } on PlatformException {
    return '';
  } on MissingPluginException {
    return '';
  }
}

/// Where Dart keeps history.json and settings.json.
///
/// Retries on MissingPluginException. AudioServiceActivity pre-warms the Flutter
/// engine, so Dart `main()` can start before configureFlutterEngine has registered
/// this channel. Without the retry the very first call throws, that exception
/// escapes `main()` before runApp(), and the app hangs on the splash screen
/// forever. Returns '' if it never appears, which makes storage a no-op rather
/// than a crash.
Future<String> dataDir() async {
  for (var attempt = 0; attempt < 25; attempt++) {
    try {
      return await _channel.invokeMethod<String>('dataDir') ?? '';
    } on MissingPluginException {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    } on PlatformException {
      return '';
    }
  }
  return '';
}

Future<void> openFile(String uri) async {
  try {
    await _channel.invokeMethod('open', {'uri': uri});
  } on PlatformException catch (e) {
    throw YtDlpException(humanizeYtDlpError(e.message ?? ''));
  }
}

Future<void> shareFile(String uri) async {
  try {
    await _channel.invokeMethod('share', {'uri': uri});
  } on PlatformException catch (e) {
    throw YtDlpException(humanizeYtDlpError(e.message ?? ''));
  }
}

Future<bool> deleteFile(String uri) async {
  try {
    return await _channel.invokeMethod<bool>('delete', {'uri': uri}) ?? false;
  } on PlatformException {
    return false;
  }
}

Future<bool> renameFile(String uri, String name) async {
  try {
    return await _channel
            .invokeMethod<bool>('rename', {'uri': uri, 'name': name}) ??
        false;
  } on PlatformException {
    return false;
  }
}

/// Opens a web link in the user's browser.
Future<void> openUrl(String url) async {
  try {
    await _channel.invokeMethod('openUrl', {'url': url});
  } on PlatformException catch (e) {
    throw YtDlpException(humanizeYtDlpError(e.message ?? ''));
  }
}

String formatBytes(int bytes) {
  if (bytes < 0) return '';
  const units = ['B', 'KB', 'MB', 'GB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(v < 10 && i > 0 ? 1 : 0)} ${units[i]}';
}

String formatDuration(Duration? d) {
  if (d == null) return '';
  final m = d.inMinutes, s = d.inSeconds % 60;
  return m >= 60
      ? '${d.inHours}:${(m % 60).toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
      : '$m:${s.toString().padLeft(2, '0')}';
}
