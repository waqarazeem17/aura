import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../backup/backup_service.dart';
import '../../downloader/data/ytdlp.dart';
import '../../downloader/screens/downloader_settings_screen.dart';
import '../../favorites/state/favorites_provider.dart';
import '../../insights/state/stats_provider.dart';
import '../../library/state/library_provider.dart';
import '../../playback/state/sleep_timer.dart';
import '../../playlists/state/playlists_provider.dart';
import '../../search/state/recent_searches.dart';
import '../state/settings_provider.dart';
import 'hidden_folders_screen.dart';
import 'theme_picker_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final timer = context.watch<SleepTimer>();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const Text('Settings',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24)),
      ),
      // Column + Expanded keeps the credit pinned to the bottom of the screen.
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                const _SectionLabel('Appearance'),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Theme & color'),
                  subtitle: Text(
                      '${settings.isDark ? 'Dark' : 'Light'} · ${settings.accent.label}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const ThemePickerScreen(),
                  )),
                ),
                const _SectionLabel('Playback'),
                ListTile(
                  leading: Icon(timer.isActive
                      ? Icons.bedtime_rounded
                      : Icons.bedtime_outlined),
                  title: const Text('Sleep timer'),
                  subtitle: Text(timer.isActive
                      ? 'Pauses in ${_fmt(timer.remaining)}'
                      : 'Off'),
                  trailing: timer.isActive
                      ? TextButton(
                          onPressed: () => context.read<SleepTimer>().cancel(),
                          child: const Text('Cancel'))
                      : const Icon(Icons.chevron_right),
                  onTap: () => _pickSleepDuration(context),
                ),
                const _SectionLabel('Library'),
                ListTile(
                  leading: const Icon(Icons.refresh_rounded),
                  title: const Text('Rescan library'),
                  subtitle: const Text('Look for new music on this device'),
                  onTap: () {
                    context.read<LibraryProvider>().scan();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Scanning your library…')),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.folder_off_outlined),
                  title: const Text('Hidden folders'),
                  subtitle: Text(settings.hiddenFolders.isEmpty
                      ? 'None hidden'
                      : '${settings.hiddenFolders.length} hidden'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const HiddenFoldersScreen(),
                  )),
                ),
                const _SectionLabel('Downloads'),
                ListTile(
                  leading: const Icon(Icons.download_for_offline_outlined),
                  title: const Text('FetchTube downloads'),
                  subtitle: Text(
                    '${settings.downloadVideoQuality == 'best' ? 'Best' : '${settings.downloadVideoQuality}p'} video · '
                    '${settings.downloadAudioQuality == 'mp3' ? 'MP3' : 'Original'} audio'
                    '${settings.downloadWifiOnly ? ' · Wi-Fi only' : ''}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const DownloaderSettingsScreen(),
                  )),
                ),
                const _SectionLabel('Data'),
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('Back up my data'),
                  subtitle: const Text(
                      'Save playlists, likes, history and settings to a file'),
                  onTap: () => _backup(context),
                ),
                ListTile(
                  leading: const Icon(Icons.restore_rounded),
                  title: const Text('Restore from backup'),
                  subtitle: const Text('Replace current data with a backup file'),
                  onTap: () => _restore(context),
                ),
                const _SectionLabel('About'),
                const _AboutTile(),
              ],
            ),
          ),
          const _MadeBy(),
        ],
      ),
    );
  }

  Future<void> _backup(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = await BackupService().export();
      messenger.showSnackBar(SnackBar(
          content: Text(path == null ? 'Backup cancelled' : 'Backup saved')));
    } catch (_) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Could not create the backup')));
    }
  }

  Future<void> _restore(BuildContext context) async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore from backup?'),
        content: const Text(
            'This replaces your current playlists, likes, history and settings '
            'with the ones in the backup file.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Restore')),
        ],
      ),
    );
    if (proceed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final summary = await BackupService().import();
      if (!context.mounted) return;
      // Refresh everything that reads from Hive so the restore shows at once.
      context.read<PlaylistsProvider>().reload();
      context.read<FavoritesProvider>().reload();
      context.read<RecentSearches>().reload();
      context.read<StatsProvider>().reload();
      context.read<SettingsProvider>().reload();
      context.read<LibraryProvider>()
        ..reloadPreferences()
        ..reapplyHiddenFilter();
      messenger.showSnackBar(SnackBar(
          content: Text(
              'Restored ${summary.playlists} playlists and ${summary.favorites} liked songs')));
    } catch (e) {
      if (isCancelled(e)) return;
      messenger.showSnackBar(SnackBar(
          content: Text(e is FormatException
              ? "That file isn't an Aura backup"
              : 'Could not restore the backup')));
    }
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  Future<void> _pickSleepDuration(BuildContext context) async {
    const options = [15, 30, 45, 60, 90];
    final minutes = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Pause playback after',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
            for (final m in options)
              ListTile(
                dense: true,
                leading: const Icon(Icons.timer_outlined),
                title: Text('$m minutes'),
                onTap: () => Navigator.pop(ctx, m),
              ),
          ],
        ),
      ),
    );
    if (minutes == null || !context.mounted) return;
    context.read<SleepTimer>().start(Duration(minutes: minutes));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Pausing in $minutes minutes')),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w700,
          color: scheme.primary,
        ),
      ),
    );
  }
}

/// Reads the real app version once (the settings screen rebuilds as the sleep
/// timer ticks; re-querying the platform channel each time would be wasteful).
class _AboutTile extends StatefulWidget {
  const _AboutTile();

  @override
  State<_AboutTile> createState() => _AboutTileState();
}

class _AboutTileState extends State<_AboutTile> {
  late final Future<String> _version = appVersion();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _version,
      builder: (context, snap) => AboutListTile(
        icon: const Icon(Icons.info_outline),
        applicationName: 'Aura',
        applicationVersion:
            (snap.data == null || snap.data!.isEmpty) ? '1.1.0' : snap.data!,
        applicationLegalese: 'Made by Waqar Azeem',
        aboutBoxChildren: const [
          SizedBox(height: 12),
          Text('A modern, offline music player with FetchTube built in.'),
        ],
        child: const Text('About Aura'),
      ),
    );
  }
}

class _MadeBy extends StatelessWidget {
  const _MadeBy();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Text(
          'Made by Waqar Azeem',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w300,
            letterSpacing: 0.6,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
          ),
        ),
      ),
    );
  }
}
