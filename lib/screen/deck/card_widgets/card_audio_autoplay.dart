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

/// The one audio item below it that autoplays. Matched by identity, since two
/// items can share a URL.
class CardAudioAutoplayTarget extends InheritedWidget {
  const CardAudioAutoplayTarget({
    super.key,
    required this.item,
    required super.child,
  });

  final Object? item;

  static Object? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CardAudioAutoplayTarget>()
      ?.item;

  @override
  bool updateShouldNotify(CardAudioAutoplayTarget oldWidget) =>
      !identical(item, oldWidget.item);
}
