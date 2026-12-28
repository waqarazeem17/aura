import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/navigation/chrome_visibility.dart';
import '../../favorites/widgets/favorite_button.dart';
import '../../library/widgets/song_list_tile.dart';
import '../../lyrics/lyrics_screen.dart';
import '../../settings/state/settings_provider.dart';
import '../models/queue_item.dart';
import '../state/playback_provider.dart';
import '../widgets/song_details_sheet.dart';
import 'queue_screen.dart';

/// Shared Hero tag — only one artwork animates between the mini-player and this
/// screen at a time, so a constant tag is safe and simplest.
const nowPlayingHeroTag = 'now-playing-art';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  // Captured while mounted — context.read throws in dispose() ("Looking up a
  // deactivated widget's ancestor is unsafe"), despite that pattern being
  // commonly assumed safe, so the instance must be grabbed before teardown.
  ChromeVisibility? _chrome;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _chrome ??= context.read<ChromeVisibility>();
  }

  @override
  void initState() {
    super.initState();
    // Deferred: notifying during another widget's build (the push
    // transition) would trip Flutter's "setState during build" guard.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _chrome?.hide();
    });
  }

  @override
  void dispose() {
    // Restores the persistent mini-player/nav bar once this full-screen
    // player closes. Deferred a frame for the same reason as hide() above.
    final chrome = _chrome;
    if (chrome != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => chrome.show());
    }
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString();
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final playback = context.watch<PlaybackProvider>();
    final accent = context.watch<SettingsProvider>().accent.seed;
    final item = playback.currentItem;
    final scheme = Theme.of(context).colorScheme;

    if (item == null) {
      return const Scaffold(body: Center(child: Text('Nothing playing')));
    }
    final song = item.song;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Column(
          children: [
            Text('PLAYING FROM',
                style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1.5,
                    color: scheme.onSurfaceVariant)),
            Text(
              playback.contextTitle.isEmpty ? 'Aura' : playback.contextTitle,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          if (playback.shuffle)
            IconButton(
              icon: const Icon(Icons.swap_calls_rounded),
              tooltip: 'Reshuffle',
              onPressed: () => playback.reshuffle(),
            ),
          IconButton(
            icon: const Icon(Icons.queue_music_rounded),
            tooltip: 'Queue',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const QueueScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.lyrics_outlined),
            tooltip: 'Lyrics',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => LyricsScreen(song: song)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            tooltip: 'Song details',
            onPressed: () => showSongDetails(context, song),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Aura glow — the signature: accent light radiating behind the art.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.alphaBlend(accent.withValues(alpha: 0.35),
                        scheme.surface),
                    scheme.surface,
                    scheme.surface,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),
          Align(
            alignment: const Alignment(0, -0.35),
            child: _GlowOrb(color: accent),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Keep the cover from pushing the controls off short screens
                // (split-screen, small phones, landscape).
                final side = (constraints.maxWidth * 0.72)
                    .clamp(0.0, constraints.maxHeight * 0.42);
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    children: [
                      const Spacer(flex: 2),
                      _Artwork(id: song.id, accent: accent, side: side),
                      const Spacer(flex: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: -0.5)),
                                const SizedBox(height: 6),
                                Text(song.artist ?? 'Unknown artist',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 15,
                                        color: scheme.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          if (item.isRepeated) _RepeatBadge(item: item),
                          FavoriteButton(songId: song.id, size: 28),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _SeekBar(fmt: _fmt),
                      const SizedBox(height: 4),
                      _Controls(playback: playback),
                      const Spacer(flex: 1),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: 340,
        height: 340,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: 0.45),
              color.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.id, required this.accent, required this.side});
  final int id;
  final Color accent;
  final double side;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.35),
            blurRadius: 60,
            spreadRadius: 4,
          ),
          const BoxShadow(
              color: Colors.black45, blurRadius: 30, offset: Offset(0, 20)),
        ],
      ),
      child: SongArtwork(
        id: id,
        size: side,
        radius: 20,
        heroTag: nowPlayingHeroTag,
      ),
    );
  }
}

class _RepeatBadge extends StatelessWidget {
  const _RepeatBadge({required this.item});
  final QueueItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.repeat_rounded,
              size: 14, color: scheme.onPrimaryContainer),
          const SizedBox(width: 5),
          Text(
            '${item.repeatIndex}/${item.repeatTotal}',
            style: TextStyle(
                color: scheme.onPrimaryContainer,
                fontSize: 12,
                fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _SeekBar extends StatefulWidget {
  const _SeekBar({required this.fmt});
  final String Function(Duration) fmt;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  // While dragging, the thumb follows the finger instead of seeking on every
  // tick (which made the audio stutter). The real seek happens on release.
  double? _scrubbing;

  @override
  Widget build(BuildContext context) {
    final playback = context.read<PlaybackProvider>();
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<Duration>(
      stream: playback.player.positionStream,
      builder: (context, snapshot) {
        final total = playback.player.duration ?? Duration.zero;
        final maxMs = total.inMilliseconds.toDouble();
        var pos = snapshot.data ?? Duration.zero;
        if (pos > total) pos = total;
        final current = _scrubbing ??
            (maxMs <= 0 ? 0.0 : pos.inMilliseconds.toDouble().clamp(0, maxMs));
        final shown = Duration(milliseconds: current.round());
        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackShape: const RoundedRectSliderTrackShape(),
              ),
              child: Slider(
                min: 0,
                max: maxMs <= 0 ? 1 : maxMs,
                value: maxMs <= 0 ? 0 : current.clamp(0, maxMs),
                onChanged: maxMs <= 0
                    ? null
                    : (v) => setState(() => _scrubbing = v),
                onChangeEnd: maxMs <= 0
                    ? null
                    : (v) {
                        playback.seek(Duration(milliseconds: v.round()));
                        setState(() => _scrubbing = null);
                      },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(widget.fmt(shown),
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant)),
                  Text(widget.fmt(total),
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.playback});
  final PlaybackProvider playback;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final repeatIcon = switch (playback.repeatMode) {
      AuraRepeatMode.one => Icons.repeat_one_rounded,
      _ => Icons.repeat_rounded,
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          icon: const Icon(Icons.shuffle_rounded),
          color: playback.shuffle ? scheme.primary : scheme.onSurfaceVariant,
          onPressed: playback.toggleShuffle,
        ),
        IconButton(
          iconSize: 42,
          icon: const Icon(Icons.skip_previous_rounded),
          onPressed: playback.previous,
        ),
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: scheme.primary,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.4),
                blurRadius: 20,
                spreadRadius: 1,
              ),
            ],
          ),
          child: IconButton(
            iconSize: 38,
            color: scheme.onPrimary,
            icon: Icon(playback.isPlaying
                ? Icons.pause_rounded
                : Icons.play_arrow_rounded),
            onPressed: playback.togglePlayPause,
          ),
        ),
        IconButton(
          iconSize: 42,
          icon: const Icon(Icons.skip_next_rounded),
          onPressed: playback.next,
        ),
        IconButton(
          icon: Icon(repeatIcon),
          color: playback.repeatMode == AuraRepeatMode.off
              ? scheme.onSurfaceVariant
              : scheme.primary,
          onPressed: playback.cycleRepeat,
        ),
      ],
    );
  }
}
