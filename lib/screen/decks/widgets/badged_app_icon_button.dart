import 'package:flutter/material.dart';
import 'package:retentio/widgets/app_icon_button.dart';

/// [AppIconButton] on a card, with an optional dot on the icon's corner.
class BadgedAppIconButton extends StatelessWidget {
  const BadgedAppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.showBadge,
    this.size = 18,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool showBadge;
  final double size;

  static const double _badgeSize = 9;
  static const double _badgeOffset = -2;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppIconButton(
      icon: icon,
      iconWidget: showBadge
          ? Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: size),
                Positioned(
                  top: _badgeOffset,
                  right: _badgeOffset,
                  child: Container(
                    width: _badgeSize,
                    height: _badgeSize,
                    decoration: BoxDecoration(
                      color: scheme.error,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: scheme.surfaceContainerHighest,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : null,
      tooltip: tooltip,
      variant: AppIconButtonVariant.subtle,
      size: size,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      onPressed: onPressed,
    );
  }
}
