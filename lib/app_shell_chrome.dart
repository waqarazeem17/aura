import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/navigation/chrome_visibility.dart';
import 'core/navigation/nav_bar_collapse.dart';
import 'core/navigation/root_navigator.dart';
import 'core/navigation/shell_tab_controller.dart';
import 'features/downloader/state/download_store.dart';
import 'features/playback/state/playback_provider.dart';
import 'features/playback/widgets/mini_player.dart';
import 'features/shell/aura_nav_bar.dart';

/// Wraps the whole app (via `MaterialApp.builder`) with a persistent bottom
/// bar — mini-player + tab nav — so both survive pushing into any sub-screen
/// (playlist detail, search, queue, settings, ...). Only the expanded Now
/// Playing screen hides it, via [ChromeVisibility], since that's already a
/// full-screen player and needs the space.
class AppShellChrome extends StatelessWidget {
  const AppShellChrome({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final visible = context.watch<ChromeVisibility>().visible;
    final hasQueue =
        context.select<PlaybackProvider, bool>((p) => p.hasQueue);
    final tabIndex = context.watch<ShellTabController>().index;
    final activeDownloads =
        context.select<DownloadStore, int>((store) => store.activeCount);
    final collapsed = context.watch<NavBarCollapse>().collapsed;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Nothing to collapse into without a mini-player showing, so the tab bar
    // always stays expanded in that case.
    final navCollapsed = collapsed && hasQueue;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Transparent status/nav bars with icon brightness matching the theme —
      // the app already draws edge-to-edge, so system icons need to contrast
      // against whatever's underneath rather than a fixed color.
      value: isDark
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
            )
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
            ),
      child: Scaffold(
        // The outer bar has no text fields; let each pushed screen's own
        // Scaffold handle keyboard insets instead of resizing this one too.
        resizeToAvoidBottomInset: false,
        body: child,
        bottomNavigationBar: !visible
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasQueue)
                    _CollapseHandle(
                      collapsed: navCollapsed,
                      onTap: () => context.read<NavBarCollapse>().toggle(),
                    ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder: (child, anim) => SizeTransition(
                      sizeFactor: anim,
                      child: FadeTransition(opacity: anim, child: child),
                    ),
                    child: hasQueue
                        ? const MiniPlayer()
                        : const SizedBox.shrink(key: ValueKey('no-mini')),
                  ),
                  // Smoothly collapses to nothing rather than swapping widgets,
                  // so the mini-player above it slides down into its spot.
                  AnimatedSize(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOutCubic,
                    child: navCollapsed
                        ? const SizedBox.shrink()
                        : AuraNavBar(
                            currentIndex: tabIndex,
                            onTap: (i) {
                              // Tapping a tab returns to that tab's root, Spotify-style.
                              rootNavigatorKey.currentState
                                  ?.popUntil((r) => r.isFirst);
                              context.read<ShellTabController>().setIndex(i);
                            },
                            items: [
                              const AuraNavItem(Icons.library_music_outlined,
                                  Icons.library_music, 'Library'),
                              const AuraNavItem(Icons.queue_music_outlined,
                                  Icons.queue_music, 'Playlists'),
                              AuraNavItem(
                                Icons.download_for_offline_outlined,
                                Icons.download_for_offline_rounded,
                                'Fetch',
                                badge: activeDownloads,
                              ),
                              const AuraNavItem(Icons.insights_outlined,
                                  Icons.insights_rounded, 'Insights'),
                              const AuraNavItem(Icons.settings_outlined,
                                  Icons.settings, 'Settings'),
                            ],
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Small glowing tab, left-aligned above the mini-player, that toggles the
/// tab bar's collapsed state. Points up when collapsed ("tap to expand"),
/// down when expanded ("tap to collapse").
class _CollapseHandle extends StatelessWidget {
  const _CollapseHandle({required this.collapsed, required this.onTap});
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: const EdgeInsets.only(left: 24),
          width: 40,
          height: 18,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(10)),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.55),
                blurRadius: 10,
                spreadRadius: 0.5,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: AnimatedRotation(
            turns: collapsed ? 0 : 0.5,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            child: Icon(Icons.keyboard_arrow_up_rounded,
                size: 16, color: scheme.primary),
          ),
        ),
      ),
    );
  }
}
