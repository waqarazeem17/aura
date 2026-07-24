import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../../library/state/library_provider.dart';
import '../../library/widgets/song_list_tile.dart';
import '../../playback/state/playback_provider.dart';
import '../models/playlist.dart';
import '../state/playlists_provider.dart';
import '../widgets/repeat_count_stepper.dart';

class PlaylistDetailScreen extends StatelessWidget {
  const PlaylistDetailScreen({super.key, required this.playlistId});
  final String playlistId;

  @override
  Widget build(BuildContext context) {
    final playlists = context.watch<PlaylistsProvider>();
    final library = context.watch<LibraryProvider>();
    final playlist = playlists.playlists.firstWhere(
      (p) => p.id == playlistId,
      orElse: () => Playlist(id: '', name: 'Deleted'),
    );

    // Resolve songIds -> SongModel, skipping missing/hidden ones gracefully.
    final resolved = <SongModel>[];
    for (final id in playlist.songIds) {
      final s = library.songById(id);
      if (s != null) resolved.add(s);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(playlist.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.playlist_add),
            tooltip: 'Add songs',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => _AddSongsScreen(playlist: playlist),
            )),
          ),
        ],
      ),
      floatingActionButton: resolved.isEmpty
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.play_arrow),
              label: const Text('Play'),
              onPressed: () {
                context.read<PlaybackProvider>().playSongs(
                      resolved,
                      repeatCounts: playlist.repeatCounts,
                      contextTitle: playlist.name,
                    );
              },
            ),
      body: resolved.isEmpty
          ? const Center(
              child: Text('Empty playlist. Use the + button to add songs.'))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline,
                          size: 16,
                          color: Theme.of(context).colorScheme.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Set ×N to repeat a song that many times before the next.',
                          style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    itemCount: resolved.length,
                    onReorder: (o, n) =>
                        playlists.reorder(playlist, o, n),
                    itemBuilder: (context, i) {
                      final song = resolved[i];
                      final count = playlist.repeatOf(song.id);
                      return ListTile(
                        key: ValueKey('${song.id}_$i'),
                        contentPadding:
                            const EdgeInsets.only(left: 16, right: 8),
                        leading: SongArtwork(id: song.id),
                        title: Text(song.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(song.artist ?? 'Unknown artist',
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            RepeatCountStepper(
                              count: count,
                              onChanged: (v) => playlists.setRepeatCount(
                                  playlist, song.id, v),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () =>
                                  playlists.removeSong(playlist, song.id),
                            ),
                          ],
                        ),
                        onTap: () {
                          context.read<PlaybackProvider>().playSongs(
                                resolved,
                                startIndex: i,
                                repeatCounts: playlist.repeatCounts,
                                contextTitle: playlist.name,
                              );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _AddSongsScreen extends StatelessWidget {
  const _AddSongsScreen({required this.playlist});
  final Playlist playlist;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final playlists = context.watch<PlaylistsProvider>();
    final songs = library.songs;

    return Scaffold(
      appBar: AppBar(title: Text('Add to ${playlist.name}')),
      body: ListView.builder(
        itemCount: songs.length,
        itemBuilder: (context, i) {
          final song = songs[i];
          final added = playlist.songIds.contains(song.id);
          return SongListTile(
            song: song,
            trailing: Icon(
              added ? Icons.check_circle : Icons.add_circle_outline,
              color: added ? Theme.of(context).colorScheme.primary : null,
            ),
            onTap: () {
              if (added) {
                playlists.removeSong(playlist, song.id);
              } else {
                playlists.addSong(playlist, song.id);
              }
            },
          );
        },
      ),
    );
  }
}
