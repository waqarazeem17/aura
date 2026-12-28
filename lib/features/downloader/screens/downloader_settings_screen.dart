import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../settings/state/settings_provider.dart';
import '../data/download_history.dart';
import '../data/ytdlp.dart';
import '../state/download_store.dart';
import '../widgets/downloader_widgets.dart';

const _videoQualities = ['best', '2160', '1440', '1080', '720', '480', '360'];

/// All downloader-related preferences live here, separate from Aura's main
/// settings. Everything is stored in the same Hive settings box so backup and
/// restore keep working unchanged.
class DownloaderSettingsScreen extends StatefulWidget {
  const DownloaderSettingsScreen({super.key});

  @override
  State<DownloaderSettingsScreen> createState() =>
      _DownloaderSettingsScreenState();
}

class _DownloaderSettingsScreenState extends State<DownloaderSettingsScreen> {
  late Future<String> _engineVersion = ytDlpVersion();
  final Future<String> _appVersion = appVersion();
  bool _updating = false;

  void _refreshEngineVersion() {
    setState(() => _engineVersion = ytDlpVersion());
  }

  Future<void> _updateEngine() async {
    if (_updating) return;
    setState(() => _updating = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final version = await updateEngine();
      messenger.showSnackBar(
        SnackBar(content: Text('Download engine updated to $version')),
      );
      if (mounted) _refreshEngineVersion();
    } on YtDlpException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update the download engine.')),
      );
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final history = context.watch<DownloadHistory>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const Text('Download settings',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const SectionLabel('Downloads'),
          ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: const Text('Download location'),
            subtitle: const Text('Download/FetchTube'),
          ),
          ListTile(
            leading: const Icon(Icons.high_quality_outlined),
            title: const Text('Default video quality'),
            subtitle: Text(_qualityLabel(settings.downloadVideoQuality)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _pickQuality(context, settings),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: Row(
              children: [
                const Icon(Icons.audio_file_outlined, size: 24),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Default audio format',
                          style: TextStyle(fontSize: 16)),
                      SizedBox(height: 2),
                      Text(
                        'Original keeps the source codec without re-encoding',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'original', label: Text('Original')),
                ButtonSegment(value: 'mp3', label: Text('MP3')),
              ],
              selected: {settings.downloadAudioQuality},
              onSelectionChanged: (s) =>
                  settings.setDownloadAudioQuality(s.first),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.wifi_rounded),
            title: const Text('Wi-Fi only'),
            subtitle: const Text("Don't start downloads on mobile data"),
            value: settings.downloadWifiOnly,
            onChanged: settings.setDownloadWifiOnly,
          ),
          const SectionLabel('Queue'),
          SwitchListTile(
            secondary: const Icon(Icons.replay_rounded),
            title: const Text('Auto retry'),
            subtitle: const Text('Try once more if a download fails'),
            value: settings.downloadAutoRetry,
            onChanged: settings.setDownloadAutoRetry,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_outlined),
            title: const Text('Completion notifications'),
            subtitle: const Text('Notify when a download finishes'),
            value: settings.downloadNotifyOnComplete,
            onChanged: settings.setDownloadNotifyOnComplete,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.speed_rounded, size: 24),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Simultaneous downloads',
                              style: TextStyle(fontSize: 16)),
                          SizedBox(height: 2),
                          Text(
                            'Running more at once shares your connection '
                            'between them',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Text('${settings.downloadConcurrency}',
                        style: kMonoText.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: scheme.primary)),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  expandedInsets: EdgeInsets.zero,
                  segments: const [
                    ButtonSegment(value: 1, label: Text('1')),
                    ButtonSegment(value: 2, label: Text('2')),
                    ButtonSegment(value: 3, label: Text('3')),
                  ],
                  selected: {settings.downloadConcurrency.clamp(1, 3)},
                  onSelectionChanged: (s) =>
                      settings.setDownloadConcurrency(s.first),
                ),
              ],
            ),
          ),
          const SectionLabel('Storage'),
          ListTile(
            leading: const Icon(Icons.storage_rounded),
            title: const Text('Used space'),
            subtitle: Text(
              '${history.countOf(audio: false)} videos · '
              '${history.countOf(audio: true)} songs',
            ),
            trailing: Text(
              formatBytes(history.totalBytes),
              style: kMonoText.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.delete_sweep_outlined),
            title: const Text('Clear history'),
            subtitle: const Text(
                'Forgets the downloads list — files on disk stay put'),
            onTap: () => _confirmClearHistory(context),
          ),
          const SectionLabel('Download engine'),
          FutureBuilder<String>(
            future: _engineVersion,
            builder: (context, snap) => ListTile(
              leading: const Icon(Icons.memory_rounded),
              title: const Text('yt-dlp version'),
              subtitle: Text(
                snap.connectionState == ConnectionState.done
                    ? (snap.hasError
                        ? 'Not available'
                        : (snap.data ?? 'unknown'))
                    : 'Checking…',
              ),
              trailing: _updating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: OutlinedButton.icon(
              onPressed: _updating ? null : _updateEngine,
              icon: const Icon(Icons.system_update_alt_rounded, size: 19),
              label: Text(_updating
                  ? 'Updating engine…'
                  : 'Update download engine'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text(
              'The extractor also refreshes itself in the background every few '
              'days, because sites change their players often.',
              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
            ),
          ),
          const SectionLabel('About FetchTube'),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text(
              'FetchTube is built into Aura. Searching, extracting and '
              'converting all happen on this device — nothing you download is '
              'sent anywhere, and there are no accounts or ads.',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
          FutureBuilder<String>(
            future: _appVersion,
            builder: (context, snap) => ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('Aura version'),
              subtitle: Text(snap.data == null || snap.data!.isEmpty
                  ? 'unknown'
                  : snap.data!),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.person_outline_rounded),
            title: const Text('Made by Waqar Azeem'),
            subtitle: const Text('github.com/waqarazeem17'),
            trailing: const Icon(Icons.open_in_new_rounded, size: 18),
            onTap: () => _openGithub(context),
          ),
        ],
      ),
    );
  }

  Future<void> _openGithub(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await openUrl('https://github.com/waqarazeem17');
    } on YtDlpException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  static String _qualityLabel(String v) =>
      v == 'best' ? 'Best available' : '${v}p';

  Future<void> _pickQuality(
      BuildContext context, SettingsProvider settings) async {
    final picked = await showModalBottomSheet<String>(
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
                child: Text('Default video quality',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
            for (final q in _videoQualities)
              ListTile(
                title: Text(_qualityLabel(q)),
                trailing: q == settings.downloadVideoQuality
                    ? Icon(Icons.check_rounded,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () => Navigator.pop(ctx, q),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null) settings.setDownloadVideoQuality(picked);
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text(
            'This forgets your download history. It does not delete any files.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<DownloadStore>().clearHistory();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Download history cleared')),
    );
  }
}
