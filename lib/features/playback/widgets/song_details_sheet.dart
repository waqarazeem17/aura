import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';

/// Bottom sheet with a song's file metadata.
Future<void> showSongDetails(BuildContext context, SongModel song) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      final rows = <(String, String)>[
        ('Title', song.title),
        ('Artist', song.artist ?? 'Unknown'),
        ('Album', song.album ?? 'Unknown'),
        ('Duration', _duration(song.duration)),
        ('Format', _format(song)),
        ('Size', _size(song.size)),
        ('Path', song.data),
      ];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Song details',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              for (final (label, value) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 84,
                        child: Text(label,
                            style: TextStyle(
                                fontSize: 13,
                                color: scheme.onSurfaceVariant)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(value,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w500)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

String _duration(int? ms) {
  if (ms == null || ms <= 0) return 'Unknown';
  final d = Duration(milliseconds: ms);
  final m = d.inMinutes.remainder(60).toString();
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:${m.padLeft(2, '0')}:$s' : '$m:$s';
}

String _format(SongModel song) {
  final ext = song.fileExtension;
  if (ext.isNotEmpty) return ext.toUpperCase();
  final dot = song.data.lastIndexOf('.');
  return dot >= 0 ? song.data.substring(dot + 1).toUpperCase() : 'Unknown';
}

String _size(int? bytes) {
  if (bytes == null || bytes <= 0) return 'Unknown';
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(unit == 0 ? 0 : 1)} ${units[unit]}';
}
