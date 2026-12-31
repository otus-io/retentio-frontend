import 'package:flutter/widgets.dart';

/// Allows the audio below it to play by itself. Nested gates must all allow it,
/// and without any gate nothing autoplays.
class CardAudioAutoplayGate extends StatelessWidget {
  const CardAudioAutoplayGate({
    super.key,
    required this.allow,
    required this.child,
  });

  final bool allow;
  final Widget child;

  static bool? _maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GateScope>()?.allow;

  static bool of(BuildContext context) => _maybeOf(context) ?? false;

  @override
  Widget build(BuildContext context) =>
      _GateScope(allow: allow && (_maybeOf(context) ?? true), child: child);
}

class _GateScope extends InheritedWidget {
  const _GateScope({required this.allow, required super.child});

  final bool allow;

  @override
  bool updateShouldNotify(_GateScope oldWidget) => allow != oldWidget.allow;
}

/// The one clip below it that autoplays.
class CardAudioAutoplayTarget extends InheritedWidget {
  const CardAudioAutoplayTarget({
    super.key,
    required this.url,
    required super.child,
  });

  final String? url;

  static String? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CardAudioAutoplayTarget>()
      ?.url;

  @override
  bool updateShouldNotify(CardAudioAutoplayTarget oldWidget) =>
      url != oldWidget.url;
}
