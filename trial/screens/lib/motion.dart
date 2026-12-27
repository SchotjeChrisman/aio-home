import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// How everything that a finger lets go of comes to rest: quickly and without swinging.
final settling = SpringDescription.withDampingRatio(mass: 1, stiffness: 420, ratio: 1);

/// For what may show some joy, such as a lifted icon.
final lively = SpringDescription.withDampingRatio(mass: 1, stiffness: 520, ratio: 0.72);

const quick = Duration(milliseconds: 120);
const calm = Duration(milliseconds: 220);

/// Faster than this, in logical pixels a second, the direction decides and not the place.
const _flingSpeed = 350.0;

/// Something that opens from an edge of the screen and follows the finger: 0 is closed, 1 is open.
class Sheet extends ChangeNotifier {
  Sheet({required TickerProvider vsync, required this.opensUpwards})
    : position = AnimationController(vsync: vsync);

  final AnimationController position;
  final bool opensUpwards;

  /// How far a finger goes from closed to open.
  double way = 1;
  var _isOpen = false;

  /// Where it is, or is going to.
  bool get isOpen => _isOpen;

  /// The finger moved down by [distance], or up when that is negative.
  void drag(double distance) => position.value += _towardsOpen(distance) / way;

  /// The finger let go while it moved down with [speed].
  void letGo(double speed) {
    final towardsOpen = _towardsOpen(speed);
    final isFlung = towardsOpen.abs() > _flingSpeed;
    _settle(isOpen: isFlung ? towardsOpen > 0 : position.value > 0.5, speed: towardsOpen);
  }

  void open() => _settle(isOpen: true);

  void close() => _settle(isOpen: false);

  /// Without movement, for when nobody sees it.
  void closeUnseen() {
    _setOpen(false);
    position.value = 0;
  }

  void _settle({required bool isOpen, double speed = 0}) {
    final goal = isOpen ? 1.0 : 0.0;
    position.animateWith(SpringSimulation(settling, position.value, goal, speed / way, snapToEnd: true));
    _setOpen(isOpen);
  }

  void _setOpen(bool isOpen) {
    if (_isOpen == isOpen) return;
    _isOpen = isOpen;
    notifyListeners();
  }

  double _towardsOpen(double downwards) => opensUpwards ? -downwards : downwards;

  @override
  void dispose() {
    position.dispose();
    super.dispose();
  }
}

/// Scrolls a list inside a [Sheet]. At its end, pulling on towards closed moves the sheet instead.
class SheetScrollController extends ScrollController {
  SheetScrollController(this.sheet);

  final Sheet sheet;

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) =>
      _SheetScrollPosition(sheet: sheet, physics: physics, context: context, oldPosition: oldPosition);
}

class _SheetScrollPosition extends ScrollPositionWithSingleContext {
  _SheetScrollPosition({required this.sheet, required super.physics, required super.context, super.oldPosition});

  final Sheet sheet;
  var _isMovingSheet = false;

  @override
  void applyUserOffset(double delta) {
    final isPullingAtEnd = sheet.opensUpwards
        ? pixels <= minScrollExtent && delta > 0
        : pixels >= maxScrollExtent && delta < 0;
    if (!isPullingAtEnd && !(_isMovingSheet && sheet.position.value < 1)) return super.applyUserOffset(delta);
    _isMovingSheet = true;
    sheet.drag(delta);
  }

  @override
  void goBallistic(double velocity) {
    if (!_isMovingSheet) return super.goBallistic(velocity);
    _isMovingSheet = false;
    sheet.letGo(-velocity);
    super.goBallistic(0);
  }
}

/// Stretches at the end of a list, as Android does.
class StretchingScroll extends ScrollBehavior {
  const StretchingScroll();

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) =>
      StretchingOverscrollIndicator(axisDirection: details.direction, child: child);
}

/// Grows and fades in when it appears.
class Appearing extends StatelessWidget {
  const Appearing({super.key, required this.child, this.alignment = Alignment.center});

  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: calm,
    curve: Curves.easeOutCubic,
    builder: (context, progress, child) => Opacity(
      opacity: progress,
      child: Transform.scale(scale: 0.85 + 0.15 * progress, alignment: alignment, child: child),
    ),
    child: child,
  );
}
