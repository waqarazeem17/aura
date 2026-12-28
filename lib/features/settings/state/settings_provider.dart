import 'package:flutter/material.dart';

import '../../../core/theme/accent_color.dart';
import '../../../core/theme/app_theme.dart';
import '../../downloader/data/ytdlp.dart';
import '../data/settings_repository.dart';
import '../models/theme_settings.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._repo) : _theme = _repo.loadTheme();

  final SettingsRepository _repo;
  ThemeSettings _theme;

  /// Re-read theme from storage (e.g. after a backup restore).
  void reload() {
    _theme = _repo.loadTheme();
    notifyListeners();
  }

  bool get isDark => _theme.isDark;
  AccentColor get accent => AccentColor.fromIndex(_theme.accentIndex);

  ThemeData get themeData =>
      buildTheme(isDark: _theme.isDark, accent: accent.seed);

  bool get onboardingDone => _repo.onboardingDone;
  Future<void> completeOnboarding() => _repo.setOnboardingDone();

  List<String> get hiddenFolders => _repo.hiddenFolders;

  Future<void> setDark(bool value) async {
    _theme.isDark = value;
    await _repo.saveTheme(_theme);
    notifyListeners();
  }

  Future<void> setAccent(AccentColor accent) async {
    _theme.accentIndex = accent.index;
    await _repo.saveTheme(_theme);
    notifyListeners();
  }

  // ----- FetchTube downloader preferences -----
  String get downloadVideoQuality => _repo.downloadVideoQuality;
  String get downloadAudioQuality => _repo.downloadAudioQuality;
  bool get downloadWifiOnly => _repo.downloadWifiOnly;
  bool get downloadAutoRetry => _repo.downloadAutoRetry;
  bool get downloadNotifyOnComplete => _repo.downloadNotifyOnComplete;
  int get downloadConcurrency => _repo.downloadConcurrency;

  Future<void> setDownloadVideoQuality(String v) async {
    await _repo.saveDownloadVideoQuality(v);
    notifyListeners();
  }

  Future<void> setDownloadAudioQuality(String v) async {
    await _repo.saveDownloadAudioQuality(v);
    notifyListeners();
  }

  Future<void> setDownloadWifiOnly(bool v) async {
    await _repo.saveDownloadWifiOnly(v);
    notifyListeners();
  }

  Future<void> setDownloadAutoRetry(bool v) async {
    await _repo.saveDownloadAutoRetry(v);
    notifyListeners();
  }

  Future<void> setDownloadNotifyOnComplete(bool v) async {
    await _repo.saveDownloadNotifyOnComplete(v);
    notifyListeners();
  }

  Future<void> setDownloadConcurrency(int v) async {
    await _repo.saveDownloadConcurrency(v.clamp(1, 3));
    notifyListeners();
  }

  /// Picks the row closest to the saved default without exceeding it, or the
  /// first (highest) row if nothing is small enough - never invents a quality.
  MediaFormat? pickDefaultVideo(List<MediaFormat> formats) =>
      pickDefaultVideoFormat(formats, downloadVideoQuality);

  Future<void> addHiddenFolder(String path) async {
    await _repo.addHiddenFolder(path);
    notifyListeners();
  }

  Future<void> removeHiddenFolder(String path) async {
    await _repo.removeHiddenFolder(path);
    notifyListeners();
  }
}
