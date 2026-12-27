import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../../library/state/library_provider.dart';
import '../../library/widgets/selectable_song_list.dart';
import '../state/recent_searches.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _run(String term) {
    _controller.text = term;
    _controller.selection =
        TextSelection.collapsed(offset: term.length);
    setState(() => _query = term);
    context.read<RecentSearches>().add(term);
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final scheme = Theme.of(context).colorScheme;
    final List<SongModel> results = library.search(_query);
    final trimmed = _query.trim();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Songs, artists, albums',
            border: InputBorder.none,
            suffixIcon: trimmed.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () {
                      _controller.clear();
                      setState(() => _query = '');
                    },
                  ),
          ),
          onChanged: (v) => setState(() => _query = v),
          // Only commit to history on submit, so every keystroke isn't stored.
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) {
              context.read<RecentSearches>().add(v);
            }
          },
        ),
      ),
      body: trimmed.isEmpty
          ? _RecentList(onPick: _run)
          : results.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.search_off_rounded,
                            size: 48, color: scheme.onSurfaceVariant),
                        const SizedBox(height: 12),
                        Text('No matches for "$trimmed"',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                )
              : SelectableSongList(
                  songs: results,
                  contextTitle: 'Search',
                  header: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: Text(
                      '${results.length} ${results.length == 1 ? 'result' : 'results'}',
                      style: TextStyle(
                          fontSize: 13, color: scheme.onSurfaceVariant),
                    ),
                  ),
                ),
    );
  }
}

class _RecentList extends StatelessWidget {
  const _RecentList({required this.onPick});
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final recents = context.watch<RecentSearches>();
    final scheme = Theme.of(context).colorScheme;

    if (recents.terms.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text('Search your library by song, artist or album.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant)),
        ),
      );
    }

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(
            children: [
              const Expanded(
                child: Text('Recent searches',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              TextButton(
                onPressed: () => context.read<RecentSearches>().clear(),
                child: const Text('Clear'),
              ),
            ],
          ),
        ),
        for (final term in recents.terms)
          ListTile(
            leading: Icon(Icons.history_rounded, color: scheme.onSurfaceVariant),
            title: Text(term),
            trailing: IconButton(
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: () => context.read<RecentSearches>().remove(term),
            ),
            onTap: () => onPick(term),
          ),
      ],
    );
  }
}
