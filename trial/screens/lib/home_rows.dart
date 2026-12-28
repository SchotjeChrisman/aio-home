import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'app_opening.dart';
import 'carry.dart';
import 'home_layout.dart';
import 'home_model.dart';
import 'item_tile.dart';
import 'motion.dart';
import 'stage.dart';

const homeRowsHeight = homeRows * tileHeight;

/// This part of a slot's width around the middle makes a folder; the rest makes room.
const _folderPart = 0.3;

/// Long enough to cross an app without pushing it away.
const _timeToMakeRoom = Duration(milliseconds: 450);

enum _Aim { place, combine }

/// The rows of apps and folders. A carried item sees them make room.
class HomeRows extends StatefulWidget {
  const HomeRows({super.key});

  @override
  State<HomeRows> createState() => _HomeRowsState();
}

class _HomeRowsState extends State<HomeRows> {
  int? _slot;
  var _aim = _Aim.place;
  Timer? _waiting;

  /// The rows as they would become.
  HomeLayout? _preview;

  @override
  void dispose() {
    _waiting?.cancel();
    super.dispose();
  }

  void _onMove(DragTargetDetails<Carried> details, Size size) {
    final rows = context.findRenderObject()! as RenderBox;
    final place = rows.globalToLocal(details.data.middleAt(details.offset));
    final column = (place.dx / size.width).floor().clamp(0, homeColumns - 1);
    final row = (place.dy / size.height).floor().clamp(0, homeRows - 1);
    final slot = row * homeColumns + column;
    final isInMiddle = (place - _corner(slot, size) - size.center(Offset.zero)).distance < size.width * _folderPart;
    _aimAt(slot, isInMiddle: isInMiddle, item: details.data.item);
  }

  void _aimAt(int slot, {required bool isInMiddle, required GridItem item}) {
    final layout = HomeScope.of(context).layout;
    final isTaken = layout.without(item).slots[slot] != null;
    final hasMadeRoom = _slot == slot && _preview != null;
    final aim = isTaken && isInMiddle && !hasMadeRoom && item is AppItem ? _Aim.combine : _Aim.place;
    if (slot == _slot && aim == _aim) return;
    if (slot != _slot) HapticFeedback.selectionClick();
    _waiting?.cancel();
    setState(() {
      _slot = slot;
      _aim = aim;
      _preview = null;
    });
    if (aim == _Aim.combine) return;
    if (isTaken) {
      _waiting = Timer(_timeToMakeRoom, () => setState(() => _preview = layout.place(item, slot)));
    } else {
      setState(() => _preview = layout.place(item, slot));
    }
  }

  void _forget() {
    _waiting?.cancel();
    if (!mounted) return;
    setState(() {
      _slot = null;
      _preview = null;
    });
  }

  void _onDrop(DragTargetDetails<Carried> details) {
    final model = HomeScope.of(context);
    final slot = _slot;
    final item = details.data.item;
    if (slot == null) return;
    final fits = model.change(
      (layout, newId) =>
          _aim == _Aim.combine ? layout.combine(item, slot, newId: newId) : layout.place(item, slot),
    );
    if (!fits) HapticFeedback.heavyImpact();
    model.putDown(middle: details.data.middleAt(details.offset), shelf: fits ? Shelf.home : null);
    _forget();
  }

  Offset _corner(int slot, Size size) =>
      Offset(slot % homeColumns * size.width, slot ~/ homeColumns * size.height);

  @override
  Widget build(BuildContext context) {
    final model = HomeScope.of(context);
    final slots = (_preview ?? model.layout).slots;
    return SizedBox(
      height: homeRowsHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth / homeColumns, tileHeight);
          return DragTarget<Carried>(
            onMove: (details) => _onMove(details, size),
            onLeave: (_) => _forget(),
            onAcceptWithDetails: _onDrop,
            builder: (context, _, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                if (_slot case final slot?)
                  Positioned.fromRect(rect: _corner(slot, size) & size, child: _Goal(isFolder: _aim == _Aim.combine)),
                if (model.isRead && model.layout.isHomeEmpty && model.carried == null) const _Hint(),
                for (final (slot, item) in slots.indexed)
                  if (item != null)
                    AnimatedPositioned.fromRect(
                      key: ValueKey(item.key),
                      rect: _corner(slot, size) & size,
                      duration: calm,
                      curve: Curves.easeOutCubic,
                      child: Carry(
                        item: item,
                        shelf: Shelf.home,
                        child: ItemTile(item: item, onOpen: (place) => openItem(context, item, place, isAtHome: true)),
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Shows where the item will land.
class _Goal extends StatelessWidget {
  const _Goal({required this.isFolder});

  final bool isFolder;

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    return Align(
      // The icon is above the middle of its tile, by half of its name.
      alignment: const Alignment(0, -0.28),
      child: AnimatedContainer(
        duration: quick,
        width: isFolder ? iconSize + AioSpace.s20 : iconSize,
        height: isFolder ? iconSize + AioSpace.s20 : iconSize,
        decoration: BoxDecoration(
          color: isFolder ? colours.muted33 : null,
          borderRadius: BorderRadius.circular(isFolder ? AioRadius.s20 : iconSize / 2),
          border: Border.all(color: colours.muted40, width: 2),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      'Swipe up for all apps.\nHold one to place it here.',
      textAlign: TextAlign.center,
      style: AioType.s13Regular.copyWith(color: AioTheme.of(context).muted, height: 1.5),
    ),
  );
}
