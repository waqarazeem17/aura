import 'package:flutter/material.dart';

import '../../../core/theme/accent_color.dart';
import '../../../core/theme/app_theme.dart';
import '../data/settings_repository.dart';
import '../models/theme_settings.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._repo) : _theme = _repo.loadTheme();

  final SettingsRepository _repo;
  final ThemeSettings _theme;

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

  Future<void> addHiddenFolder(String path) async {
    await _repo.addHiddenFolder(path);
    notifyListeners();
  }

  Future<void> removeHiddenFolder(String path) async {
    await _repo.removeHiddenFolder(path);
    notifyListeners();
  }
}
