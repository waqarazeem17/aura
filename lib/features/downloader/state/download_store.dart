import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../settings/state/settings_provider.dart';
import '../data/download_history.dart';
import '../data/thumbnail_cache.dart';
import '../data/ytdlp.dart';

/// Holds download state for the whole app. The native side is the source of truth;
/// this mirrors its events so the list survives navigating away from the screen,
/// and persists finished downloads into [history].
class DownloadStore extends ChangeNotifier {
  DownloadStore(this.history, this._settings) {
    _subscription = downloadEvents().listen(_onEvent);
  }

  final DownloadHistory history;
  final SettingsProvider _settings;

  StreamSubscription<Download>? _subscription;
  final _items = <String, Download>{};
  final _order = <String>[];
  // Kept Dart-side so retry/resume can re-issue the original request.
  final _requests = <String, DownloadRequest>{};
  final _recorded = <String>{};
  bool _askedNotificationPermission = false;

  /// Called after a download finishes or a saved file is removed, so the music
  /// library can rescan and pick up / drop the file.
  void Function(bool audio)? onMediaLibraryChanged;

  List<Download> get all => [
        for (final id in _order)
          if (_items[id] != null) _items[id]!,
      ];

  int get activeCount => _items.values.where((d) => d.active).length;

  List<Download> activeOf({required bool audio}) => all
      .where((d) => d.audio == audio && !d.finished)
      .toList();

  Download? byId(String id) => _items[id];

  QueueOptions get _options => QueueOptions(
        wifiOnly: _settings.downloadWifiOnly,
        autoRetry: _settings.downloadAutoRetry,
        notifyOnComplete: _settings.downloadNotifyOnComplete,
        maxConcurrent: _settings.downloadConcurrency,
      );

  void _onEvent(Download d) {
    // Cancel is finished on the Dart side (the row disappears right away); a late
    // native "canceled" echo must not resurrect it as a stuck card.
    if (d.status == 'canceled') {
      _items.remove(d.id);
      _order.remove(d.id);
      _requests.remove(d.id);
      _recorded.remove(d.id);
      notifyListeners();
      return;
    }
    _order.remove(d.id);
    _order.insert(0, d.id);
    _items[d.id] = d;
    if (d.finished && d.uri != null && _recorded.add(d.id)) {
      unawaited(_record(d));
    }
    notifyListeners();
  }

  /// Completed downloads move into history so they survive a restart.
  Future<void> _record(Download d) async {
    final request = _requests[d.id];
    final entry = HistoryEntry(
      id: d.id,
      title: d.title,
      uri: d.uri!,
      filename: d.filename ?? d.title,
      thumbnail: request?.thumbnail,
      quality: request?.quality,
      source: request?.url,
      audio: d.audio,
      bytes: d.bytes,
      date: DateTime.now(),
    );
    await history.add(entry);
    ThumbnailCache.warm(entry.thumbnail, entry.id);
    notifyListeners();
    onMediaLibraryChanged?.call(d.audio);
  }

  Future<void> _maybeAskNotificationPermission() async {
    if (_askedNotificationPermission) return;
    _askedNotificationPermission = true;
    try {
      final status = await Permission.notification.status;
      if (!status.isGranted && !status.isPermanentlyDenied) {
        await Permission.notification.request();
      }
    } catch (_) {
      // Notifications are a nicety; downloads still run without them.
    }
  }

  Future<void> start(DownloadRequest request) async {
    await _maybeAskNotificationPermission();
    final id = await startDownload(request, _options);
    if (id.isEmpty) return;
    _requests[id] = request;
    // Optimistically show a queued row before the first native event arrives.
    // If the native event already landed, keep its newer state.
    if (!_items.containsKey(id)) {
      _items[id] = Download.fromEvent({
        'id': id,
        'title': request.title,
        'status': 'queued',
        'audio': request.audioFormat != null,
        'progress': 0,
        'eta': -1,
        'total': -1,
        'speed': '',
      });
    }
    _order.remove(id);
    _order.insert(0, id);
    notifyListeners();
  }

  /// Re-reads Settings on every retry, so a change (e.g. turning off Wi-Fi only)
  /// takes effect on the next attempt, not just new downloads.
  Future<void> retry(Download d) async {
    final request = _requests[d.id];
    if (request == null) {
      // The app restarted while the download was unfinished; the source link is
      // not known any more, so retrying is impossible without a new download.
      throw YtDlpException(
          'This download was interrupted by an app restart. Start it again from the video page.');
    }
    _recorded.remove(d.id);
    await resumeDownload(d.id, request, _options);
  }

  Future<void> pause(Download d) => pauseDownload(d.id);

  Future<void> cancel(Download d) async {
    try {
      await cancelDownload(d.id);
    } finally {
      _items.remove(d.id);
      _order.remove(d.id);
      _requests.remove(d.id);
      _recorded.remove(d.id);
      notifyListeners();
    }
  }

  /// Removes the file and its history row. Returns false if the file was already gone.
  Future<bool> deleteSaved(HistoryEntry entry) async {
    final ok = await deleteFile(entry.uri);
    await history.remove(entry.id);
    ThumbnailCache.evict(entry.id);
    _items.remove(entry.id);
    _order.remove(entry.id);
    _requests.remove(entry.id);
    notifyListeners();
    onMediaLibraryChanged?.call(entry.audio);
    return ok;
  }

  /// Renames the file on disk via MediaStore, then updates history to match.
  Future<bool> rename(
    HistoryEntry entry, {
    required String title,
    required String filename,
  }) async {
    final ok = await renameFile(entry.uri, filename);
    if (ok) {
      await history.rename(entry.id, title: title, filename: filename);
      notifyListeners();
    }
    return ok;
  }

  Future<void> clearHistory() async {
    await history.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
