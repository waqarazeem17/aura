import 'package:flutter/foundation.dart';

import '../../../core/storage/hive_boxes.dart';

/// Recently used search terms, most recent first.
class RecentSearches extends ChangeNotifier {
  RecentSearches() {
    _terms = HiveBoxes.recentSearchBox.values.toList().reversed.toList();
  }

  static const _max = 8;

  late List<String> _terms;
  List<String> get terms => _terms;

  void reload() {
    _terms = HiveBoxes.recentSearchBox.values.toList().reversed.toList();
    notifyListeners();
  }

  Future<void> add(String raw) async {
    final term = raw.trim();
    if (term.isEmpty) return;
    final box = HiveBoxes.recentSearchBox;
    // Drop any existing copy so re-searching promotes it to the top.
    for (final key in box.keys.toList()) {
      if ((box.get(key) ?? '').toLowerCase() == term.toLowerCase()) {
        await box.delete(key);
      }
    }
    await box.add(term);
    while (box.length > _max) {
      await box.delete(box.keys.first);
    }
    _terms = box.values.toList().reversed.toList();
    notifyListeners();
  }

  Future<void> remove(String term) async {
    final box = HiveBoxes.recentSearchBox;
    for (final key in box.keys.toList()) {
      if (box.get(key) == term) await box.delete(key);
    }
    _terms = box.values.toList().reversed.toList();
    notifyListeners();
  }

  Future<void> clear() async {
    await HiveBoxes.recentSearchBox.clear();
    _terms = [];
    notifyListeners();
  }
}
