import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../../library/state/library_provider.dart';
import '../../library/widgets/song_list_tile.dart';
import '../../playback/state/playback_provider.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final currentId =
        context.select<PlaybackProvider, int?>((p) => p.currentSong?.id);
    final List<SongModel> results = library.search(_query);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Search songs, artists, albums',
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      body: _query.trim().isEmpty
          ? const Center(child: Text('Type to search your library.'))
          : results.isEmpty
              ? const Center(child: Text('No matches.'))
              : ListView.builder(
                  itemCount: results.length,
                  itemBuilder: (context, i) {
                    final song = results[i];
                    return SongListTile(
                      song: song,
                      selected: currentId == song.id,
                      onTap: () => context.read<PlaybackProvider>().playSongs(
                          results,
                          startIndex: i,
                          contextTitle: 'Search'),
                    );
                  },
                ),
    );
  }
}
