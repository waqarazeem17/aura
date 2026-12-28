import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

import 'app_shell_chrome.dart';
import 'core/media/notification_art.dart';
import 'core/navigation/chrome_visibility.dart';
import 'core/navigation/nav_bar_collapse.dart';
import 'core/navigation/root_navigator.dart';
import 'core/navigation/shell_tab_controller.dart';
import 'core/permissions/permission_service.dart';
import 'core/storage/hive_boxes.dart';
import 'core/theme/accent_color.dart';
import 'features/downloader/data/download_history.dart';
import 'features/downloader/data/thumbnail_cache.dart';
import 'features/downloader/state/download_store.dart';
import 'features/favorites/state/favorites_provider.dart';
import 'features/insights/state/stats_provider.dart';
import 'features/library/data/library_repository.dart';
import 'features/library/state/library_provider.dart';
import 'features/playback/state/playback_provider.dart';
import 'features/playback/state/sleep_timer.dart';
import 'features/playlists/data/playlist_repository.dart';
import 'features/playlists/state/playlists_provider.dart';
import 'features/search/state/recent_searches.dart';
import 'features/settings/data/settings_repository.dart';
import 'features/settings/state/settings_provider.dart';
import 'home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Storage / media-service setup must never leave the app stuck on the splash
  // screen: each piece degrades on its own if the platform side is unavailable.
  try {
    await HiveBoxes.init();
  } catch (e, st) {
    debugPrint('Hive init failed: $e\n$st');
  }
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.aura.musicplayer.channel.audio',
      androidNotificationChannelName: 'Aura playback',
      androidNotificationOngoing: true,
    );
  } catch (e, st) {
    debugPrint('Background audio init failed: $e\n$st');
  }

  final settingsRepo = SettingsRepository();
  final permissions = PermissionService();

  // Warm the lock-screen artwork cache + placeholder before playback can ask
  // for it, so building a queue never waits on MediaStore.
  try {
    final accent =
        AccentColor.fromIndex(settingsRepo.loadTheme().accentIndex).seed;
    await NotificationArt.prepare(accent);
  } catch (e, st) {
    debugPrint('Artwork cache prep failed: $e\n$st');
  }

  // FetchTube history + thumbnail cache. Both fail soft so a missing storage
  // path can never block startup.
  final downloadHistory = DownloadHistory();
  try {
    await downloadHistory.load();
  } catch (e, st) {
    debugPrint('Download history load failed: $e\n$st');
  }
  try {
    await ThumbnailCache.init();
  } catch (e, st) {
    debugPrint('Thumbnail cache init failed: $e\n$st');
  }

  runApp(AuraApp(
    settingsRepo: settingsRepo,
    permissions: permissions,
    downloadHistory: downloadHistory,
  ));
}

class AuraApp extends StatelessWidget {
  const AuraApp({
    super.key,
    required this.settingsRepo,
    required this.permissions,
    required this.downloadHistory,
  });

  final SettingsRepository settingsRepo;
  final PermissionService permissions;
  final DownloadHistory downloadHistory;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider(settingsRepo)),
        ChangeNotifierProvider(create: (_) => FavoritesProvider()),
        ChangeNotifierProvider(create: (_) => RecentSearches()),
        ChangeNotifierProvider(
          create: (_) =>
              LibraryProvider(LibraryRepository(), permissions, settingsRepo),
        ),
        ChangeNotifierProvider(create: (_) => StatsProvider()),
        ChangeNotifierProxyProvider2<StatsProvider, SettingsProvider,
            PlaybackProvider>(
          create: (_) => PlaybackProvider(),
          update: (_, stats, settings, playback) {
            final accent = settings.accent.seed;
            // Cheap when the accent tile already exists; builds a fresh
            // placeholder in the background after an accent change.
            NotificationArt.prepare(accent);
            return playback!
              ..onSongStarted = stats.record
              ..accentColor = accent;
          },
        ),
        ChangeNotifierProvider(
            create: (_) => PlaylistsProvider(PlaylistRepository())),
        // PlaybackProvider is declared above, so it can be read here.
        ChangeNotifierProvider(
          create: (ctx) => SleepTimer(ctx.read<PlaybackProvider>().pause),
        ),
        ChangeNotifierProvider<DownloadHistory>.value(value: downloadHistory),
        ChangeNotifierProvider<DownloadStore>(
          create: (ctx) =>
              DownloadStore(downloadHistory, ctx.read<SettingsProvider>()),
        ),
        ChangeNotifierProvider(create: (_) => ChromeVisibility()),
        ChangeNotifierProvider(create: (_) => ShellTabController()),
        ChangeNotifierProvider(create: (_) => NavBarCollapse()),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) => MaterialApp(
          title: 'Aura',
          debugShowCheckedModeBanner: false,
          theme: settings.themeData,
          navigatorKey: rootNavigatorKey,
          // Wraps every route (including pushed sub-screens) with the
          // persistent mini-player + nav bar — see AppShellChrome.
          builder: (context, child) => AppShellChrome(child: child!),
          home: const HomeShell(),
        ),
      ),
    );
  }
}
