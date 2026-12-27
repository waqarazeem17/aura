import 'dart:async';

import 'package:flutter/foundation.dart';

/// Pauses playback after a chosen duration. Ticks once a second so the UI can
/// show a live countdown.
class SleepTimer extends ChangeNotifier {
  SleepTimer(this._onElapsed);

  final VoidCallback _onElapsed;
  Timer? _ticker;
  Duration _remaining = Duration.zero;

  bool get isActive => _ticker != null;
  Duration get remaining => _remaining;

  void start(Duration duration) {
    cancel();
    _remaining = duration;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _remaining -= const Duration(seconds: 1);
      if (_remaining <= Duration.zero) {
        cancel();
        _onElapsed();
      }
      notifyListeners();
    });
    notifyListeners();
  }

  void cancel() {
    _ticker?.cancel();
    _ticker = null;
    _remaining = Duration.zero;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
