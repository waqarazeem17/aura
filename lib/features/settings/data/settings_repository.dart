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
