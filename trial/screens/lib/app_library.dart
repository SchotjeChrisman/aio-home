import 'dart:async';
import 'dart:math';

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

const _roundness = 28.0;
const _flatteningPart = 0.08;
const _shadow = Color(0xFF000000);
const _handleSize = Size(36, 4);
const _headHeight = 28.0;
const _wayHomeHeight = 72.0;

/// So close to the end of the list it moves along with a carried item, faster the closer.
const _scrollZone = 96.0;
const _fastestScroll = 900.0;

/// This part of a tile's width around the middle makes a folder; the rest sorts the list.
const _folderPart = 0.3;

/// Long enough to cross an app without pushing it away.
const _timeToMakeRoom = Duration(milliseconds: 300);

/// The sheet with the apps that are not on the home screen, in the order they were given by hand.
class AppLibrary extends StatefulWidget {
  const AppLibrary({super.key});

  @override
  State<AppLibrary> createState() => _AppLibraryState();
}

class _AppLibraryState extends State<AppLibrary> with SingleTickerProviderStateMixin {
  late final _stage = HomeScope.stageOf(context);
  late final _sheet = _stage.library;
  late final _scrolling = SheetScrollController(_sheet);
  late final _scrollingAlong = createTicker(_scrollAlong);
  final _grid = GlobalKey();
  var _scrolledAt = Duration.zero;

  /// The middle of the carried tile on the screen, while it is over the grid.
  Offset? _middle;

  /// Where the list has made room for it.
  int? _gap;

  /// Where the list is about to make room.
  int? _nextGap;
  Timer? _waiting;

  /// The key of the item with which it makes a folder.
  String? _onto;

  @override
  void initState() {
    super.initState();
    _sheet.position.addListener(_startAtTopNextTime);
  }

  @override
  void dispose() {
    _sheet.position.removeListener(_startAtTopNextTime);
    _waiting?.cancel();
    _scrollingAlong.dispose();
    _scrolling.dispose();
    super.dispose();
  }

  void _startAtTopNextTime() {
    if (_sheet.position.value == 0 && _scrolling.hasClients && _scrolling.offset != 0) _scrolling.jumpTo(0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final carried = HomeScope.of(context).carried;
    final isCarrying = carried != null && !carried.isFromHome;
    if (isCarrying == _scrollingAlong.isActive) return;
    _scrolledAt = Duration.zero;
    isCarrying ? _scrollingAlong.start() : _scrollingAlong.stop();
  }

  void _scrollAlong(Duration time) {
    final seconds = (time - _scrolledAt).inMicroseconds / Duration.microsecondsPerSecond;
    _scrolledAt = time;
    final finger = _stage.carrying;
    if (finger == null || !_sheet.isOpen || _stage.folder.value != null || _stage.menu.value != null) return;
    final insets = MediaQuery.viewPaddingOf(context);
    final top = insets.top + _headHeight + _scrollZone;
    final bottom = MediaQuery.sizeOf(context).height - insets.bottom - AioSpace.s8 - _wayHomeHeight - _scrollZone;
    final depth = min(finger.dy - top, 0) + max(finger.dy - bottom, 0);
    if (depth == 0) return;
    final limits = _scrolling.position;
    final offset = _scrolling.offset + (depth / _scrollZone).clamp(-1, 1) * _fastestScroll * seconds;
    _scrolling.jumpTo(offset.clamp(limits.minScrollExtent, limits.maxScrollExtent));
    _aim();
  }

  /// The list with the carried item in the [gap], or as it is.
  List<GridItem> _shown(HomeModel model, {required int? gap}) {
    final items = model.library;
    final carried = model.carried;
    // The app can have been removed from the phone meanwhile.
    if (carried == null || gap == null || !items.any((item) => item.apps.contains(carried.item.apps.first))) return items;
    final others = [for (final item in items) if (item.key != carried.item.key) item];
    return others..insert(min(gap, others.length), carried.item);
  }

  Size _tileSize(double gridWidth) => Size((gridWidth - 2 * AioSpace.s8) / homeColumns, tileHeight);

  void _onMove(DragTargetDetails<Carried> details) {
    _middle = details.data.middleAt(details.offset);
    _aim();
  }

  void _aim() {
    final middle = _middle;
    final model = HomeScope.readFrom(context);
    final carried = model.carried;
    if (middle == null || carried == null) return;
    final grid = _grid.currentContext!.findRenderObject()! as RenderBox;
    final tile = _tileSize(grid.size.width);
    final place = grid.globalToLocal(middle) + Offset(-AioSpace.s8, _scrolling.offset - AioSpace.s8);
    final column = (place.dx / tile.width).floor().clamp(0, homeColumns - 1);
    final row = max(0, (place.dy / tile.height).floor());
    final shown = _shown(model, gap: _gap);
    final slot = min(row * homeColumns + column, shown.length);
    final index = min(slot, shown.length - 1);
    final under = shown[index];
    if (under.key == carried.item.key) return _setAim(onto: null, gap: null);
    final distance = (place - _corner(index, tile) - tile.center(Offset.zero)).distance;
    final isOnMiddle = carried.item is AppItem && distance < tile.width * _folderPart;
    isOnMiddle ? _setAim(onto: under.key, gap: null) : _setAim(onto: null, gap: slot);
  }

  void _setAim({required String? onto, required int? gap}) {
    if (onto == _onto && gap == _nextGap) return;
    if (onto != null) HapticFeedback.selectionClick();
    _waiting?.cancel();
    setState(() {
      _onto = onto;
      _nextGap = gap;
    });
    if (gap == null) return;
    _waiting = Timer(_timeToMakeRoom, () {
      setState(() {
        _gap = gap;
        _nextGap = null;
      });
    });
  }

  void _forget() {
    _waiting?.cancel();
    _middle = null;
    if (!mounted) return;
    setState(() {
      _gap = null;
      _nextGap = null;
      _onto = null;
    });
  }

  void _onDrop(DragTargetDetails<Carried> details) {
    final model = HomeScope.readFrom(context);
    final carried = details.data;
    final gap = _nextGap ?? _gap;
    final onto = model.library.where((item) => item.key == _onto).firstOrNull;
    if (onto != null) {
      model.change((layout, newId) => layout.gather(carried.item.apps.single, onto, newId: newId));
      model.putDown();
    } else {
      final order = _shown(model, gap: gap);
      if (gap != null) model.change((layout, _) => layout.arrange(carried.item, order));
      model.putDown(middle: carried.middleAt(details.offset), shelf: Shelf.library);
    }
    _forget();
  }

  /// Its corners are round until it reaches the top of the screen.
  BoxDecoration _paper(AioColours colours) {
    final toTop = ((1 - _sheet.position.value) / _flatteningPart).clamp(0.0, 1.0);
    return BoxDecoration(
      borderRadius: BorderRadius.vertical(top: Radius.circular(_roundness * toTop)),
      boxShadow: [BoxShadow(color: _shadow.withValues(alpha: 0.18 * toTop), blurRadius: 32)],
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [colours.backgroundTop, colours.backgroundBottom],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    final model = HomeScope.of(context);
    final carried = model.carried;
    final isCarrying = carried != null && !carried.isFromHome;
    final items = _shown(model, gap: isCarrying ? _gap : null);
    final insets = MediaQuery.paddingOf(context);
    return AnimatedBuilder(
      animation: _sheet.position,
      builder: (context, child) => DecoratedBox(decoration: _paper(colours), child: child),
      child: Stack(
        children: [
          Column(
            children: [
              _Head(sheet: _sheet, topInset: insets.top),
              Expanded(
                child: DragTarget<Carried>(
                  onWillAcceptWithDetails: (details) => !details.data.isFromHome,
                  onMove: _onMove,
                  onLeave: (_) => _forget(),
                  onAcceptWithDetails: _onDrop,
                  builder: (context, _, _) => LayoutBuilder(
                    builder: (context, constraints) => GridView.builder(
                      key: _grid,
                      controller: _scrolling,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        AioSpace.s8,
                        AioSpace.s8,
                        AioSpace.s8,
                        insets.bottom + _wayHomeHeight + AioSpace.s16,
                      ),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: homeColumns,
                        mainAxisExtent: tileHeight,
                      ),
                      itemCount: items.length,
                      findChildIndexCallback: (key) {
                        final index = items.indexWhere((item) => ValueKey(item.key) == key);
                        return index < 0 ? null : index;
                      },
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return _Gliding(
                          key: ValueKey(item.key),
                          corner: _corner(index, _tileSize(constraints.maxWidth)),
                          child: _LibraryTile(item: item, isTarget: item.key == _onto),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            left: AioSpace.s16,
            right: AioSpace.s16,
            bottom: insets.bottom + AioSpace.s8,
            child: _WayHome(isShown: isCarrying, onReached: _sheet.close),
          ),
        ],
      ),
    );
  }
}

/// The part with the handle, by which the sheet can always be pulled down.
class _Head extends StatelessWidget {
  const _Head({required this.sheet, required this.topInset});

  final Sheet sheet;
  final double topInset;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Close the app list',
    onTap: sheet.close,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (details) => sheet.drag(details.delta.dy),
      onVerticalDragEnd: (details) => sheet.letGo(details.primaryVelocity!),
      onVerticalDragCancel: () => sheet.letGo(0),
      child: Container(
        height: topInset + _headHeight,
        padding: EdgeInsets.only(top: topInset),
        alignment: Alignment.center,
        child: Container(
          width: _handleSize.width,
          height: _handleSize.height,
          decoration: BoxDecoration(
            color: AioTheme.of(context).muted67,
            borderRadius: BorderRadius.circular(_handleSize.height),
          ),
        ),
      ),
    ),
  );
}

Offset _corner(int index, Size tile) =>
    Offset(index % homeColumns * tile.width, index ~/ homeColumns * tile.height);

/// Moves its child calmly to its new place when [corner] changes.
class _Gliding extends StatefulWidget {
  const _Gliding({super.key, required this.corner, required this.child});

  final Offset corner;
  final Widget child;

  @override
  State<_Gliding> createState() => _GlidingState();
}

class _GlidingState extends State<_Gliding> with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(vsync: this, duration: calm, value: 1);
  var _from = Offset.zero;

  Offset get _offset => _from * (1 - Curves.easeOutCubic.transform(_progress.value));

  @override
  void didUpdateWidget(_Gliding old) {
    super.didUpdateWidget(old);
    if (old.corner == widget.corner) return;
    _from = _offset + old.corner - widget.corner;
    _progress.forward(from: 0);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _progress,
    builder: (context, child) => Transform.translate(offset: _offset, child: child),
    child: widget.child,
  );
}

class _LibraryTile extends StatelessWidget {
  const _LibraryTile({required this.item, required this.isTarget});

  final GridItem item;

  /// What is carried makes a folder with it.
  final bool isTarget;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: isTarget ? 1.12 : 1,
    duration: quick,
    child: Carry(
      item: item,
      shelf: Shelf.library,
      child: ItemTile(item: item, onOpen: (place) => openItem(context, item, place, isAtHome: false)),
    ),
  );
}

/// Appears while an item is carried. Reaching it closes the sheet, with the item still under the finger.
class _WayHome extends StatelessWidget {
  const _WayHome({required this.isShown, required this.onReached});

  final bool isShown;
  final VoidCallback onReached;

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    return IgnorePointer(
      ignoring: !isShown,
      child: AnimatedSlide(
        offset: isShown ? Offset.zero : const Offset(0, 0.4),
        duration: calm,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: isShown ? 1 : 0,
          duration: calm,
          child: DragTarget<Carried>(
            onWillAcceptWithDetails: (_) {
              HapticFeedback.selectionClick();
              onReached();
              return false;
            },
            builder: (context, _, _) => Container(
              height: _wayHomeHeight,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colours.accent,
                borderRadius: BorderRadius.circular(AioRadius.s20),
              ),
              child: Text(
                'Move here for the home screen',
                style: AioType.s14SemiBold.copyWith(color: colours.onAccent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
