import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../../../core/navigation/chrome_visibility.dart';
import '../data/download_history.dart';
import '../data/ytdlp.dart';
import '../widgets/downloader_widgets.dart';

/// Full-screen in-app player for downloaded videos. Music is played by Aura's
/// global player (just_audio) instead, so it keeps playing in the background.
class DownloadedVideoPlayerScreen extends StatefulWidget {
  const DownloadedVideoPlayerScreen({super.key, required this.entry});
  final HistoryEntry entry;

  @override
  State<DownloadedVideoPlayerScreen> createState() =>
      _DownloadedVideoPlayerScreenState();
}

class _DownloadedVideoPlayerScreenState
    extends State<DownloadedVideoPlayerScreen> {
  late final VideoPlayerController _controller;
  ChromeVisibility? _chrome;
  bool _ready = false;
  bool _error = false;
  bool _fullscreen = false;
  bool _showControls = true;
  double? _scrubbing;
  Timer? _hideTimer;
  bool _muted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _chrome ??= context.read<ChromeVisibility>();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _chrome?.hide();
    });
    _controller =
        VideoPlayerController.contentUri(Uri.parse(widget.entry.uri));
    _controller.addListener(_onTick);
    _controller
        .initialize()
        .then((_) {
          if (!mounted) return;
          setState(() => _ready = true);
          _controller.play();
          _scheduleHide();
        })
        .catchError((Object _) {
          if (!mounted) return;
          // Usually the file was deleted outside the app, or the codec is unsupported.
          setState(() => _error = true);
        });
  }

  void _onTick() {
    if (!mounted) return;
    if (_ready && !_controller.value.isPlaying) {
      _hideTimer?.cancel();
      if (!_showControls) {
        setState(() => _showControls = true);
      }
    }
    setState(() {});
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    if (!_controller.value.isPlaying) return;
    _hideTimer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted && _controller.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHide();
  }

  void _togglePlay() {
    final v = _controller.value;
    if (v.isPlaying) {
      _hideTimer?.cancel();
      _controller.pause();
    } else {
      _controller.play();
      // isPlaying flips asynchronously; schedule the auto-hide on the next tick.
      Future<void>.delayed(const Duration(milliseconds: 120), () {
        if (mounted) _scheduleHide();
      });
    }
    setState(() => _showControls = true);
  }

  Future<void> _skip(Duration offset) async {
    final target = _controller.value.position + offset;
    final duration = _controller.value.duration;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > duration ? duration : target);
    await _controller.seekTo(clamped);
    _scheduleHide();
  }

  void _toggleMute() {
    _muted = !_muted;
    _controller.setVolume(_muted ? 0 : 1);
    setState(() {});
  }

  void _toggleFullscreen() {
    setState(() => _fullscreen = !_fullscreen);
    if (_fullscreen) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      _restoreSystemUi();
    }
  }

  void _restoreSystemUi() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller.removeListener(_onTick);
    _controller.dispose();
    _restoreSystemUi();
    final chrome = _chrome;
    if (chrome != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => chrome.show());
    }
    super.dispose();
  }

  Future<void> _openExternally() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await openFile(widget.entry.uri);
    } on YtDlpException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final v = _controller.value;
    return Scaffold(
      backgroundColor: Colors.black,
      body: _error
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.broken_image_outlined,
                        color: Colors.white54, size: 46),
                    const SizedBox(height: 14),
                    const Text(
                      'This video could not be played.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'The file may have been moved, or its codec is unsupported here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54, fontSize: 12.5),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _openExternally,
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Open with another app'),
                    ),
                  ],
                ),
              ),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: !_ready
                      ? const CircularProgressIndicator(color: Colors.white70)
                      : GestureDetector(
                          onTap: _toggleControls,
                          behavior: HitTestBehavior.opaque,
                          child: AspectRatio(
                            aspectRatio: v.aspectRatio > 0
                                ? v.aspectRatio
                                : 16 / 9,
                            child: VideoPlayer(_controller),
                          ),
                        ),
                ),
                if (_ready && v.isBuffering)
                  const Center(
                    child: SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                          color: Colors.white70, strokeWidth: 2.5),
                    ),
                  ),
                // Top bar
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    ignoring: !_showControls && _ready,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: _showControls || !_ready ? 1 : 0,
                      child: Container(
                        padding: EdgeInsets.only(
                          top: MediaQuery.paddingOf(context).top,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.72),
                              Colors.transparent,
                            ],
                          ),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              color: Colors.white,
                              icon: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  size: 20),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            Expanded(
                              child: Text(
                                widget.entry.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Bottom controls
                if (_ready)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      ignoring: !_showControls,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: _showControls ? 1 : 0,
                        child: _Controls(
                          accent: accent,
                          playing: v.isPlaying,
                          position: v.position,
                          duration: v.duration,
                          scrubbing: _scrubbing,
                          muted: _muted,
                          fullscreen: _fullscreen,
                          onScrubStart: (ms) {
                            _hideTimer?.cancel();
                            setState(() => _scrubbing = ms);
                          },
                          onScrubEnd: (ms) async {
                            await _controller
                                .seekTo(Duration(milliseconds: ms.round()));
                            if (mounted) setState(() => _scrubbing = null);
                            _scheduleHide();
                          },
                          onPlayPause: _togglePlay,
                          onSkipBack: () => _skip(const Duration(seconds: -10)),
                          onSkipForward: () => _skip(const Duration(seconds: 10)),
                          onMute: _toggleMute,
                          onFullscreen: _toggleFullscreen,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.accent,
    required this.playing,
    required this.position,
    required this.duration,
    required this.scrubbing,
    required this.muted,
    required this.fullscreen,
    required this.onScrubStart,
    required this.onScrubEnd,
    required this.onPlayPause,
    required this.onSkipBack,
    required this.onSkipForward,
    required this.onMute,
    required this.onFullscreen,
  });

  final Color accent;
  final bool playing;
  final Duration position, duration;
  final double? scrubbing;
  final bool muted, fullscreen;
  final ValueChanged<double> onScrubStart;
  final ValueChanged<double> onScrubEnd;
  final VoidCallback onPlayPause, onSkipBack, onSkipForward, onMute, onFullscreen;

  @override
  Widget build(BuildContext context) {
    final total = duration.inMilliseconds.toDouble();
    final current = scrubbing ?? position.inMilliseconds.toDouble();
    final shown = Duration(
        milliseconds: total <= 0 ? 0 : current.round().clamp(0, total.round()));
    return Container(
      padding: EdgeInsets.fromLTRB(
          12, 34, 12, 10 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: 0.82),
          ],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: accent,
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
              overlayColor: accent.withValues(alpha: 0.2),
              trackHeight: 3.5,
              thumbShape:
                  const RoundSliderThumbShape(enabledThumbRadius: 6),
            ),
            child: Slider(
              min: 0,
              max: total <= 0 ? 1 : total,
              value: total <= 0 ? 0 : current.clamp(0, total),
              onChanged: total <= 0 ? null : onScrubStart,
              onChangeEnd: total <= 0 ? null : onScrubEnd,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Text(formatDuration(shown),
                    style: kMonoText.copyWith(color: Colors.white70)),
                const Spacer(),
                Text(formatDuration(duration),
                    style: kMonoText.copyWith(color: Colors.white70)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              IconButton(
                color: Colors.white70,
                icon: Icon(muted ? Icons.volume_off_rounded : Icons.volume_up_rounded),
                tooltip: muted ? 'Unmute' : 'Mute',
                onPressed: onMute,
              ),
              const Spacer(),
              IconButton(
                color: Colors.white,
                iconSize: 30,
                icon: const Icon(Icons.replay_10_rounded),
                tooltip: 'Back 10 seconds',
                onPressed: onSkipBack,
              ),
              const SizedBox(width: 6),
              Material(
                color: accent,
                shape: const CircleBorder(),
                child: IconButton(
                  iconSize: 32,
                  color: Colors.black,
                  icon: Icon(playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded),
                  tooltip: playing ? 'Pause' : 'Play',
                  onPressed: onPlayPause,
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                color: Colors.white,
                iconSize: 30,
                icon: const Icon(Icons.forward_10_rounded),
                tooltip: 'Forward 10 seconds',
                onPressed: onSkipForward,
              ),
              const Spacer(),
              IconButton(
                color: Colors.white70,
                icon: Icon(fullscreen
                    ? Icons.fullscreen_exit_rounded
                    : Icons.fullscreen_rounded),
                tooltip: fullscreen ? 'Exit fullscreen' : 'Fullscreen',
                onPressed: onFullscreen,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
