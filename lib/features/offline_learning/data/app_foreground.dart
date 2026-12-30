import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// True while the app may use the network: it is resumed, or [keptAlive] (the
/// download service) is true. Screen off and other background states are
/// false otherwise, so an in-flight download can tell a pause from a real
/// failure.
class AppForeground extends ValueNotifier<bool> with WidgetsBindingObserver {
  AppForeground({ValueListenable<bool>? keptAlive})
    : _keptAlive = keptAlive,
      _resumed = _isResumed(WidgetsBinding.instance.lifecycleState),
      super(false) {
    _update();
    WidgetsBinding.instance.addObserver(this);
    _keptAlive?.addListener(_update);
  }

  final ValueListenable<bool>? _keptAlive;
  bool _resumed;

  // Null: no lifecycle state reported yet, as at startup, where the app is
  // launching into the foreground. Counted as resumed so the first download
  // is not taken for paused.
  static bool _isResumed(AppLifecycleState? state) =>
      state == null || state == AppLifecycleState.resumed;

  void _update() => value = _resumed || (_keptAlive?.value ?? false);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = _isResumed(state);
    _update();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keptAlive?.removeListener(_update);
    super.dispose();
  }
}
