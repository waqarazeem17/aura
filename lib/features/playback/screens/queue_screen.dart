import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../library/widgets/song_list_tile.dart';
import '../../playlists/state/playlists_provider.dart';
import '../state/playback_provider.dart';

/// The live play queue: what's playing now and what's up next. Reorder by
/// dragging the handle, swipe or tap the ✕ to remove, tap a row to jump.
class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key});

  Future<void> _saveAsPlaylist(
      BuildContext context, PlaybackProvider playback) async {
    final controller = TextEditingController(text: playback.contextTitle);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save queue as playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Playlist name'),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;

    // De-duplicate ids: repeat-expanded queues would otherwise add a song twice.
    final seen = <int>{};
    final ids = [
      for (final item in playback.queue)
        if (seen.add(item.song.id)) item.song.id
    ];
    final playlists = context.read<PlaylistsProvider>();
    final playlist = await playlists.create(name);
    for (final id in ids) {
      await playlists.addSong(playlist, id);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved "$name" · ${ids.length} songs')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final playback = context.watch<PlaybackProvider>();
    final scheme = Theme.of(context).colorScheme;
    final queue = playback.queue;
    final current = playback.currentIndex ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Queue',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
        actions: [
          if (queue.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.playlist_add_rounded),
              tooltip: 'Save as playlist',
              onPressed: () => _saveAsPlaylist(context, playback),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(28),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                playback.contextTitle.isEmpty
                    ? '${queue.length} tracks'
                    : '${playback.contextTitle} · ${queue.length} tracks',
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        ),
      ),
      body: queue.isEmpty
          ? const Center(child: Text('The queue is empty.'))
          : ReorderableListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: queue.length,
              onReorder: (oldIndex, newIndex) {
                if (newIndex > oldIndex) newIndex -= 1;
                context
                    .read<PlaybackProvider>()
                    .reorderQueue(oldIndex, newIndex);
              },
              itemBuilder: (context, i) {
                final item = queue[i];
                final song = item.song;
                final isCurrent = i == current;
                final isPast = i < current;
                return Dismissible(
                  key: ValueKey('q_${song.id}_$i'),
                  direction: isCurrent
                      ? DismissDirection.none
                      : DismissDirection.endToStart,
                  onDismissed: (_) =>
                      context.read<PlaybackProvider>().removeFromQueue(i),
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    color: scheme.errorContainer,
                    child: Icon(Icons.delete_outline_rounded,
                        color: scheme.onErrorContainer),
                  ),
                  child: ListTile(
                    tileColor: scheme.surface,
                    leading: Opacity(
                      opacity: isPast ? 0.5 : 1,
                      child: SongArtwork(id: song.id, size: 46, radius: 8),
                    ),
                    title: Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isCurrent
                            ? scheme.primary
                            : isPast
                                ? scheme.onSurfaceVariant
                                : scheme.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      item.isRepeated
                          ? '${song.artist ?? 'Unknown artist'} · play ${item.repeatIndex}/${item.repeatTotal}'
                          : (song.artist ?? 'Unknown artist'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isCurrent)
                          Icon(Icons.graphic_eq_rounded,
                              size: 20, color: scheme.primary),
                        ReorderableDragStartListener(
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(Icons.drag_handle_rounded,
                                color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    onTap: () =>
                        context.read<PlaybackProvider>().skipToQueueIndex(i),
                  ),
                );
              },
            ),
    );
  }
}
