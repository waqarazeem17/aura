import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../../library/state/library_provider.dart';
import '../../playback/state/playback_provider.dart';
import '../data/download_history.dart';
import '../data/ytdlp.dart';
import '../screens/downloaded_video_player_screen.dart';
import 'download_store.dart';

/// Opens a saved download the right way for its media type.
///
/// Videos play in the dedicated video player; audio goes through Aura's global
/// playback queue so it keeps running in the background and shares the
/// mini-player, lock screen and notification with the rest of the library.
Future<void> playHistoryEntry(BuildContext context, HistoryEntry entry) async {
  if (entry.audio) {
    final playback = context.read<PlaybackProvider>();
    final library = context.read<LibraryProvider>();
    final song = _songFor(entry, library);
    await playback.playSongs([song],
        contextTitle: entry.title.isEmpty ? 'FetchTube' : entry.title);
    return;
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => DownloadedVideoPlayerScreen(entry: entry),
    ),
  );
}

/// Prefers the real MediaStore row when the downloaded track was indexed
/// (so artwork/album metadata shows up); otherwise builds a minimal SongModel
/// pointing at the saved content URI.
SongModel _songFor(HistoryEntry entry, LibraryProvider library) {
  final wanted = entry.filename.toLowerCase();
  final base = wanted.contains('.')
      ? wanted.substring(0, wanted.lastIndexOf('.'))
      : wanted;
  for (final song in library.songs) {
    final title = song.title.toLowerCase();
    if (title == entry.title.toLowerCase() || title == base) return song;
    final data = song.data.replaceAll('\\', '/').toLowerCase();
    if (data.endsWith('/$wanted') || data.endsWith('/$base')) return song;
  }
  // SongModel is a thin wrapper over a MediaStore-style map.
  final ext = entry.filename.contains('.')
      ? entry.filename.split('.').last.toLowerCase()
      : '';
  return SongModel({
    '_id': entry.id.hashCode & 0x7fffffff,
    '_data': entry.filename,
    '_uri': entry.uri,
    '_display_name': entry.filename,
    '_display_name_wo_ext': base,
    '_size': entry.bytes > 0 ? entry.bytes : 0,
    'title': entry.title,
    'artist': 'FetchTube',
    'album': 'Downloads',
    'duration': 0,
    'file_extension': ext,
  });
}

/// Opens a saved file in whatever app owns that type.
Future<void> openHistoryEntry(BuildContext context, HistoryEntry entry) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await openFile(entry.uri);
  } on YtDlpException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

/// Shares a saved file through the system share sheet.
Future<void> shareHistoryEntry(BuildContext context, HistoryEntry entry) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await shareFile(entry.uri);
  } on YtDlpException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

/// Confirms and renames a saved file in place.
Future<void> renameHistoryEntry(
  BuildContext context,
  HistoryEntry entry,
) async {
  final filename = entry.filename;
  final dot = filename.lastIndexOf('.');
  final ext = dot > 0 ? filename.substring(dot + 1) : '';
  final base = dot > 0 ? filename.substring(0, dot) : filename;
  final controller = TextEditingController(text: base);
  final newBase = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Rename'),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          suffixText: ext.isEmpty ? null : '.$ext',
        ),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (newBase == null || newBase.isEmpty || newBase == base) return;
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final store = context.read<DownloadStore>();
  final newFilename = ext.isEmpty ? newBase : '$newBase.$ext';
  final ok = await store.rename(entry, title: newBase, filename: newFilename);
  messenger.showSnackBar(SnackBar(
    content: Text(ok ? 'Renamed to $newFilename' : 'Could not rename this file.'),
  ));
}

/// Shows the metadata for a saved download.
Future<void> showHistoryInfo(BuildContext context, HistoryEntry entry) {
  final saved = '${entry.date}'.split('.').first;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('File information'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _InfoRow('Name', entry.filename),
            _InfoRow('Type', entry.audio ? 'Audio' : 'Video'),
            if (entry.quality != null && entry.quality!.isNotEmpty)
              _InfoRow('Quality', entry.quality!),
            if (entry.bytes > 0) _InfoRow('Size', formatBytes(entry.bytes)),
            _InfoRow('Saved', saved),
            _InfoRow(
              'Folder',
              'Download/FetchTube/${entry.audio ? 'Audio' : 'Video'}',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 74,
            child: Text(
              label,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Confirms and deletes a saved download + its history row.
Future<void> deleteHistoryEntry(
  BuildContext context,
  HistoryEntry entry,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete file?'),
      content: Text(entry.filename),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final ok = await context.read<DownloadStore>().deleteSaved(entry);
  messenger.showSnackBar(SnackBar(
    content: Text(ok
        ? 'Deleted ${entry.filename}'
        : 'File was already removed.'),
  ));
}
