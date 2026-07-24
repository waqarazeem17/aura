import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'features/insights/screens/insights_screen.dart';
import 'features/library/screens/library_home_screen.dart';
import 'features/library/state/library_provider.dart';
import 'features/playback/state/playback_provider.dart';
import 'features/playback/widgets/mini_player.dart';
import 'features/playlists/screens/playlists_screen.dart';
import 'features/settings/screens/settings_screen.dart';
import 'features/shell/aura_nav_bar.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _tabs = [
    LibraryHomeScreen(),
    PlaylistsScreen(),
    InsightsScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LibraryProvider>().init();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Selector, not watch: playback notifies on every state change and we only
    // care whether the mini-player should exist at all.
    final hasQueue =
        context.select<PlaybackProvider, bool>((p) => p.hasQueue);
    return Scaffold(
      body: IndexedStack(index: _index, children: _tabs),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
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
          AuraNavBar(
            currentIndex: _index,
            onTap: (i) => setState(() => _index = i),
            items: const [
              AuraNavItem(Icons.library_music_outlined,
                  Icons.library_music, 'Library'),
              AuraNavItem(Icons.queue_music_outlined, Icons.queue_music,
                  'Playlists'),
              AuraNavItem(Icons.insights_outlined, Icons.insights_rounded,
                  'Insights'),
              AuraNavItem(
                  Icons.settings_outlined, Icons.settings, 'Settings'),
            ],
          ),
        ],
      ),
    );
  }
}
