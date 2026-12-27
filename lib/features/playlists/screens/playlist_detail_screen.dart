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
                      contextPlaylistId: playlist.id,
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
                    onReorder: (o, n) async {
                      final playlistsProvider =
                          context.read<PlaylistsProvider>();
                      final library = context.read<LibraryProvider>();
                      final playback = context.read<PlaybackProvider>();
                      await playlistsProvider.reorder(playlist, o, n);
                      // Keep the live queue in sync when this playlist is what
                      // is currently playing — the song right below the one
                      // playing becomes the next one up.
                      final fresh = playlistsProvider.playlists.firstWhere(
                        (p) => p.id == playlistId,
                        orElse: () => playlist,
                      );
                      final order = <SongModel>[];
                      for (final id in fresh.songIds) {
                        final s = library.songById(id);
                        if (s != null) order.add(s);
                      }
                      await playback.syncQueueOrder(
                          playlistId, order, fresh.repeatCounts);
                    },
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
                            ReorderableDragStartListener(
                              index: i,
                              child: Tooltip(
                                message: 'Drag to reorder',
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Icon(Icons.drag_handle_rounded,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant),
                                ),
                              ),
                            ),
                          ],
                        ),
                        onTap: () {
                          context.read<PlaybackProvider>().playSongs(
                                resolved,
                                startIndex: i,
                                repeatCounts: playlist.repeatCounts,
                                contextTitle: playlist.name,
                                contextPlaylistId: playlist.id,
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

/// Search the library and multi-select songs to add, committing them all at
/// once via the bottom "Add N songs" button — rather than adding on every tap.
class _AddSongsScreen extends StatefulWidget {
  const _AddSongsScreen({required this.playlist});
  final Playlist playlist;

  @override
  State<_AddSongsScreen> createState() => _AddSongsScreenState();
}

class _AddSongsScreenState extends State<_AddSongsScreen> {
  String _query = '';
  final Set<int> _selected = {};

  void _toggle(int id) => setState(() {
        if (!_selected.remove(id)) _selected.add(id);
      });

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final playlists = context.watch<PlaylistsProvider>();
    final scheme = Theme.of(context).colorScheme;

    final q = _query.trim().toLowerCase();
    final songs = q.isEmpty
        ? library.songs
        : library.songs.where((s) {
            return s.title.toLowerCase().contains(q) ||
                (s.artist ?? '').toLowerCase().contains(q) ||
                (s.album ?? '').toLowerCase().contains(q);
          }).toList();

    final selectable =
        songs.where((s) => !widget.playlist.songIds.contains(s.id)).toList();
    final allSelected = selectable.isNotEmpty &&
        selectable.every((s) => _selected.contains(s.id));

    return Scaffold(
      appBar: AppBar(
        title: Text('Add to ${widget.playlist.name}',
            style:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(58),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search songs, artists, albums',
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                filled: true,
                fillColor: scheme.surfaceContainerHigh,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 20),
                        onPressed: () => setState(() => _query = ''),
                      ),
              ),
            ),
          ),
        ),
      ),
      body: songs.isEmpty
          ? Center(
              child: Text(
                q.isEmpty ? 'No songs in your library.' : 'No matches.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            )
          : Column(
              children: [
                if (selectable.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${selectable.length} available to add',
                            style: TextStyle(
                                fontSize: 13, color: scheme.onSurfaceVariant),
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            if (allSelected) {
                              _selected.removeWhere(
                                  (id) => selectable.any((s) => s.id == id));
                            } else {
                              _selected
                                  .addAll(selectable.map((s) => s.id));
                            }
                          }),
                          child: Text(
                              allSelected ? 'Deselect all' : 'Select all'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: songs.length,
                    itemBuilder: (context, i) {
                      final song = songs[i];
                      final added = widget.playlist.songIds.contains(song.id);
                      if (added) {
                        return Opacity(
                          opacity: 0.5,
                          child: SongListTile(
                            song: song,
                            trailing: Icon(Icons.check_circle_rounded,
                                color: scheme.primary),
                            onTap: () {},
                          ),
                        );
                      }
                      return SongListTile(
                        song: song,
                        checked: _selected.contains(song.id),
                        onTap: () => _toggle(song.id),
                      );
                    },
                  ),
                ),
                if (_selected.isNotEmpty)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () async {
                            final count = _selected.length;
                            for (final id in _selected) {
                              await playlists.addSong(widget.playlist, id);
                            }
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'Added $count ${count == 1 ? 'song' : 'songs'} to ${widget.playlist.name}'),
                              ),
                            );
                            Navigator.of(context).pop();
                          },
                          child: Text(
                            'Add ${_selected.length} ${_selected.length == 1 ? 'song' : 'songs'} to ${widget.playlist.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
