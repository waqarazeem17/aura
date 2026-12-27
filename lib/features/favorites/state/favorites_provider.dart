import 'package:flutter/foundation.dart';

import '../../../core/storage/hive_boxes.dart';

/// Liked songs, stored as a set of song ids in Hive. Insertion order is
/// preserved so the Liked Songs list shows newest-liked first.
class FavoritesProvider extends ChangeNotifier {
  FavoritesProvider() {
    _ids = HiveBoxes.favoritesBox.values.toList();
  }

  late List<int> _ids;

  /// Re-read from storage (e.g. after a backup restore).
  void reload() {
    _ids = HiveBoxes.favoritesBox.values.toList();
    notifyListeners();
  }

  /// Newest first — most recently liked at the top.
  List<int> get ids => _ids.reversed.toList();
  int get count => _ids.length;
  bool isFavorite(int songId) => _ids.contains(songId);

  Future<void> toggle(int songId) async {
    final box = HiveBoxes.favoritesBox;
    if (_ids.contains(songId)) {
      _ids.remove(songId);
      final key = box.keys.firstWhere((k) => box.get(k) == songId,
          orElse: () => null);
      if (key != null) await box.delete(key);
    } else {
      _ids.add(songId);
      await box.add(songId);
    }
    notifyListeners();
  }
}
