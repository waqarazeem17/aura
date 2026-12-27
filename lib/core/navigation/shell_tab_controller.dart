import 'package:flutter/foundation.dart';

/// Which bottom-nav tab [HomeShell] shows. Lives above the shell so the
/// persistent nav bar — rendered once, outside any pushed sub-screen — can
/// drive tab selection from wherever the user currently is in the app.
class ShellTabController extends ChangeNotifier {
  int _index = 0;
  int get index => _index;

  void setIndex(int i) {
    if (_index == i) return;
    _index = i;
    notifyListeners();
  }
}
