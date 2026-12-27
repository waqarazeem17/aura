import 'package:flutter/foundation.dart';

/// Toggles the persistent bottom mini-player + nav bar. The expanded Now
/// Playing screen hides them since it's already a full-screen "player".
class ChromeVisibility extends ChangeNotifier {
  bool _visible = true;
  bool get visible => _visible;

  void hide() {
    if (!_visible) return;
    _visible = false;
    notifyListeners();
  }

  void show() {
    if (_visible) return;
    _visible = true;
    notifyListeners();
  }
}
