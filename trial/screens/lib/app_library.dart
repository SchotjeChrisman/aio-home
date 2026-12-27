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

/// The sheet with every app from A to Z, and the folders before them.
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
  var _scrolledAt = Duration.zero;

  @override
  void initState() {
    super.initState();
    _sheet.position.addListener(_startAtTopNextTime);
  }

  @override
  void dispose() {
    _sheet.position.removeListener(_startAtTopNextTime);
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
  }

  void _drop(Carried carried, GridItem onto) {
    final model = HomeScope.of(context);
    model.change((layout, newId) => layout.gather(carried.item.apps.single, onto, newId: newId));
    model.putDown();
  }

  void _putBackBetweenOthers(Carried carried, Offset corner) {
    final model = HomeScope.of(context);
    if (carried.from == Shelf.folderInLibrary) {
      model.change((layout, _) => layout.release(carried.item.apps.single));
    }
    model.putDown(middle: carried.middleAt(corner), shelf: Shelf.library);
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
    final items = model.library;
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
                  onAcceptWithDetails: (details) => _putBackBetweenOthers(details.data, details.offset),
                  builder: (context, _, _) => GridView.builder(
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
                      return _LibrarySlot(
                        key: ValueKey(item.key),
                        item: item,
                        onDrop: (carried) => _drop(carried, item),
                        onMissed: _putBackBetweenOthers,
                      );
                    },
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

/// An item in the app list. An app that is held over its middle makes a folder with it.
class _LibrarySlot extends StatefulWidget {
  const _LibrarySlot({super.key, required this.item, required this.onDrop, required this.onMissed});

  final GridItem item;
  final ValueChanged<Carried> onDrop;

  /// The list scrolled this item away from under a finger that kept still.
  final void Function(Carried carried, Offset corner) onMissed;

  @override
  State<_LibrarySlot> createState() => _LibrarySlotState();
}

class _LibrarySlotState extends State<_LibrarySlot> {
  bool _takes(Carried carried) =>
      !carried.isFromHome && carried.item is AppItem && carried.item.key != widget.item.key;

  void _onDrop(DragTargetDetails<Carried> details) {
    final middle = details.data.middleAt(details.offset);
    final isStillHere = placeOf(context).inflate(details.data.size.shortestSide / 2).contains(middle);
    isStillHere ? widget.onDrop(details.data) : widget.onMissed(details.data, details.offset);
  }

  @override
  Widget build(BuildContext context) => DragTarget<Carried>(
    onWillAcceptWithDetails: (details) {
      if (_takes(details.data)) HapticFeedback.selectionClick();
      return _takes(details.data);
    },
    onAcceptWithDetails: _onDrop,
    builder: (context, over, _) => AnimatedScale(
      scale: over.isEmpty ? 1 : 1.12,
      duration: quick,
      child: Carry(
        item: widget.item,
        shelf: Shelf.library,
        child: ItemTile(
          item: widget.item,
          onOpen: (place) => openItem(context, widget.item, place, isAtHome: false),
        ),
      ),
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
