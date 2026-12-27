import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/navigation/root_navigator.dart';
import '../../library/widgets/song_list_tile.dart';
import '../../settings/state/settings_provider.dart';
import '../screens/now_playing_screen.dart';
import '../state/playback_provider.dart';

/// Slides the Now Playing screen up from the bottom, sheet-style.
Route<void> _slideUpRoute() => PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      opaque: false,
      pageBuilder: (_, _, _) => const NowPlayingScreen(),
      transitionsBuilder: (_, animation, _, child) {
        final curved =
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero)
              .animate(curved),
          child: child,
        );
      },
    );

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final playback = context.watch<PlaybackProvider>();
    final song = playback.currentSong;
    if (song == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final accent = context.watch<SettingsProvider>().accent.seed;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          // The mini-player lives outside the routed tree (see
          // AppShellChrome), so Navigator.of(context) can't find the app's
          // Navigator from here — push via the root key instead.
          onTap: () => rootNavigatorKey.currentState?.push(_slideUpRoute()),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                colors: [
                  Color.alphaBlend(
                      accent.withValues(alpha: 0.22), scheme.surfaceContainerHigh),
                  scheme.surfaceContainerHigh,
                ],
              ),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      SongArtwork(
                          id: song.id,
                          size: 46,
                          radius: 10,
                          heroTag: nowPlayingHeroTag),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14)),
                            Text(song.artist ?? 'Unknown artist',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12,
                                    color: scheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(playback.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded),
                        iconSize: 30,
                        onPressed: playback.togglePlayPause,
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_next_rounded),
                        iconSize: 28,
                        onPressed: playback.next,
                      ),
                    ],
                  ),
                ),
                _ProgressLine(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressLine extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final playback = context.read<PlaybackProvider>();
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<Duration>(
      stream: playback.player.positionStream,
      builder: (context, snapshot) {
        final pos = snapshot.data ?? Duration.zero;
        final total = playback.player.duration ?? Duration.zero;
        final value = total.inMilliseconds == 0
            ? 0.0
            : (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 3,
              backgroundColor: scheme.onSurface.withValues(alpha: 0.12),
              color: scheme.primary,
            ),
          ),
        );
      },
    );
  }
}
