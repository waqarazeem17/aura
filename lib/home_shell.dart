import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/navigation/shell_tab_controller.dart';
import 'features/insights/screens/insights_screen.dart';
import 'features/library/screens/library_home_screen.dart';
import 'features/library/state/library_provider.dart';
import 'features/playlists/screens/playlists_screen.dart';
import 'features/settings/screens/settings_screen.dart';

/// The four main tabs. The persistent bottom nav + mini-player live in
/// [AppShellChrome] (wrapping the whole app), not here — so they stay put
/// under any screen pushed on top of a tab.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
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
    final index = context.watch<ShellTabController>().index;
    return IndexedStack(index: index, children: _tabs);
  }
}
