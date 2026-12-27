import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../favorites/screens/liked_songs_screen.dart';
import '../../favorites/state/favorites_provider.dart';
import '../models/playlist.dart';
import '../state/playlists_provider.dart';
import 'playlist_detail_screen.dart';
import 'smart_playlist_screen.dart';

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
          const _SmartTile(
              kind: SmartKind.recentlyAdded,
              icon: Icons.fiber_new_rounded),
          const _SmartTile(
              kind: SmartKind.mostPlayed, icon: Icons.local_fire_department_rounded),
          const _SmartTile(
              kind: SmartKind.recentlyPlayed, icon: Icons.history_rounded),
          const Divider(indent: 16, endIndent: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 16, 4),
            child: Text('YOUR PLAYLISTS',
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary)),
          ),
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
    final provider = context.read<PlaylistsProvider>();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename playlist'),
              onTap: () async {
                Navigator.pop(ctx);
                await _renameDialog(context, provider, p);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Delete playlist'),
              onTap: () async {
                Navigator.pop(ctx);
                await _confirmDelete(context, provider, p);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _renameDialog(
      BuildContext context, PlaylistsProvider provider, Playlist p) async {
    final controller = TextEditingController(text: p.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename playlist'),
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
    if (name != null && name.isNotEmpty) {
      await provider.rename(p, name);
    }
  }

  Future<void> _confirmDelete(
      BuildContext context, PlaylistsProvider provider, Playlist p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${p.name}"?'),
        content: const Text(
            'This removes the playlist. Your songs stay on your device.'),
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
    if (ok == true) await provider.delete(p.id);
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

/// Entry for an auto-generated list (recently added / most played / recent).
class _SmartTile extends StatelessWidget {
  const _SmartTile({required this.kind, required this.icon});
  final SmartKind kind;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: scheme.surfaceContainerHighest,
        ),
        child: Icon(icon, color: scheme.primary),
      ),
      title: Text(SmartPlaylistScreen.titleOf(kind),
          style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: const Text('Auto playlist'),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => SmartPlaylistScreen(kind: kind)),
      ),
    );
  }
}
