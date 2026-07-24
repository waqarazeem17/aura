import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../library/state/library_provider.dart';
import '../state/settings_provider.dart';

class HiddenFoldersScreen extends StatelessWidget {
  const HiddenFoldersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final library = context.watch<LibraryProvider>();
    final hidden = settings.hiddenFolders.toSet();
    final folders = library.allFolders;

    return Scaffold(
      appBar: AppBar(title: const Text('Hidden folders')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Hidden folders are excluded everywhere in Aura. Use this to hide '
              'things like WhatsApp voice notes.',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: folders.isEmpty
                ? const Center(child: Text('No folders found.'))
                : ListView.builder(
                    itemCount: folders.length,
                    itemBuilder: (context, i) {
                      final folder = folders[i];
                      final isHidden = hidden.contains(folder);
                      final name = folder.split('/').last;
                      return SwitchListTile(
                        title: Text(name,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(folder,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        value: isHidden,
                        onChanged: (hide) async {
                          if (hide) {
                            await settings.addHiddenFolder(folder);
                          } else {
                            await settings.removeHiddenFolder(folder);
                          }
                          library.reapplyHiddenFilter();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
