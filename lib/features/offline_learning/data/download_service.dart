import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:retentio/utils/log.dart';

/// The Android foreground service that keeps the app's network on while decks
/// download and the app is not in front. Does nothing on other platforms.
class DownloadService {
  static final DownloadService instance = DownloadService();

  static const _channel = MethodChannel('srs.app.retentio/download_service');

  final ValueNotifier<bool> _running = ValueNotifier(false);
  var _users = 0;

  /// True while Android runs the service. It can end by itself, as Android 15
  /// and later limit its time per day.
  ValueListenable<bool> get running => _running;

  /// Asks for the service, until as many [stop] calls. Android starts it only
  /// while the app is in front.
  Future<void> start() async {
    if (++_users == 1) await _invoke('start');
  }

  Future<void> stop() async {
    if (--_users == 0) await _invoke('stop');
  }

  /// Asks again for a service that is wanted but not running, as after a
  /// refused start or the daily time limit.
  Future<void> restart() async {
    if (_users > 0 && !_running.value) await _invoke('start');
  }

  Future<void> _invoke(String method) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'running') _running.value = call.arguments as bool;
    });
    try {
      await _channel.invokeMethod<void>(method);
    } catch (e) {
      // Downloads still run, but pause when the app leaves the front.
      logger.w('Download service $method failed: $e');
    }
  }
}
