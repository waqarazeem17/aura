import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../../insights/state/stats_provider.dart';
import '../../library/models/song_sort.dart';
import '../../library/state/library_provider.dart';
import '../../library/widgets/selectable_song_list.dart';

enum SmartKind { recentlyAdded, mostPlayed, recentlyPlayed }

/// Auto-generated lists computed from the library and listening stats. Nothing
/// is stored — the contents are derived each time the screen opens.
class SmartPlaylistScreen extends StatelessWidget {
  const SmartPlaylistScreen({super.key, required this.kind});
  final SmartKind kind;

  static String titleOf(SmartKind kind) => switch (kind) {
        SmartKind.recentlyAdded => 'Recently Added',
        SmartKind.mostPlayed => 'Most Played',
        SmartKind.recentlyPlayed => 'Recently Played',
      };

  List<SongModel> _resolve(LibraryProvider library, StatsProvider stats) {
    switch (kind) {
      case SmartKind.recentlyAdded:
        return sortSongs(library.songs,
                sort: SongSort.dateAdded, ascending: false)
            .take(100)
            .toList();
      case SmartKind.mostPlayed:
        return stats
            .topSongIds(limit: 100)
            .map((e) => library.songById(e.key))
            .whereType<SongModel>()
            .toList();
      case SmartKind.recentlyPlayed:
        return stats
            .recentSongIds(limit: 100)
            .map(library.songById)
            .whereType<SongModel>()
            .toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final stats = context.watch<StatsProvider>();
    final scheme = Theme.of(context).colorScheme;
    final title = titleOf(kind);
    final songs = _resolve(library, stats);

    return Scaffold(
      appBar: AppBar(
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
      ),
      body: SelectableSongList(
        songs: songs,
        contextTitle: title,
        padding: const EdgeInsets.only(bottom: 96),
        emptyState: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              kind == SmartKind.recentlyAdded
                  ? 'No songs yet.'
                  : 'Play some music and this list fills up.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ),
        ),
        header: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            '${songs.length} ${songs.length == 1 ? 'song' : 'songs'}',
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}
