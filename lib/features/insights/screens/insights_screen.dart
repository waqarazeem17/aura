import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../../library/state/library_provider.dart';
import '../../library/widgets/song_list_tile.dart';
import '../../playback/state/playback_provider.dart';
import '../state/stats_provider.dart';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final stats = context.watch<StatsProvider>();
    final library = context.watch<LibraryProvider>();
    final songById = {for (final s in library.songs) s.id: s};

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const Text('Insights',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24)),
      ),
      body: stats.isEmpty
          ? const _EmptyState()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                _StatRow(stats: stats, songById: songById),
                const SizedBox(height: 20),
                _WeeklyChart(counts: stats.dailyCounts()),
                const SizedBox(height: 20),
                _ForYouCard(stats: stats, songById: songById),
                const SizedBox(height: 20),
                _MostPlayed(stats: stats, songById: songById),
                const SizedBox(height: 20),
                _TopArtists(stats: stats, songById: songById),
                const SizedBox(height: 20),
                _RecentlyPlayed(stats: stats, songById: songById),
                const SizedBox(height: 20),
                _TimeOfDay(counts: stats.byTimeOfDay()),
              ],
            ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.insights_rounded,
                size: 56, color: scheme.onSurfaceVariant),
            const SizedBox(height: 16),
            const Text('No listening yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              'Play a few songs and your stats, charts and picks show up here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Section shell — a titled card, so every block reads the same way.
class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.stats, required this.songById});
  final StatsProvider stats;
  final Map<int, SongModel> songById;

  @override
  Widget build(BuildContext context) {
    final unique = stats.events.map((e) => e.songId).toSet().length;
    return Row(
      children: [
        Expanded(child: _StatTile(value: '${stats.totalPlays}', label: 'Plays')),
        const SizedBox(width: 12),
        Expanded(child: _StatTile(value: '$unique', label: 'Songs')),
        const SizedBox(width: 12),
        Expanded(
            child: _StatTile(
                value: '${stats.streakDays}',
                label: stats.streakDays == 1 ? 'Day streak' : 'Day streak')),
      ],
    );
  }
}

/// A headline number — the right form when there's one value, not a plot.
class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: scheme.primary)),
          const SizedBox(height: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 12, color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

/// Daily play counts. Bars anchored to a baseline, rounded data-ends, no
/// gridlines, and only the busiest day carries a number.
class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({required this.counts});
  final List<int> counts;

  static const _labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final max = counts.fold<int>(0, (a, b) => b > a ? b : a);
    final now = DateTime.now();
    // Bucket i is (counts.length-1-i) days before today.
    // DateTime.weekday is 1..7 (Mon..Sun), so index with weekday - 1.
    final labels = [
      for (var i = 0; i < counts.length; i++)
        _labels[now.subtract(Duration(days: counts.length - 1 - i)).weekday - 1]
    ];

    return _Card(
      title: 'This week',
      trailing: Text('${counts.fold<int>(0, (a, b) => a + b)} plays',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
      child: SizedBox(
        height: 132,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < counts.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (counts[i] == max && max > 0)
                        Text('${counts[i]}',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface)),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOutCubic,
                        height: max == 0
                            ? 3
                            : (counts[i] / max * 82).clamp(3, 82).toDouble(),
                        decoration: BoxDecoration(
                          color: counts[i] == 0
                              ? scheme.onSurface.withValues(alpha: 0.10)
                              : scheme.primary,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(labels[i],
                          style: TextStyle(
                              fontSize: 11, color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Ranked magnitude — a horizontal bar per row, value direct-labelled.
class _RankBar extends StatelessWidget {
  const _RankBar({
    required this.label,
    required this.sub,
    required this.count,
    required this.max,
    this.leading,
    this.onTap,
  });

  final String label;
  final String? sub;
  final int count;
  final int max;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 8),
                      Text('$count',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant)),
                    ],
                  ),
                  if (sub != null)
                    Text(sub!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12, color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: max == 0 ? 0 : count / max,
                      minHeight: 5,
                      backgroundColor:
                          scheme.onSurface.withValues(alpha: 0.08),
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MostPlayed extends StatelessWidget {
  const _MostPlayed({required this.stats, required this.songById});
  final StatsProvider stats;
  final Map<int, SongModel> songById;

  @override
  Widget build(BuildContext context) {
    final top = stats
        .topSongIds(limit: 5)
        .where((e) => songById.containsKey(e.key))
        .toList();
    if (top.isEmpty) return const SizedBox.shrink();
    final max = top.first.value;

    return _Card(
      title: 'Most played',
      child: Column(
        children: [
          for (final entry in top)
            Builder(builder: (context) {
              final song = songById[entry.key]!;
              return _RankBar(
                label: song.title,
                sub: song.artist ?? 'Unknown artist',
                count: entry.value,
                max: max,
                leading: SongArtwork(id: song.id, size: 44, radius: 8),
                onTap: () => context.read<PlaybackProvider>().playSongs(
                    [song],
                    contextTitle: 'Most played'),
              );
            }),
        ],
      ),
    );
  }
}

class _TopArtists extends StatelessWidget {
  const _TopArtists({required this.stats, required this.songById});
  final StatsProvider stats;
  final Map<int, SongModel> songById;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final e in stats.events) {
      final artist = songById[e.songId]?.artist;
      if (artist == null) continue;
      counts[artist] = (counts[artist] ?? 0) + 1;
    }
    if (counts.isEmpty) return const SizedBox.shrink();
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.take(4).toList();

    return _Card(
      title: 'Top artists',
      child: Column(
        children: [
          for (final e in top)
            _RankBar(label: e.key, sub: null, count: e.value, max: top.first.value),
        ],
      ),
    );
  }
}

class _RecentlyPlayed extends StatelessWidget {
  const _RecentlyPlayed({required this.stats, required this.songById});
  final StatsProvider stats;
  final Map<int, SongModel> songById;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final recent = stats
        .recentSongIds(limit: 12)
        .where(songById.containsKey)
        .map((id) => songById[id]!)
        .toList();
    if (recent.isEmpty) return const SizedBox.shrink();

    return _Card(
      title: 'Recently played',
      child: SizedBox(
        height: 148,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: recent.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) {
            final song = recent[i];
            return SizedBox(
              width: 104,
              child: GestureDetector(
                onTap: () => context
                    .read<PlaybackProvider>()
                    .playSongs(recent, startIndex: i, contextTitle: 'Recent'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SongArtwork(id: song.id, size: 104, radius: 10),
                    const SizedBox(height: 8),
                    Text(song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    Text(song.artist ?? 'Unknown artist',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11, color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TimeOfDay extends StatelessWidget {
  const _TimeOfDay({required this.counts});
  final List<int> counts;

  static const _labels = ['Night', 'Morning', 'Afternoon', 'Evening'];

  @override
  Widget build(BuildContext context) {
    final max = counts.fold<int>(0, (a, b) => b > a ? b : a);
    if (max == 0) return const SizedBox.shrink();
    return _Card(
      title: 'When you listen',
      child: Column(
        children: [
          for (var i = 0; i < counts.length; i++)
            _RankBar(
                label: _labels[i], sub: null, count: counts[i], max: max),
        ],
      ),
    );
  }
}

/// A simple pick derived from what's actually been played: more from the artist
/// you've listened to most, skipping the tracks already in heavy rotation.
class _ForYouCard extends StatelessWidget {
  const _ForYouCard({required this.stats, required this.songById});
  final StatsProvider stats;
  final Map<int, SongModel> songById;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final library = context.read<LibraryProvider>();

    final counts = <String, int>{};
    for (final e in stats.events) {
      final artist = songById[e.songId]?.artist;
      if (artist == null) continue;
      counts[artist] = (counts[artist] ?? 0) + 1;
    }
    if (counts.isEmpty) return const SizedBox.shrink();
    final topArtist =
        (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .first
            .key;

    final played = stats.events.map((e) => e.songId).toSet();
    final fresh = library.songs
        .where((s) => s.artist == topArtist && !played.contains(s.id))
        .toList();
    final pool = fresh.isNotEmpty
        ? fresh
        : library.songs.where((s) => s.artist == topArtist).toList();
    if (pool.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
                scheme.primary.withValues(alpha: 0.28), scheme.surfaceContainer),
            scheme.surfaceContainer,
          ],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PICKED FOR YOU',
                    style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Text('More from $topArtist',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  fresh.isNotEmpty
                      ? '${pool.length} tracks you haven\'t played yet'
                      : '${pool.length} tracks in your library',
                  style:
                      TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IconButton.filled(
            iconSize: 28,
            icon: const Icon(Icons.play_arrow_rounded),
            onPressed: () => context
                .read<PlaybackProvider>()
                .playSongs(pool, contextTitle: topArtist),
          ),
        ],
      ),
    );
  }
}
