import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/widgets/app_icon_button.dart';
import 'package:retentio/widgets/dismiss_keyboard_on_tap.dart';

const double _kSheetTopRadius = 20;
const double _kSheetHandleWidth = 40;
const double _kSheetHandleHeight = 4;
const double _kSheetHandleRadius = 2;
const double _kSheetHorizontalPadding = 20;
const double _kSheetTopPadding = 16;
const double _kSheetBottomPadding = 20;
const double _kSheetHandleBottomMargin = 20;
const double _kSheetTitleGapFullScreen = 28;
const double _kSheetTitleGapDraggable = 48;
const double _kSheetTitleGapCompact = 20;
const double _kSheetHandleOpacity = 0.6;
const double _kSheetBarrierOpacity = 0.44;
const double _kSheetPullToDismissDistance = 80;

Future<T?> showCommonBottomSheet<T>({
  required BuildContext context,
  required Widget child,
  Color? backgroundColor,
  String? barrierLabel,
  double? elevation,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  Color? barrierColor,
  bool isScrollControlled = true,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  RouteSettings? routeSettings,
  AnimationController? transitionAnimationController,
  Offset? anchorPoint,
  AnimationStyle? sheetAnimationStyle,
  bool? requestFocus,
  String? title,
  double initialChildSize = 0.6,
  double minChildSize = 0.5,
  double maxChildSize = 0.8,

  /// Fills the viewport (create/edit deck, long forms). User can drag down to [minChildSize].
  bool fullScreen = false,

  /// For a [fullScreen] child with a [PopScope]: header drags ask it before closing, where the
  /// sheet's own drag would close without asking. The sheet then does not follow the finger.
  bool dragAsksPopScope = false,

  /// When true, the sheet sizes to fill its parent; use with tall [initialChildSize] / [fullScreen].
  bool expandSheet = false,

  /// Short forms (e.g. create tag): size to content and lift above the keyboard
  /// so actions like Cancel stay visible without using [DraggableScrollableSheet].
  bool liftWithKeyboard = false,
}) {
  final resolvedInitial = fullScreen ? 1.0 : initialChildSize;
  final resolvedMax = fullScreen ? 1.0 : maxChildSize;
  final resolvedMin = fullScreen ? 1.0 : minChildSize;
  final resolvedExpand = fullScreen || expandSheet;
  // Full-screen sheets paint edge-to-edge; SafeArea is applied inside the
  // surface so the home-indicator region is not left as blank barrier.
  final resolvedUseSafeArea = fullScreen ? false : useSafeArea;
  final resolvedShowHandle = showDragHandle ?? enableDrag;
  final resolvedSheetAnimationStyle = sheetAnimationStyle;
  final headerDragPops = fullScreen && enableDrag && dragAsksPopScope;
  final resolvedBackgroundColor = liftWithKeyboard
      ? (backgroundColor ?? Colors.transparent)
      : fullScreen
      ? (backgroundColor ?? Theme.of(context).colorScheme.surface)
      : backgroundColor;

  return showModalBottomSheet<T>(
    context: context,
    builder: (context) {
      final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final titleStyle = theme.textTheme.titleLarge;
      final handleColor = scheme.outline.withValues(
        alpha: _kSheetHandleOpacity,
      );
      final handle = Center(
        child: Container(
          key: const Key('sheet_drag_handle'),
          width: _kSheetHandleWidth,
          height: _kSheetHandleHeight,
          margin: const EdgeInsets.only(bottom: _kSheetHandleBottomMargin),
          decoration: BoxDecoration(
            color: handleColor,
            borderRadius: BorderRadius.circular(_kSheetHandleRadius),
          ),
        ),
      );
      // Outer inset lifts the sheet above the keyboard without shrinking a
      // DraggableScrollableSheet (these paths have none).
      if (fullScreen) {
        return _fullScreenSheetLayout(
          context: context,
          keyboardBottom: keyboardBottom,
          scheme: scheme,
          titleStyle: titleStyle,
          handle: handle,
          resolvedShowHandle: resolvedShowHandle,
          title: title,
          enableDrag: enableDrag,
          headerDragPops: headerDragPops,
          child: child,
        );
      }

      // Short forms (create tag): content-sized sheet that lifts with keyboard
      // so Save/Cancel stay visible above the keys.
      if (liftWithKeyboard) {
        return _liftWithKeyboardSheetLayout(
          context: context,
          keyboardBottom: keyboardBottom,
          scheme: scheme,
          titleStyle: titleStyle,
          handle: handle,
          resolvedShowHandle: resolvedShowHandle,
          title: title,
          isDismissible: isDismissible,
          child: child,
        );
      }

      // Avoid shrinking DraggableScrollableSheet when the keyboard opens (iOS):
      // that combination can pop the modal. Apply inset as scroll padding so
      // content can scroll above the keys without changing sheet maxHeight.
      return _draggableSheetLayout(
        keyboardBottom: keyboardBottom,
        scheme: scheme,
        titleStyle: titleStyle,
        handle: handle,
        resolvedShowHandle: resolvedShowHandle,
        title: title,
        resolvedInitial: resolvedInitial,
        resolvedMin: resolvedMin,
        resolvedMax: resolvedMax,
        resolvedExpand: resolvedExpand,
        child: child,
      );
    },

    // Compact lift sheets size to content; keep the modal chrome transparent so
    // the dimmed barrier shows above the card (not a full-height white panel).
    backgroundColor: resolvedBackgroundColor,
    barrierLabel: barrierLabel,
    elevation: liftWithKeyboard ? 0 : elevation,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(_kSheetTopRadius),
      ),
    ),
    clipBehavior: liftWithKeyboard ? Clip.none : clipBehavior,
    constraints: constraints,
    barrierColor:
        barrierColor ??
        Theme.of(
          context,
        ).colorScheme.scrim.withValues(alpha: _kSheetBarrierOpacity),
    isScrollControlled: isScrollControlled,
    useRootNavigator: useRootNavigator,
    isDismissible: isDismissible,
    enableDrag: enableDrag && !headerDragPops,
    useSafeArea: resolvedUseSafeArea,
    transitionAnimationController: transitionAnimationController,
    sheetAnimationStyle: resolvedSheetAnimationStyle,
    routeSettings: routeSettings,
    anchorPoint: anchorPoint,
    requestFocus: requestFocus,
  );
}

Widget _fullScreenSheetLayout({
  required BuildContext context,
  required double keyboardBottom,
  required ColorScheme scheme,
  required TextStyle? titleStyle,
  required Widget handle,
  required bool resolvedShowHandle,
  required String? title,
  required bool enableDrag,
  required bool headerDragPops,
  required Widget child,
}) {
  var headerDrag = 0.0;
  final screenHeight = MediaQuery.sizeOf(context).height;
  final sheetHeight = (screenHeight - keyboardBottom).clamp(0.0, screenHeight);
  return Padding(
    padding: EdgeInsets.only(bottom: keyboardBottom),
    child: SizedBox(
      height: sheetHeight,
      width: MediaQuery.sizeOf(context).width,
      child: Material(
        color: scheme.surface,
        child: SafeArea(
          child: DismissKeyboardOnTap(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header stays outside the scroll view so dragging it always
                // reaches the sheet's drag-to-dismiss, even on long forms.
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: headerDragPops
                      ? (_) => headerDrag = 0
                      : null,
                  onVerticalDragUpdate: headerDragPops
                      ? (d) => headerDrag += d.delta.dy
                      : null,
                  onVerticalDragEnd: headerDragPops
                      ? (_) {
                          if (headerDrag > _kSheetPullToDismissDistance) {
                            Navigator.of(context).maybePop();
                          }
                        }
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: _kSheetHorizontalPadding,
                      top: _kSheetTopPadding,
                      right: _kSheetHorizontalPadding,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (resolvedShowHandle) handle,
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            if (title != null && title.isNotEmpty)
                              Padding(
                                // Keeps a long title clear of the close button.
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kMinInteractiveDimension,
                                ),
                                child: Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  style: titleStyle,
                                ),
                              ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: AppIconButton(
                                key: const Key('sheet_close_button'),
                                icon: LucideIcons.x,
                                tooltip: MaterialLocalizations.of(
                                  context,
                                ).closeButtonTooltip,
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: NotificationListener<ScrollUpdateNotification>(
                    onNotification: enableDrag
                        ? (n) => _popOnPullDownPastTop(context, n)
                        : null,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(
                        left: _kSheetHorizontalPadding,
                        top: _kSheetTitleGapFullScreen,
                        right: _kSheetHorizontalPadding,
                        bottom: _kSheetBottomPadding,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [child],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// iOS bouncing scroll keeps downward drags on overflowing content, so the
/// sheet never sees them; dismiss once the user pulls past the top instead.
bool _popOnPullDownPastTop(
  BuildContext context,
  ScrollUpdateNotification notification,
) {
  final pulledPastTop =
      notification.dragDetails != null &&
      // Only the form itself, not a table or text box scrolling inside it.
      notification.depth == 0 &&
      notification.metrics.pixels < -_kSheetPullToDismissDistance;
  // isCurrent guards against popping the page underneath on later updates.
  if (pulledPastTop && (ModalRoute.of(context)?.isCurrent ?? false)) {
    Navigator.of(context).maybePop();
  }
  return false;
}

Widget _liftWithKeyboardSheetLayout({
  required BuildContext context,
  required double keyboardBottom,
  required ColorScheme scheme,
  required TextStyle? titleStyle,
  required Widget handle,
  required bool resolvedShowHandle,
  required String? title,
  required bool isDismissible,
  required Widget child,
}) {
  // Modal route uses an opaque hit target for the full viewport, so taps
  // on the dimmed area never reach the barrier — dismiss explicitly.
  return Padding(
    padding: EdgeInsets.only(bottom: keyboardBottom),
    child: Stack(
      children: [
        if (isDismissible)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
            ),
          ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: scheme.surface,
            elevation: 6,
            shadowColor: scheme.shadow,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(_kSheetTopRadius),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: RepaintBoundary(
              child: DismissKeyboardOnTap(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(
                    left: _kSheetHorizontalPadding,
                    top: _kSheetTopPadding,
                    right: _kSheetHorizontalPadding,
                    bottom: _kSheetBottomPadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (resolvedShowHandle) handle,
                      if (title != null && title.isNotEmpty)
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: titleStyle,
                        ),
                      const SizedBox(height: _kSheetTitleGapCompact),
                      child,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _draggableSheetLayout({
  required double keyboardBottom,
  required ColorScheme scheme,
  required TextStyle? titleStyle,
  required Widget handle,
  required bool resolvedShowHandle,
  required String? title,
  required double resolvedInitial,
  required double resolvedMin,
  required double resolvedMax,
  required bool resolvedExpand,
  required Widget child,
}) {
  return DraggableScrollableSheet(
    initialChildSize: resolvedInitial,
    minChildSize: resolvedMin,
    maxChildSize: resolvedMax,
    expand: resolvedExpand,
    builder: (context, scrollController) {
      return ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(_kSheetTopRadius),
        ),
        child: Material(
          color: scheme.surface,
          child: RepaintBoundary(
            child: Scrollbar(
              controller: scrollController,
              thumbVisibility: true,
              child: DismissKeyboardOnTap(
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: _kSheetHorizontalPadding,
                      top: _kSheetTopPadding,
                      right: _kSheetHorizontalPadding,
                      bottom: _kSheetBottomPadding + keyboardBottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        // Drag indicator.
                        if (resolvedShowHandle) handle,
                        Center(
                          child: Text(
                            title ?? '',
                            textAlign: TextAlign.center,
                            style: titleStyle,
                          ),
                        ),
                        const SizedBox(height: _kSheetTitleGapDraggable),
                        child,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
