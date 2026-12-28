import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../core/storage/hive_boxes.dart';
import '../playlists/models/playlist.dart';
import '../settings/models/theme_settings.dart';

/// Serializes all user data to a single JSON file and restores it. Everything
/// lives in Hive, so this is just a read/write of every box — no per-feature
/// backup code to keep in sync.
class BackupService {
  static const _version = 1;

  Map<String, dynamic> _snapshot() {
    return {
      'version': _version,
      'exportedAt': DateTime.now().toIso8601String(),
      'playlists': [
        for (final p in HiveBoxes.playlistBox.values)
          {
            'id': p.id,
            'name': p.name,
            'songIds': p.songIds,
            // JSON keys must be strings; song ids are re-parsed on import.
            'repeatCounts':
                p.repeatCounts.map((k, v) => MapEntry(k.toString(), v)),
          }
      ],
      'favorites': HiveBoxes.favoritesBox.values.toList(),
      'hiddenFolders': HiveBoxes.hiddenFolderBox.values.toList(),
      'recentSearches': HiveBoxes.recentSearchBox.values.toList(),
      'playHistory': HiveBoxes.playHistoryBox.values.toList(),
      'settings': {
        'sortField':
            HiveBoxes.settingsBox.get(HiveBoxes.sortFieldKey, defaultValue: 0),
        'sortAscending': HiveBoxes.settingsBox
            .get(HiveBoxes.sortAscKey, defaultValue: true),
        'isDark': _theme?.isDark,
        'accentIndex': _theme?.accentIndex,
        'dlVideoQuality':
            HiveBoxes.settingsBox.get('dlVideoQuality', defaultValue: 'best'),
        'dlAudioQuality':
            HiveBoxes.settingsBox.get('dlAudioQuality', defaultValue: 'original'),
        'dlWifiOnly':
            HiveBoxes.settingsBox.get('dlWifiOnly', defaultValue: false),
        'dlAutoRetry':
            HiveBoxes.settingsBox.get('dlAutoRetry', defaultValue: true),
        'dlNotifyOnComplete': HiveBoxes.settingsBox
            .get('dlNotifyOnComplete', defaultValue: true),
        'dlConcurrent': HiveBoxes.settingsBox.get('dlConcurrent', defaultValue: 3),
      },
    };
  }

  ThemeSettings? get _theme {
    final v = HiveBoxes.settingsBox.get(HiveBoxes.themeSettingsKey);
    return v is ThemeSettings ? v : null;
  }

  /// Writes the backup and lets the user choose where to save it.
  /// Returns the saved path, or null if they cancelled.
  Future<String?> export() async {
    final json = const JsonEncoder.withIndent('  ').convert(_snapshot());
    final bytes = Uint8List.fromList(utf8.encode(json));
    final stamp = DateTime.now()
        .toIso8601String()
        .substring(0, 10); // yyyy-mm-dd
    return FilePicker.saveFile(
      dialogTitle: 'Save Aura backup',
      fileName: 'aura_backup_$stamp.json',
      bytes: bytes,
    );
  }

  /// Lets the user pick a backup file and restores it. Returns a summary, or
  /// throws [FormatException] if the file isn't a valid Aura backup.
  Future<RestoreSummary> import() async {
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Choose an Aura backup',
      type: FileType.any,
      withData: true,
    );
    final file = picked?.files.firstOrNull;
    final bytes = file?.bytes;
    if (bytes == null) throw const _Cancelled();

    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map || data['version'] is! int) {
      throw const FormatException('Not an Aura backup file.');
    }
    return _restore(Map<String, dynamic>.from(data));
  }

  Future<RestoreSummary> _restore(Map<String, dynamic> data) async {
    // Playlists — replace wholesale.
    final playlistBox = HiveBoxes.playlistBox;
    await playlistBox.clear();
    var playlists = 0;
    for (final raw in (data['playlists'] as List? ?? [])) {
      final p = Map<String, dynamic>.from(raw);
      final repeat = <int, int>{};
      (p['repeatCounts'] as Map?)?.forEach((k, v) {
        final id = int.tryParse('$k');
        if (id != null && v is int) repeat[id] = v;
      });
      final playlist = Playlist(
        id: '${p['id']}',
        name: '${p['name']}',
        songIds: [for (final s in (p['songIds'] as List? ?? [])) s as int],
        repeatCounts: repeat,
      );
      await playlistBox.put(playlist.id, playlist);
      playlists++;
    }

    await _replaceInts(HiveBoxes.favoritesBox, data['favorites']);
    await _replaceStrings(HiveBoxes.hiddenFolderBox, data['hiddenFolders']);
    await _replaceStrings(HiveBoxes.recentSearchBox, data['recentSearches']);
    await _replaceStrings(HiveBoxes.playHistoryBox, data['playHistory']);

    final settings = data['settings'];
    if (settings is Map) {
      if (settings['sortField'] is int) {
        await HiveBoxes.settingsBox
            .put(HiveBoxes.sortFieldKey, settings['sortField']);
      }
      if (settings['sortAscending'] is bool) {
        await HiveBoxes.settingsBox
            .put(HiveBoxes.sortAscKey, settings['sortAscending']);
      }
      if (settings['isDark'] is bool || settings['accentIndex'] is int) {
        await HiveBoxes.settingsBox.put(
          HiveBoxes.themeSettingsKey,
          ThemeSettings(
            isDark: settings['isDark'] as bool? ?? true,
            accentIndex: settings['accentIndex'] as int? ?? 0,
          ),
        );
      }
      for (final key in const [
        'dlVideoQuality',
        'dlAudioQuality',
      ]) {
        if (settings[key] is String) {
          await HiveBoxes.settingsBox.put(key, settings[key]);
        }
      }
      for (final key in const [
        'dlWifiOnly',
        'dlAutoRetry',
        'dlNotifyOnComplete',
      ]) {
        if (settings[key] is bool) {
          await HiveBoxes.settingsBox.put(key, settings[key]);
        }
      }
      if (settings['dlConcurrent'] is int) {
        await HiveBoxes.settingsBox.put(
          'dlConcurrent',
          (settings['dlConcurrent'] as int).clamp(1, 3),
        );
      }
    }

    return RestoreSummary(
      playlists: playlists,
      favorites: (data['favorites'] as List? ?? []).length,
      historyEntries: (data['playHistory'] as List? ?? []).length,
    );
  }

  Future<void> _replaceInts(dynamic box, dynamic list) async {
    await box.clear();
    for (final v in (list as List? ?? [])) {
      if (v is int) await box.add(v);
    }
  }

  Future<void> _replaceStrings(dynamic box, dynamic list) async {
    await box.clear();
    for (final v in (list as List? ?? [])) {
      await box.add('$v');
    }
  }
}

class RestoreSummary {
  const RestoreSummary({
    required this.playlists,
    required this.favorites,
    required this.historyEntries,
  });
  final int playlists;
  final int favorites;
  final int historyEntries;
}

/// Thrown when the user backs out of the file picker — not a real error.
class _Cancelled implements Exception {
  const _Cancelled();
}

bool isCancelled(Object e) => e is _Cancelled;
