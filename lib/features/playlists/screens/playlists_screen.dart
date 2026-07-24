import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../favorites/screens/liked_songs_screen.dart';
import '../../favorites/state/favorites_provider.dart';
import '../models/playlist.dart';
import '../state/playlists_provider.dart';
import 'playlist_detail_screen.dart';

class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  Future<void> _createDialog(BuildContext context) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Playlist name'),
          onSubmitted: (v) => Navigator.pop(context, v.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () =>
                  Navigator.pop(context, controller.text.trim()),
              child: const Text('Create')),
        ],
      ),
    );
    if (name != null && name.isNotEmpty && context.mounted) {
      await context.read<PlaylistsProvider>().create(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PlaylistsProvider>();
    final playlists = provider.playlists;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Playlists',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24)),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _createDialog(context),
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          const _LikedSongsTile(),
          const Divider(indent: 16, endIndent: 16),
          if (playlists.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 40, 16, 0),
              child: Center(
                  child: Text('No playlists yet. Tap + to create one.')),
            )
          else
            for (final p in playlists)
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.queue_music)),
                title: Text(p.name),
                subtitle: Text('${p.songIds.length} songs'),
                trailing: IconButton(
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _menu(context, p),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => PlaylistDetailScreen(playlistId: p.id)),
                ),
              ),
        ],
      ),
    );
  }

  void _menu(BuildContext context, Playlist p) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Delete playlist'),
              onTap: () {
                context.read<PlaylistsProvider>().delete(p.id);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Pinned entry that opens the Liked Songs list, with a gradient heart tile.
class _LikedSongsTile extends StatelessWidget {
  const _LikedSongsTile();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = context.select<FavoritesProvider, int>((f) => f.count);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [scheme.primary, Color.alphaBlend(
                scheme.primary.withValues(alpha: 0.5), scheme.surface)],
          ),
        ),
        child: Icon(Icons.favorite_rounded, color: scheme.onPrimary),
      ),
      title: const Text('Liked Songs',
          style: TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(count == 1 ? '1 song' : '$count songs'),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LikedSongsScreen()),
      ),
    );
  }
}
