import '../../../core/storage/hive_boxes.dart';
import '../../library/models/song_sort.dart';
import '../models/theme_settings.dart';

class SettingsRepository {
  SongSort get songSort => SongSort.fromIndex(
      HiveBoxes.settingsBox.get(HiveBoxes.sortFieldKey, defaultValue: 0) as int);

  bool get sortAscending =>
      HiveBoxes.settingsBox.get(HiveBoxes.sortAscKey, defaultValue: true)
          as bool;

  Future<void> saveSort(SongSort sort, bool ascending) async {
    await HiveBoxes.settingsBox.put(HiveBoxes.sortFieldKey, sort.index);
    await HiveBoxes.settingsBox.put(HiveBoxes.sortAscKey, ascending);
  }

  ThemeSettings loadTheme() {
    final stored = HiveBoxes.settingsBox.get(HiveBoxes.themeSettingsKey);
    if (stored is ThemeSettings) return stored;
    final fresh = ThemeSettings();
    HiveBoxes.settingsBox.put(HiveBoxes.themeSettingsKey, fresh);
    return fresh;
  }

  Future<void> saveTheme(ThemeSettings settings) =>
      HiveBoxes.settingsBox.put(HiveBoxes.themeSettingsKey, settings);

  // ----- FetchTube downloader preferences -----
  static const _dlVideoQuality = 'dlVideoQuality';
  static const _dlAudioQuality = 'dlAudioQuality';
  static const _dlWifiOnly = 'dlWifiOnly';
  static const _dlAutoRetry = 'dlAutoRetry';
  static const _dlNotifyOnComplete = 'dlNotifyOnComplete';
  static const _dlConcurrent = 'dlConcurrent';

  String get downloadVideoQuality =>
      HiveBoxes.settingsBox.get(_dlVideoQuality, defaultValue: 'best') as String;

  Future<void> saveDownloadVideoQuality(String v) =>
      HiveBoxes.settingsBox.put(_dlVideoQuality, v);

  String get downloadAudioQuality => HiveBoxes.settingsBox
      .get(_dlAudioQuality, defaultValue: 'original') as String;

  Future<void> saveDownloadAudioQuality(String v) =>
      HiveBoxes.settingsBox.put(_dlAudioQuality, v);

  bool get downloadWifiOnly =>
      HiveBoxes.settingsBox.get(_dlWifiOnly, defaultValue: false) as bool;

  Future<void> saveDownloadWifiOnly(bool v) =>
      HiveBoxes.settingsBox.put(_dlWifiOnly, v);

  bool get downloadAutoRetry =>
      HiveBoxes.settingsBox.get(_dlAutoRetry, defaultValue: true) as bool;

  Future<void> saveDownloadAutoRetry(bool v) =>
      HiveBoxes.settingsBox.put(_dlAutoRetry, v);

  bool get downloadNotifyOnComplete =>
      HiveBoxes.settingsBox.get(_dlNotifyOnComplete, defaultValue: true) as bool;

  Future<void> saveDownloadNotifyOnComplete(bool v) =>
      HiveBoxes.settingsBox.put(_dlNotifyOnComplete, v);

  int get downloadConcurrency =>
      HiveBoxes.settingsBox.get(_dlConcurrent, defaultValue: 3) as int;

  Future<void> saveDownloadConcurrency(int v) =>
      HiveBoxes.settingsBox.put(_dlConcurrent, v);

  bool get onboardingDone =>
      HiveBoxes.settingsBox.get(HiveBoxes.onboardingDoneKey, defaultValue: false)
          as bool;

  Future<void> setOnboardingDone() =>
      HiveBoxes.settingsBox.put(HiveBoxes.onboardingDoneKey, true);

  List<String> get hiddenFolders => HiveBoxes.hiddenFolderBox.values.toList();

  Future<void> addHiddenFolder(String path) async {
    if (!HiveBoxes.hiddenFolderBox.values.contains(path)) {
      await HiveBoxes.hiddenFolderBox.add(path);
    }
  }

  Future<void> removeHiddenFolder(String path) async {
    final box = HiveBoxes.hiddenFolderBox;
    final key = box.keys.firstWhere(
      (k) => box.get(k) == path,
      orElse: () => null,
    );
    if (key != null) await box.delete(key);
  }
}
