import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../../playback/state/playback_provider.dart';
import '../widgets/song_list_tile.dart';

/// Reusable screen showing a fixed list of songs (album/artist/folder detail).
class SongListScreen extends StatelessWidget {
  const SongListScreen({super.key, required this.title, required this.songs});

  final String title;
  final List<SongModel> songs;

  @override
  Widget build(BuildContext context) {
    final playback = context.watch<PlaybackProvider>();
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      floatingActionButton: songs.isEmpty
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.shuffle),
              label: const Text('Shuffle'),
              onPressed: () async {
                await playback.playSongs(songs, contextTitle: title);
                await playback.toggleShuffle();
              },
            ),
      body: ListView.builder(
        itemCount: songs.length,
        itemBuilder: (context, i) {
          final song = songs[i];
          return SongListTile(
            song: song,
            selected: playback.currentSong?.id == song.id,
            onTap: () => playback.playSongs(songs,
                startIndex: i, contextTitle: title),
          );
        },
      ),
    );
  }
}
