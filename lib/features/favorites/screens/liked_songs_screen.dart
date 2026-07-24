import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../../library/state/library_provider.dart';
import '../../library/widgets/song_list_tile.dart';
import '../../playback/state/playback_provider.dart';
import '../state/favorites_provider.dart';
import '../widgets/favorite_button.dart';

class LikedSongsScreen extends StatelessWidget {
  const LikedSongsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesProvider>();
    final library = context.read<LibraryProvider>();
    final scheme = Theme.of(context).colorScheme;

    final songs = favorites.ids
        .map(library.songById)
        .whereType<SongModel>()
        .toList();
    final currentId =
        context.select<PlaybackProvider, int?>((p) => p.currentSong?.id);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Liked Songs',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
      ),
      floatingActionButton: songs.isEmpty
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Play'),
              onPressed: () => context
                  .read<PlaybackProvider>()
                  .playSongs(songs, contextTitle: 'Liked Songs'),
            ),
      body: songs.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.favorite_border_rounded,
                        size: 52, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 14),
                    const Text('No liked songs yet',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text('Tap the heart on a song to add it here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: songs.length,
              itemBuilder: (context, i) {
                final song = songs[i];
                return SongListTile(
                  song: song,
                  selected: currentId == song.id,
                  trailing: FavoriteButton(songId: song.id),
                  onTap: () => context.read<PlaybackProvider>().playSongs(
                      songs,
                      startIndex: i,
                      contextTitle: 'Liked Songs'),
                );
              },
            ),
    );
  }
}
