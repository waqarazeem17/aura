import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  final OnAudioQuery _audioQuery = OnAudioQuery();

  Future<bool> hasAudioPermission() => _audioQuery.permissionsStatus();

  /// Requests audio-read permission. Returns true if granted.
  Future<bool> requestAudioPermission() async {
    if (await _audioQuery.permissionsStatus()) return true;
    return _audioQuery.permissionsRequest();
  }

  /// Notification permission is only meaningful on Android 13+. Non-blocking:
  /// playback still works without it, just no lock-screen controls.
  Future<bool> requestNotificationPermission() async {
    final status = await Permission.notification.request();
    return status.isGranted;
  }

  Future<void> openSettings() => openAppSettings();
}
