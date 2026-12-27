import 'package:flutter/foundation.dart';

/// Whether the bottom tab bar is tucked away, leaving just the mini-player
/// pinned to the bottom. Purely a UI convenience — not persisted, resets to
/// expanded on next launch.
class NavBarCollapse extends ChangeNotifier {
  bool _collapsed = false;
  bool get collapsed => _collapsed;

  void toggle() {
    _collapsed = !_collapsed;
    notifyListeners();
  }
}
