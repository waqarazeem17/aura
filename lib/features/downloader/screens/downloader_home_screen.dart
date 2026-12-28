import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/download_history.dart';
import '../state/download_actions.dart';
import '../state/download_store.dart';
import '../widgets/downloader_widgets.dart';
import 'download_search_screen.dart';
import 'downloader_settings_screen.dart';
import 'downloads_library_screen.dart';

/// The FetchTube tab: search/paste entry point, library shortcuts, live queue
/// summary and recent downloads.
class DownloaderHomeScreen extends StatelessWidget {
  const DownloaderHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<DownloadStore>();
    final history = context.watch<DownloadHistory>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    scheme.primary,
                    Color.lerp(scheme.primary, Colors.white, 0.28)!,
                  ],
                ),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(Icons.download_for_offline_rounded,
                  color: scheme.onPrimary, size: 21),
            ),
            const SizedBox(width: 10),
            const Text('FetchTube', style: kDownloaderWordmark),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Downloader settings',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const DownloaderSettingsScreen()),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: _SearchHero(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const DownloadSearchScreen(autofocus: true)),
              ),
            ),
          ),
          const SectionLabel('Quick access'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _LibraryTile(
                    audio: false,
                    history: history,
                    onTap: () => _openLibrary(context, audio: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _LibraryTile(
                    audio: true,
                    history: history,
                    onTap: () => _openLibrary(context, audio: true),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _DownloadsRow(store: store),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 12, 4),
            child: Row(
              children: [
                Text('RECENT DOWNLOADS',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    )),
                const Spacer(),
                if (history.all.isNotEmpty)
                  TextButton(
                    onPressed: () => _openLibrary(context, audio: false),
                    child: const Text('See all'),
                  ),
              ],
            ),
          ),
          if (history.all.isEmpty)
            const _EmptyRecent()
          else
            for (final e in history.recent)
              _RecentTile(entry: e, key: ValueKey(e.id)),
        ],
      ),
    );
  }

  void _openLibrary(BuildContext context, {required bool audio}) {
    Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) => DownloadsLibraryScreen(initialAudio: audio)),
    );
  }
}

class _SearchHero extends StatelessWidget {
  const _SearchHero({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                  scheme.primary.withValues(alpha: isDark ? 0.30 : 0.20),
                  scheme.surfaceContainer),
              scheme.surfaceContainer,
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: scheme.primary.withValues(alpha: 0.20),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: scheme.primary, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Search videos & music',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Or paste a link to download',
                        style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bolt_rounded,
                          size: 15, color: scheme.onPrimary),
                      const SizedBox(width: 2),
                      Text('Go',
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          )),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LibraryTile extends StatelessWidget {
  const _LibraryTile({
    required this.audio,
    required this.history,
    required this.onTap,
  });

  final bool audio;
  final DownloadHistory history;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = history.countOf(audio: audio);
    final bytes = history.bytesOf(audio: audio);
    return AuraCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AccentBadge(
            icon: audio ? Icons.music_note_rounded : Icons.movie_outlined,
            light: audio,
          ),
          const SizedBox(height: 14),
          Text(audio ? 'Music' : 'Videos',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: Text(
                  historySummary(count, bytes),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Icon(Icons.arrow_forward_rounded,
                  size: 16, color: scheme.onSurfaceVariant),
            ],
          ),
        ],
      ),
    );
  }
}

class _DownloadsRow extends StatelessWidget {
  const _DownloadsRow({required this.store});
  final DownloadStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = store.activeOf(audio: false) + store.activeOf(audio: true);
    final running = active.where((d) => d.status == 'running').toList();
    final progress = running.isEmpty
        ? null
        : running.map((d) => d.progress).reduce((a, b) => a + b) /
            running.length /
            100.0;

    return AuraCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
            builder: (_) => const DownloadsLibraryScreen()),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.download_rounded,
                  size: 22, color: scheme.onSurfaceVariant),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('Downloads',
                    style:
                        TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (active.isEmpty ? scheme.onSurfaceVariant : scheme.primary)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  active.isEmpty ? 'Idle' : '${active.length} active',
                  style: kMonoText.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: active.isEmpty
                        ? scheme.onSurfaceVariant
                        : scheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded,
                  size: 20, color: scheme.onSurfaceVariant),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress <= 0 ? null : progress.clamp(0.0, 1.0),
                minHeight: 4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({super.key, required this.entry});
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => playHistoryEntry(context, entry),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                DownloadThumb(
                  id: entry.id,
                  url: entry.thumbnail,
                  audio: entry.audio,
                  width: 84,
                  height: 50,
                  radius: 11,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Text(
                        entry.subtitle.isEmpty
                            ? (entry.audio ? 'Audio' : 'Video')
                            : entry.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: kMonoText.copyWith(
                            color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: scheme.primary,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyRecent extends StatelessWidget {
  const _EmptyRecent();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Column(
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.wifi_tethering_rounded,
                size: 32, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          const Text('Nothing downloaded yet',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 4),
          Text(
            'Search for a song or video above, pick a quality and it will show up here — ready to play offline.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
