import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/download_history.dart';
import '../data/ytdlp.dart';
import '../state/download_actions.dart';
import '../state/download_store.dart';
import '../widgets/downloader_widgets.dart';

/// Saved + in-progress downloads, split into Video and Music tabs.
class DownloadsLibraryScreen extends StatelessWidget {
  const DownloadsLibraryScreen({super.key, this.initialAudio = false});

  /// Which tab to land on — set by the home screen's quick access tiles.
  final bool initialAudio;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<DownloadStore>();
    context.watch<DownloadHistory>();
    final scheme = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 2,
      initialIndex: initialAudio ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 20,
          title: const Text('Downloads',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24)),
          bottom: TabBar(
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: scheme.onSurface.withValues(alpha: 0.06),
            labelStyle:
                const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            unselectedLabelStyle:
                const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
            tabs: [
              Tab(
                height: 42,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.movie_outlined, size: 18),
                    const SizedBox(width: 7),
                    Text('Videos'
                        '${_count(store.history, false) > 0 ? ' · ${_count(store.history, false)}' : ''}'),
                  ],
                ),
              ),
              Tab(
                height: 42,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.music_note_rounded, size: 18),
                    const SizedBox(width: 7),
                    Text('Music'
                        '${_count(store.history, true) > 0 ? ' · ${_count(store.history, true)}' : ''}'),
                  ],
                ),
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [_MediaTab(audio: false), _MediaTab(audio: true)],
        ),
      ),
    );
  }

  static int _count(DownloadHistory history, bool audio) =>
      history.countOf(audio: audio);
}

class _MediaTab extends StatelessWidget {
  const _MediaTab({required this.audio});
  final bool audio;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<DownloadStore>();
    final history = context.watch<DownloadHistory>();
    final active = store.activeOf(audio: audio);
    final saved = history.where(audio: audio);

    if (active.isEmpty && saved.isEmpty) {
      return _EmptyState(audio: audio);
    }

    return ListView(
      padding: const EdgeInsets.only(top: 6, bottom: 28),
      children: [
        if (active.isNotEmpty) ...[
          const SectionLabel('In progress'),
          for (final d in active)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: _ActiveDownloadCard(download: d),
            ),
          if (saved.isNotEmpty) const SizedBox(height: 6),
        ],
        if (saved.isNotEmpty) ...[
          SectionLabel(audio ? 'Saved music' : 'Saved videos'),
          for (final e in saved)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: _SavedCard(entry: e),
            ),
        ],
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.audio});
  final bool audio;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                audio ? Icons.library_music_outlined : Icons.video_library_outlined,
                size: 36,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              audio ? 'No music yet' : 'No videos yet',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              audio
                  ? 'Download a song from the FetchTube tab and it will appear here, ready to play offline.'
                  : 'Download a video from the FetchTube tab and it will appear here, ready to watch offline.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13.5, height: 1.4, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveDownloadCard extends StatelessWidget {
  const _ActiveDownloadCard({required this.download});
  final Download download;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final store = context.read<DownloadStore>();
    final d = download;
    final failed = d.status == 'failed';

    return AuraCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AccentBadge(
                icon: d.audio
                    ? Icons.music_note_rounded
                    : Icons.movie_creation_outlined,
                size: 36,
                light: d.audio,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _statusLine(d),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: kMonoText.copyWith(
                        color: failed ? scheme.error : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              ..._actions(context, store, d),
            ],
          ),
          if (d.status == 'running' || d.status == 'converting') ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: d.status == 'converting'
                      ? null
                      : (d.progress <= 0 ? null : (d.progress / 100).clamp(0.0, 1.0)),
                  minHeight: 5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _statusLine(Download d) {
    switch (d.status) {
      case 'converting':
        return 'Converting…';
      case 'queued':
        return 'Queued';
      case 'paused':
        return 'Paused · ${d.progress.toStringAsFixed(0)}%';
      case 'done':
        return 'Saved${d.total > 0 ? ' · ${formatBytes(d.total)}' : ''}';
      case 'failed':
        return d.error ?? 'Download failed';
      default:
        final size = d.total > 0
            ? '${formatBytes(d.received)} / ${formatBytes(d.total)}'
            : '${d.progress.toStringAsFixed(0)}%';
        final eta = d.eta > 0
            ? ' · ETA ${formatDuration(Duration(seconds: d.eta))}'
            : '';
        return '$size${d.speed.isEmpty ? '' : ' · ${d.speed}'}$eta';
    }
  }

  static Future<void> _guard(
      BuildContext context, Future<void> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } on YtDlpException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Something went wrong. Try again.')));
    }
  }

  List<Widget> _actions(
      BuildContext context, DownloadStore store, Download d) {
    Widget action(IconData icon, String tip, VoidCallback onTap,
            {Color? color}) =>
        IconButton(
          visualDensity: VisualDensity.compact,
          iconSize: 21,
          tooltip: tip,
          color: color,
          icon: Icon(icon),
          onPressed: onTap,
        );

    switch (d.status) {
      case 'running':
      case 'queued':
        return [
          action(Icons.pause_rounded, 'Pause',
              () => _guard(context, () => store.pause(d))),
          action(Icons.close_rounded, 'Cancel',
              () => _guard(context, () => store.cancel(d)),
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ];
      case 'paused':
      case 'failed':
        return [
          action(Icons.refresh_rounded, d.status == 'paused' ? 'Resume' : 'Retry',
              () => _guard(context, () => store.retry(d)),
              color: Theme.of(context).colorScheme.primary),
          action(Icons.close_rounded, 'Remove',
              () => _guard(context, () => store.cancel(d)),
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ];
      default:
        // Converting: yt-dlp has no resumable state at this point, only cancel.
        if (d.status == 'converting') {
          return [
            action(Icons.close_rounded, 'Cancel',
                () => _guard(context, () => store.cancel(d)),
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ];
        }
        return const [];
    }
  }
}

class _SavedCard extends StatelessWidget {
  const _SavedCard({required this.entry});
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final e = entry;
    return AuraCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
      onTap: () => playHistoryEntry(context, e),
      child: Row(
        children: [
          DownloadThumb(
            id: e.id,
            url: e.thumbnail,
            audio: e.audio,
            width: 98,
            height: 58,
            radius: 11,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, height: 1.25),
                ),
                const SizedBox(height: 4),
                Text(
                  e.subtitle.isEmpty
                      ? (e.audio ? 'Audio' : 'Video')
                      : e.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: kMonoText.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: Icon(Icons.more_vert_rounded,
                size: 20, color: scheme.onSurfaceVariant),
            onSelected: (v) => _onMenu(context, v),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'play',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.play_arrow_rounded),
                  title: Text('Play'),
                ),
              ),
              PopupMenuItem(
                value: 'open',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.open_in_new_rounded),
                  title: Text('Open with…'),
                ),
              ),
              PopupMenuItem(
                value: 'share',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.share_outlined),
                  title: Text('Share'),
                ),
              ),
              PopupMenuItem(
                value: 'rename',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.drive_file_rename_outline_rounded),
                  title: Text('Rename'),
                ),
              ),
              PopupMenuItem(
                value: 'info',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('File information'),
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.delete_outline_rounded),
                  title: Text('Delete'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _onMenu(BuildContext context, String action) {
    switch (action) {
      case 'play':
        playHistoryEntry(context, entry);
        break;
      case 'open':
        openHistoryEntry(context, entry);
        break;
      case 'share':
        shareHistoryEntry(context, entry);
        break;
      case 'rename':
        renameHistoryEntry(context, entry);
        break;
      case 'info':
        showHistoryInfo(context, entry);
        break;
      case 'delete':
        deleteHistoryEntry(context, entry);
        break;
    }
  }
}
