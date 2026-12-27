import 'dart:io';

import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../favorites/state/favorites_provider.dart';
import '../../playback/state/playback_provider.dart';
import '../../playlists/models/playlist.dart';
import '../../playlists/state/playlists_provider.dart';
import '../state/library_provider.dart';
import 'song_list_tile.dart';

/// A song list that supports long-press multi-select and bulk actions
/// (add to playlist, queue, play next, delete). Used by every song list so the
/// behaviour is identical wherever songs appear.
class SelectableSongList extends StatefulWidget {
  const SelectableSongList({
    super.key,
    required this.songs,
    required this.contextTitle,
    this.header,
    this.padding = const EdgeInsets.only(bottom: 12),
    this.emptyState,
  });

  final List<SongModel> songs;
  final String contextTitle;
  final Widget? header;
  final EdgeInsets padding;
  final Widget? emptyState;

  @override
  State<SelectableSongList> createState() => SelectableSongListState();
}

class SelectableSongListState extends State<SelectableSongList> {
  final Set<int> _selected = {};
  bool get selecting => _selected.isNotEmpty;

  void _toggle(int id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  void clearSelection() => setState(_selected.clear);

  void _selectAll() =>
      setState(() => _selected.addAll(widget.songs.map((s) => s.id)));

  List<SongModel> get _selectedSongs =>
      widget.songs.where((s) => _selected.contains(s.id)).toList();

  @override
  Widget build(BuildContext context) {
    if (widget.songs.isEmpty && widget.emptyState != null) {
      return widget.emptyState!;
    }
    final currentId =
        context.select<PlaybackProvider, int?>((p) => p.currentSong?.id);

    return Column(
      children: [
        if (selecting)
          _SelectionBar(
            count: _selected.length,
            total: widget.songs.length,
            onSelectAll: _selectAll,
            onClear: clearSelection,
          ),
        Expanded(
          child: ListView.builder(
            padding: widget.padding,
            itemCount: widget.songs.length + (widget.header != null ? 1 : 0),
            itemBuilder: (context, index) {
              if (widget.header != null && index == 0) return widget.header!;
              final i = index - (widget.header != null ? 1 : 0);
              final song = widget.songs[i];
              final isSelected = _selected.contains(song.id);
              return SongListTile(
                song: song,
                selected: currentId == song.id,
                checked: selecting ? isSelected : null,
                onLongPress: () => _toggle(song.id),
                onTap: () {
                  if (selecting) {
                    _toggle(song.id);
                  } else {
                    context.read<PlaybackProvider>().playSongs(widget.songs,
                        startIndex: i, contextTitle: widget.contextTitle);
                  }
                },
              );
            },
          ),
        ),
        if (selecting)
          _ActionBar(
            songs: _selectedSongs,
            onDone: clearSelection,
          ),
      ],
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.total,
    required this.onSelectAll,
    required this.onClear,
  });

  final int count;
  final int total;
  final VoidCallback onSelectAll;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            IconButton(
                icon: const Icon(Icons.close_rounded), onPressed: onClear),
            Expanded(
              child: Text('$count selected',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            if (count < total)
              TextButton(onPressed: onSelectAll, child: const Text('Select all')),
          ],
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.songs, required this.onDone});

  final List<SongModel> songs;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _Action(
                icon: Icons.favorite_border_rounded,
                label: 'Like',
                onTap: () async {
                  final favorites = context.read<FavoritesProvider>();
                  for (final s in songs) {
                    if (!favorites.isFavorite(s.id)) {
                      await favorites.toggle(s.id);
                    }
                  }
                  if (context.mounted) {
                    _toast(context, 'Added ${songs.length} to Liked');
                  }
                  onDone();
                },
              ),
              _Action(
                icon: Icons.playlist_add_rounded,
                label: 'Playlist',
                onTap: () => _addToPlaylist(context),
              ),
              _Action(
                icon: Icons.queue_music_rounded,
                label: 'Queue',
                onTap: () async {
                  await context.read<PlaybackProvider>().addToQueue(songs);
                  if (context.mounted) {
                    _toast(context, 'Added ${songs.length} to queue');
                  }
                  onDone();
                },
              ),
              _Action(
                icon: Icons.playlist_play_rounded,
                label: 'Play next',
                onTap: () async {
                  await context.read<PlaybackProvider>().playNext(songs);
                  if (context.mounted) {
                    _toast(context, 'Playing next');
                  }
                  onDone();
                },
              ),
              _Action(
                icon: Icons.delete_outline_rounded,
                label: 'Delete',
                danger: true,
                onTap: () => _confirmDelete(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addToPlaylist(BuildContext context) async {
    final playlists = context.read<PlaylistsProvider>();
    final target = await showModalBottomSheet<Playlist>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Add to playlist',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
            if (playlists.playlists.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No playlists yet — create one first.'),
              ),
            for (final p in playlists.playlists)
              ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: Text(p.name),
                subtitle: Text('${p.songIds.length} songs'),
                onTap: () => Navigator.pop(ctx, p),
              ),
          ],
        ),
      ),
    );
    if (target == null) return;
    for (final s in songs) {
      await playlists.addSong(target, s.id);
    }
    if (context.mounted) {
      _toast(context, 'Added ${songs.length} to ${target.name}');
    }
    onDone();
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final n = songs.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(n == 1 ? 'Delete this song?' : 'Delete $n songs?'),
        content: const Text(
            'The files are removed from your device. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    // Android 11+ blocks writing to other apps' media without All-files access.
    if (!await Permission.manageExternalStorage.isGranted) {
      final status = await Permission.manageExternalStorage.request();
      if (!status.isGranted) {
        if (context.mounted) {
          _toast(context,
              'Aura needs "All files access" to delete songs. Enable it in system settings.');
        }
        return;
      }
    }

    final deleted = <int>{};
    var failed = 0;
    for (final song in songs) {
      try {
        final file = File(song.data);
        if (await file.exists()) await file.delete();
        deleted.add(song.id);
      } catch (_) {
        failed++;
      }
    }

    if (!context.mounted) return;
    if (deleted.isNotEmpty) {
      await context.read<PlaybackProvider>().dropSongs(deleted);
      if (context.mounted) {
        context.read<LibraryProvider>().forgetSongs(deleted);
      }
    }
    if (context.mounted) {
      _toast(
        context,
        failed == 0
            ? 'Deleted ${deleted.length} ${deleted.length == 1 ? 'song' : 'songs'}'
            : 'Deleted ${deleted.length}, $failed could not be removed',
      );
    }
    onDone();
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = danger ? scheme.error : scheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 11, color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
