import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../playback/state/playback_provider.dart';
import 'lyrics_service.dart';

class LyricsScreen extends StatefulWidget {
  const LyricsScreen({super.key, required this.song});
  final SongModel song;

  @override
  State<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends State<LyricsScreen> {
  final _scroll = ScrollController();
  Future<Lyrics?>? _future;
  int _activeLine = -1;

  @override
  void initState() {
    super.initState();
    _future = LyricsService().forFile(widget.song.data);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int _lineFor(Lyrics lyrics, Duration pos) {
    var idx = -1;
    for (var i = 0; i < lyrics.lines.length; i++) {
      final t = lyrics.lines[i].time;
      if (t != null && t <= pos) {
        idx = i;
      } else if (t != null) {
        break;
      }
    }
    return idx;
  }

  void _autoScroll(int line, int total) {
    if (!_scroll.hasClients || line < 0) return;
    // Keep the active line roughly a third down the viewport.
    final target = (line / total) * _scroll.position.maxScrollExtent;
    _scroll.animateTo(
      target.clamp(0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.song.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
      ),
      body: FutureBuilder<Lyrics?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final lyrics = snapshot.data;
          if (lyrics == null || lyrics.isEmpty) return _empty(scheme);
          if (!lyrics.synced) return _plain(lyrics, scheme);
          return _synced(lyrics, scheme);
        },
      ),
    );
  }

  Widget _empty(ColorScheme scheme) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lyrics_outlined,
                  size: 52, color: scheme.onSurfaceVariant),
              const SizedBox(height: 14),
              const Text('No lyrics found',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                'Add a matching .lrc file next to the song to see synced lyrics here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );

  Widget _plain(Lyrics lyrics, ColorScheme scheme) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
        children: [
          for (final line in lyrics.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(line.text,
                  style: const TextStyle(fontSize: 18, height: 1.4)),
            ),
        ],
      );

  Widget _synced(Lyrics lyrics, ColorScheme scheme) {
    final playback = context.read<PlaybackProvider>();
    return StreamBuilder<Duration>(
      stream: playback.player.positionStream,
      builder: (context, snapshot) {
        final pos = snapshot.data ?? Duration.zero;
        final line = _lineFor(lyrics, pos);
        if (line != _activeLine) {
          _activeLine = line;
          WidgetsBinding.instance.addPostFrameCallback(
              (_) => _autoScroll(line, lyrics.lines.length));
        }
        return ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
          itemCount: lyrics.lines.length,
          itemBuilder: (context, i) {
            final active = i == line;
            return GestureDetector(
              onTap: () {
                final t = lyrics.lines[i].time;
                if (t != null) playback.seek(t);
              },
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: active ? 22 : 18,
                  height: 1.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active
                      ? scheme.primary
                      : scheme.onSurface.withValues(alpha: 0.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(lyrics.lines[i].text),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
