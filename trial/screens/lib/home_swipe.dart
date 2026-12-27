import 'package:flutter/gestures.dart';

import 'motion.dart';

/// The sheet that a movement so far opens, if any: from [start], [moved] down (or up when
/// negative), in [time].
typedef FindSheet = Sheet? Function(Offset start, double moved, Duration time);

/// A vertical drag that only starts once it is clear which sheet it opens, because stroking
/// the tiger also goes up and down.
class HomeSwipeRecognizer extends VerticalDragGestureRecognizer {
  HomeSwipeRecognizer() {
    onlyAcceptDragOnThreshold = true;
  }

  late FindSheet findSheet;
  Sheet? sheet;
  var _start = Offset.zero;
  var _startedAt = Duration.zero;
  var _now = Duration.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _start = event.position;
    _startedAt = event.timeStamp;
    _now = event.timeStamp;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    _now = event.timeStamp;
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(PointerDeviceKind pointerDeviceKind, double? deviceTouchSlop) {
    if (!super.hasSufficientGlobalDistanceToAccept(pointerDeviceKind, deviceTouchSlop)) return false;
    sheet = findSheet(_start, globalDistanceMoved, _now - _startedAt);
    return sheet != null;
  }
}
