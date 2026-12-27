import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'home_layout.dart';
import 'home_model.dart';
import 'item_tile.dart';
import 'motion.dart';
import 'stage.dart';

const _holdTime = Duration(milliseconds: 350);
const _liftedScale = 1.14;

/// Moved this far, the finger wants to carry the item and not to see its menu.
const _menuDistance = 14.0;

/// Holding the tile shows the item's menu, and moving on carries the item. Let go anywhere,
/// the item glides from the finger to its place.
class Carry extends StatefulWidget {
  const Carry({super.key, required this.item, required this.shelf, required this.child});

  final GridItem item;
  final Shelf shelf;
  final Widget child;

  @override
  State<Carry> createState() => _CarryState();
}

class _CarryState extends State<Carry> with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  /// From 1, where the finger let go, to 0, at its place.
  late final _distance = AnimationController.unbounded(vsync: this, value: 0);
  Landing? _landing;
  var _from = Offset.zero;
  var _isPlaceKnown = true;
  var _isCarried = false;
  var _moved = 0.0;

  /// A list may not throw the tile away while its item is under the finger.
  @override
  bool get wantKeepAlive => _isCarried;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final landing = HomeScope.of(context).landing;
    if (landing == null || landing == _landing) return;
    if (landing.key == widget.item.key && landing.shelf == widget.shelf) _land(landing);
  }

  void _land(Landing landing) {
    _landing = landing;
    _isPlaceKnown = false;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _distance.stop();
      _distance.value = 0;
      setState(() {
        _isPlaceKnown = true;
        _from = landing.middle - placeOf(context).center;
      });
      _distance.animateWith(SpringSimulation(settling, 1, 0, 0, snapToEnd: true));
    });
  }

  @override
  void dispose() {
    _distance.dispose();
    super.dispose();
  }

  void _onStart(Size size) {
    final stage = HomeScope.stageOf(context);
    _moved = 0;
    _isCarried = true;
    updateKeepAlive();
    stage.menu.value = ItemMenuRequest(item: widget.item, shelf: widget.shelf, place: iconPlace(context));
    HomeScope.of(context).pickUp(Carried(widget.item, widget.shelf, size: size));
  }

  void _onMove(DragUpdateDetails details) {
    _moved += details.delta.distance;
    final stage = HomeScope.stageOf(context)..carrying = details.globalPosition;
    final menu = stage.menu;
    if (_moved > _menuDistance && menu.value != null) menu.value = null;
  }

  void _onEnd(Offset middle) {
    _isCarried = false;
    updateKeepAlive();
    HomeScope.stageOf(context).carrying = null;
    HomeScope.of(context).putDown(middle: middle);
  }

  double _opacity(HomeModel model) {
    if (!_isPlaceKnown) return 0;
    if (model.carried?.item.key != widget.item.key) return 1;
    return widget.shelf == Shelf.library ? 0.25 : 0;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final model = HomeScope.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return LongPressDraggable<Carried>(
          data: Carried(widget.item, widget.shelf, size: size),
          delay: _holdTime,
          maxSimultaneousDrags: 1,
          feedback: SizedBox.fromSize(size: size, child: _Lifted(child: ItemTile(item: widget.item, showsName: false))),
          onDragStarted: () => _onStart(size),
          onDragUpdate: _onMove,
          onDragEnd: (details) => _onEnd(details.offset + size.center(Offset.zero)),
          child: AnimatedBuilder(
            animation: _distance,
            builder: (context, child) => Transform.translate(offset: _from * _distance.value, child: child),
            child: Opacity(opacity: _opacity(model), child: widget.child),
          ),
        );
      },
    );
  }
}

class _Lifted extends StatelessWidget {
  const _Lifted({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 1.0, end: _liftedScale),
    duration: calm,
    curve: Curves.easeOutBack,
    builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
    child: child,
  );
}
