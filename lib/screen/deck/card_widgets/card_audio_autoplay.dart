import 'package:flutter/foundation.dart';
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

/// Autoplays [items] below it one after another, starting over whenever the
/// gate reopens or the items change. Items are matched by identity, since two
/// can share a URL.
class CardAudioAutoplayQueue extends StatefulWidget {
  const CardAudioAutoplayQueue({
    super.key,
    required this.items,
    required this.child,
  });

  final List<Object> items;
  final Widget child;

  /// The item to play now, and what to call once it has played.
  static ({Object? item, ValueChanged<Object> done}) of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_QueueScope>();
    return (item: scope?.item, done: scope?.done ?? (_) {});
  }

  @override
  State<CardAudioAutoplayQueue> createState() => _CardAudioAutoplayQueueState();
}

class _CardAudioAutoplayQueueState extends State<CardAudioAutoplayQueue> {
  int _next = 0;

  Object? get _item => _next < widget.items.length ? widget.items[_next] : null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!CardAudioAutoplayGate.of(context)) _next = 0;
  }

  @override
  void didUpdateWidget(CardAudioAutoplayQueue oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(widget.items, oldWidget.items)) _next = 0;
  }

  void _done(Object item) {
    if (mounted && identical(item, _item)) setState(() => _next++);
  }

  @override
  Widget build(BuildContext context) =>
      _QueueScope(item: _item, done: _done, child: widget.child);
}

class _QueueScope extends InheritedWidget {
  const _QueueScope({
    required this.item,
    required this.done,
    required super.child,
  });

  final Object? item;
  final ValueChanged<Object> done;

  @override
  bool updateShouldNotify(_QueueScope oldWidget) =>
      !identical(item, oldWidget.item);
}
