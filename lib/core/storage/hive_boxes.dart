import 'package:hive_flutter/hive_flutter.dart';

import '../../features/playlists/models/playlist.dart';
import '../../features/settings/models/theme_settings.dart';

class HiveBoxes {
  static const playlists = 'playlists';
  static const hiddenFolders = 'hiddenFolders';
  static const settings = 'settings';
  static const playHistory = 'playHistory';
  static const favorites = 'favorites';
  static const recentSearches = 'recentSearches';

  static const themeSettingsKey = 'themeSettings';
  static const onboardingDoneKey = 'onboardingDone';
  static const sortFieldKey = 'songSortField';
  static const sortAscKey = 'songSortAscending';

  static Future<void> init() async {
    await Hive.initFlutter();
    Hive.registerAdapter(PlaylistAdapter());
    Hive.registerAdapter(ThemeSettingsAdapter());
    await Hive.openBox<Playlist>(playlists);
    await Hive.openBox<String>(hiddenFolders);
    await Hive.openBox(settings);
    await Hive.openBox<String>(playHistory);
    await Hive.openBox<int>(favorites);
    await Hive.openBox<String>(recentSearches);
  }

  static Box<Playlist> get playlistBox => Hive.box<Playlist>(playlists);
  static Box<String> get hiddenFolderBox => Hive.box<String>(hiddenFolders);
  static Box get settingsBox => Hive.box(settings);
  static Box<String> get playHistoryBox => Hive.box<String>(playHistory);
  static Box<int> get favoritesBox => Hive.box<int>(favorites);
  static Box<String> get recentSearchBox => Hive.box<String>(recentSearches);
}
