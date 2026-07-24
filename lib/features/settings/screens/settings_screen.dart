import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../library/state/library_provider.dart';
import '../state/settings_provider.dart';
import 'hidden_folders_screen.dart';
import 'theme_picker_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Theme & color'),
            subtitle: Text(
                '${settings.isDark ? 'Dark' : 'Light'} · ${settings.accent.label}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const ThemePickerScreen(),
            )),
          ),
          ListTile(
            leading: const Icon(Icons.refresh_rounded),
            title: const Text('Rescan library'),
            subtitle: const Text('Look for new music on this device'),
            onTap: () {
              context.read<LibraryProvider>().scan();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Scanning your library…')),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.folder_off_outlined),
            title: const Text('Hidden folders'),
            subtitle: Text(settings.hiddenFolders.isEmpty
                ? 'None hidden'
                : '${settings.hiddenFolders.length} hidden'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const HiddenFoldersScreen(),
            )),
          ),
          AboutListTile(
            icon: const Icon(Icons.info_outline),
            applicationName: 'Aura',
            applicationVersion: '1.0.0',
            applicationLegalese: 'Made by Waqar Azeem',
            aboutBoxChildren: const [
              SizedBox(height: 12),
              Text('A modern, offline music player.'),
            ],
            child: const Text('About Aura'),
          ),
          const SizedBox(height: 40),
          const _MadeBy(),
        ],
      ),
    );
  }
}

class _MadeBy extends StatelessWidget {
  const _MadeBy();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        children: [
          Container(
            width: 32,
            height: 3,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Made by',
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 3,
              fontWeight: FontWeight.w300,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 6),
          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: [
                scheme.onSurface,
                scheme.primary,
              ],
            ).createShader(bounds),
            child: const Text(
              'Waqar Azeem',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w300,
                fontStyle: FontStyle.italic,
                letterSpacing: 1.2,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
