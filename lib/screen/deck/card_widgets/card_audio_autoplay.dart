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
    this.waitWhileCovered = false,
  });

  final List<Object> items;
  final Widget child;

  /// Whether a clip whose turn comes under a sheet or dialog plays once it
  /// closes, rather than staying silent.
  final bool waitWhileCovered;

  /// The item to play now, what to call once it has played, and how a tap ends
  /// the sequence.
  static ({
    Object? item,
    ValueChanged<Object> done,
    VoidCallback stop,
    ValueGetter<bool> stopped,
    bool waitWhileCovered,
  })
  of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_QueueScope>();
    final queue = scope?.queue;
    return (
      item: scope?.item,
      done: (item) => queue?._done(item),
      stop: () => queue?._stopped = true,
      stopped: () => queue?._stopped ?? false,
      waitWhileCovered: queue?.widget.waitWhileCovered ?? false,
    );
  }

  @override
  State<CardAudioAutoplayQueue> createState() => _CardAudioAutoplayQueueState();
}

class _CardAudioAutoplayQueueState extends State<CardAudioAutoplayQueue> {
  int _next = 0;

  /// Set by a tap. Keeps the target, so the tapped clip is not paused.
  bool _stopped = false;

  void _restart() {
    _next = 0;
    _stopped = false;
  }

  Object? get _item => _next < widget.items.length ? widget.items[_next] : null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!CardAudioAutoplayGate.of(context)) _restart();
  }

  @override
  void didUpdateWidget(CardAudioAutoplayQueue oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(widget.items, oldWidget.items)) _restart();
  }

  void _done(Object item) {
    if (mounted && identical(item, _item)) setState(() => _next++);
  }

  @override
  Widget build(BuildContext context) =>
      _QueueScope(item: _item, queue: this, child: widget.child);
}

class _QueueScope extends InheritedWidget {
  const _QueueScope({
    required this.item,
    required this.queue,
    required super.child,
  });

  final Object? item;
  final _CardAudioAutoplayQueueState queue;

  @override
  bool updateShouldNotify(_QueueScope oldWidget) =>
      !identical(item, oldWidget.item);
}
