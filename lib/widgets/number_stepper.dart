import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/widgets/app_icon_button.dart';
import 'package:retentio/widgets/app_input.dart';

const Duration _kRepeatInterval = Duration(milliseconds: 100);
const int _kRepeatsBeforeFast = 10;
const int _kFastStep = 10;

/// A number between − and + buttons that can also be typed. Holding a button
/// keeps changing the number, faster after a second.
class NumberStepper extends StatefulWidget {
  const NumberStepper({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  State<NumberStepper> createState() => _NumberStepperState();
}

class _NumberStepperState extends State<NumberStepper> {
  late final _controller = TextEditingController(text: '${widget.value}');
  final _focusNode = FocusNode();
  Timer? _repeat;
  bool _touching = false;

  /// What an emptied box goes back to: deleting "20" passes through "2".
  late int _fallback = widget.value;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      _fallback = widget.value;
      if (!_focusNode.hasFocus) _controller.text = '${widget.value}';
    });
  }

  @override
  void didUpdateWidget(NumberStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus) _controller.text = '${widget.value}';
  }

  @override
  void dispose() {
    _repeat?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _type(String text) {
    // Japanese and Arabic keyboards can type their own digits.
    final ascii = text.replaceAllMapped(
      RegExp('[\uFF10-\uFF19\u0660-\u0669]'),
      (m) => '${m[0]!.codeUnitAt(0) & 0xF}',
    );
    final typed = int.tryParse(ascii) ?? _fallback;
    widget.onChanged(typed.clamp(widget.min, widget.max));
  }

  void _step(int delta) {
    final next = (widget.value + delta).clamp(widget.min, widget.max);
    _fallback = next;
    _controller.text = '$next';
    widget.onChanged(next);
  }

  void _stopRepeat() {
    _touching = false;
    _repeat?.cancel();
  }

  void _startRepeat(int direction) {
    _repeat?.cancel();
    _step(direction);
    // A screen reader's long press has no touch whose end could stop it.
    if (!_touching) return;
    _repeat = Timer.periodic(_kRepeatInterval, (timer) {
      _step(direction * (timer.tick > _kRepeatsBeforeFast ? _kFastStep : 1));
    });
  }

  Widget _button(IconData icon, String tooltip, int direction) {
    final atEnd = widget.value == (direction < 0 ? widget.min : widget.max);
    return Listener(
      onPointerDown: (_) => _touching = true,
      onPointerUp: (_) => _stopRepeat(),
      onPointerCancel: (_) => _stopRepeat(),
      child: AppIconButton(
        icon: icon,
        tooltip: tooltip,
        outlined: true,
        onPressed: atEnd ? null : () => _step(direction),
        onLongPress: atEnd ? null : () => _startRepeat(direction),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(LucideIcons.minus, loc.decrease, -1),
        const SizedBox(width: 8),
        SizedBox(
          width: 72,
          child: AppInput(
            controller: _controller,
            focusNode: _focusNode,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: '${widget.max}'.length,
            selectAllOnFocus: true,
            onChanged: _type,
            decorationBuilder: (d) => d.copyWith(counterText: ''),
          ),
        ),
        const SizedBox(width: 8),
        _button(LucideIcons.plus, loc.increase, 1),
      ],
    );
  }
}
