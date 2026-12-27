import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../search/screens/search_screen.dart';
import '../../settings/state/settings_provider.dart';
import '../state/library_provider.dart';
import '../widgets/selectable_song_list.dart';
import '../widgets/song_list_tile.dart';
import '../widgets/sort_sheet.dart';
import 'song_list_screen.dart';

class LibraryHomeScreen extends StatelessWidget {
  const LibraryHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();

    if (library.status == LibraryStatus.denied) {
      return _PermissionGate();
    }
    if (library.status != LibraryStatus.ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 20,
          title: const _Wordmark(),
          actions: [
            IconButton(
              icon: const Icon(Icons.search_rounded, size: 28),
              tooltip: 'Search',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SearchScreen()),
              ),
            ),
            const SizedBox(width: 8),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.label,
            labelStyle:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            unselectedLabelStyle: const TextStyle(fontSize: 15),
            tabs: const [
              Tab(text: 'Songs'),
              Tab(text: 'Albums'),
              Tab(text: 'Artists'),
              Tab(text: 'Folders'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _SongsTab(library: library),
            _AlbumsTab(library: library),
            _ArtistsTab(library: library),
            _FoldersTab(library: library),
          ],
        ),
      ),
    );
  }
}

class _SongsTab extends StatelessWidget {
  const _SongsTab({required this.library});
  final LibraryProvider library;

  @override
  Widget build(BuildContext context) {
    final songs = library.songs;
    final scheme = Theme.of(context).colorScheme;
    return SelectableSongList(
      songs: songs,
      contextTitle: 'All songs',
      emptyState:
          const Center(child: Text('No music found on this device.')),
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${songs.length} ${songs.length == 1 ? 'song' : 'songs'}',
                style: TextStyle(
                    fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ),
            TextButton.icon(
              onPressed: () => showSortSheet(context),
              icon: Icon(
                  library.sortAscending
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded,
                  size: 16),
              label: Text(library.sort.label,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlbumsTab extends StatelessWidget {
  const _AlbumsTab({required this.library});
  final LibraryProvider library;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final albums = library.albumsById.entries.toList()
      ..sort((a, b) => (a.value.first.album ?? '')
          .toLowerCase()
          .compareTo((b.value.first.album ?? '').toLowerCase()));
    if (albums.isEmpty) return const Center(child: Text('No albums.'));
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 20,
        childAspectRatio: 0.78,
      ),
      itemCount: albums.length,
      itemBuilder: (context, i) {
        final songs = albums[i].value;
        final first = songs.first;
        return GestureDetector(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) =>
                SongListScreen(title: first.album ?? 'Album', songs: songs),
          )),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, c) => SongArtwork(
                  id: first.id,
                  size: c.maxWidth,
                  radius: 14,
                ),
              ),
              const SizedBox(height: 8),
              Text(first.album ?? 'Unknown album',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14)),
              Text(first.artist ?? 'Unknown artist',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, color: scheme.onSurfaceVariant)),
            ],
          ),
        );
      },
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    final accent = context.watch<SettingsProvider>().accent.seed;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent,
            boxShadow: [
              BoxShadow(
                  color: accent.withValues(alpha: 0.7),
                  blurRadius: 12,
                  spreadRadius: 1),
            ],
          ),
        ),
        const SizedBox(width: 10),
        const Text('Aura',
            style: TextStyle(
                fontWeight: FontWeight.w800, fontSize: 24, letterSpacing: -0.5)),
      ],
    );
  }
}

class _ArtistsTab extends StatelessWidget {
  const _ArtistsTab({required this.library});
  final LibraryProvider library;

  @override
  Widget build(BuildContext context) {
    final artists = library.artists.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    if (artists.isEmpty) return const Center(child: Text('No artists.'));
    return ListView.builder(
      itemCount: artists.length,
      itemBuilder: (context, i) {
        final entry = artists[i];
        final songs = entry.value;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor:
                Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Icon(Icons.person),
          ),
          title: Text(entry.key,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${songs.length} songs'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => SongListScreen(title: entry.key, songs: songs),
          )),
        );
      },
    );
  }
}

class _FoldersTab extends StatelessWidget {
  const _FoldersTab({required this.library});
  final LibraryProvider library;

  @override
  Widget build(BuildContext context) {
    final folders = library.folders;
    if (folders.isEmpty) return const Center(child: Text('No folders.'));
    return ListView.builder(
      itemCount: folders.length,
      itemBuilder: (context, i) {
        final folder = folders[i];
        final songs = library.songsInFolder(folder);
        final name = folder.split('/').last;
        return ListTile(
          leading: const Icon(Icons.folder, size: 40),
          title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${songs.length} songs · $folder',
              maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => SongListScreen(title: name, songs: songs),
          )),
        );
      },
    );
  }
}

class _PermissionGate extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final library = context.read<LibraryProvider>();
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.library_music, size: 72),
              const SizedBox(height: 16),
              const Text('Aura needs access to your music',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text(
                'Grant audio permission so Aura can find and play the songs on your device.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => library.requestPermissionAndScan(),
                child: const Text('Grant access'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
