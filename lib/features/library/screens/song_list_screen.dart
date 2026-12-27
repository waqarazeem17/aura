import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../../playback/state/playback_provider.dart';
import '../widgets/selectable_song_list.dart';

/// Reusable screen showing a fixed list of songs (album/artist/folder detail).
class SongListScreen extends StatelessWidget {
  const SongListScreen({super.key, required this.title, required this.songs});

  final String title;
  final List<SongModel> songs;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(title,
            style:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
      ),
      floatingActionButton: songs.isEmpty
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.shuffle_rounded),
              label: const Text('Shuffle'),
              onPressed: () async {
                final playback = context.read<PlaybackProvider>();
                await playback.playSongs(songs, contextTitle: title);
                await playback.toggleShuffle();
              },
            ),
      body: SelectableSongList(
        songs: songs,
        contextTitle: title,
        padding: const EdgeInsets.only(bottom: 96),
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
