import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

import 'core/permissions/permission_service.dart';
import 'core/storage/hive_boxes.dart';
import 'features/library/data/library_repository.dart';
import 'features/favorites/state/favorites_provider.dart';
import 'features/insights/state/stats_provider.dart';
import 'features/library/state/library_provider.dart';
import 'features/playback/state/playback_provider.dart';
import 'features/playlists/data/playlist_repository.dart';
import 'features/playlists/state/playlists_provider.dart';
import 'features/settings/data/settings_repository.dart';
import 'features/settings/state/settings_provider.dart';
import 'home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await HiveBoxes.init();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.aura.musicplayer.channel.audio',
    androidNotificationChannelName: 'Aura playback',
    androidNotificationOngoing: true,
  );

  final settingsRepo = SettingsRepository();
  final permissions = PermissionService();

  runApp(AuraApp(settingsRepo: settingsRepo, permissions: permissions));
}

class AuraApp extends StatelessWidget {
  const AuraApp({
    super.key,
    required this.settingsRepo,
    required this.permissions,
  });

  final SettingsRepository settingsRepo;
  final PermissionService permissions;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider(settingsRepo)),
        ChangeNotifierProvider(create: (_) => FavoritesProvider()),
        ChangeNotifierProvider(
          create: (_) =>
              LibraryProvider(LibraryRepository(), permissions, settingsRepo),
        ),
        ChangeNotifierProvider(create: (_) => StatsProvider()),
        ChangeNotifierProxyProvider<StatsProvider, PlaybackProvider>(
          create: (_) => PlaybackProvider(),
          update: (_, stats, playback) =>
              playback!..onSongStarted = stats.record,
        ),
        ChangeNotifierProvider(
            create: (_) => PlaylistsProvider(PlaylistRepository())),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) => MaterialApp(
          title: 'Aura',
          debugShowCheckedModeBanner: false,
          theme: settings.themeData,
          home: const HomeShell(),
        ),
      ),
    );
  }
}
