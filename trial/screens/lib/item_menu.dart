import 'dart:math';

import 'package:flutter/widgets.dart';

import 'aio/components/pressable.dart';
import 'aio/design/icons.dart';
import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'home_layout.dart';
import 'home_model.dart';
import 'motion.dart';
import 'stage.dart';

const _width = 232.0;
const _entryHeight = 48.0;
const _gap = 10.0;

class _Entry {
  const _Entry(this.icon, this.title, this.onPress);

  final String icon;
  final String title;
  final VoidCallback onPress;
}

/// What can be done with the item that is held.
class ItemMenu extends StatelessWidget {
  const ItemMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final menu = HomeScope.stageOf(context).menu;
    return ValueListenableBuilder(
      valueListenable: menu,
      builder: (context, request, _) => request == null
          ? const SizedBox()
          : Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => menu.value = null),
                _place(context, request),
              ],
            ),
    );
  }

  Widget _place(BuildContext context, ItemMenuRequest request) {
    final screen = MediaQuery.sizeOf(context);
    final entries = _entries(context, request);
    final height = entries.length * _entryHeight;
    final isAbove = request.place.top - height - _gap > MediaQuery.paddingOf(context).top;
    final left = (request.place.center.dx - _width / 2).clamp(AioSpace.s12, max(AioSpace.s12, screen.width - _width - AioSpace.s12));
    final towardsIcon = (request.place.center.dx - left) / _width * 2 - 1;
    return Positioned(
      left: left.toDouble(),
      top: isAbove ? request.place.top - height - _gap : request.place.bottom + _gap,
      width: _width,
      height: height,
      child: Appearing(
        key: ObjectKey(request),
        alignment: Alignment(towardsIcon, isAbove ? 1 : -1),
        child: _Entries(entries),
      ),
    );
  }

  List<_Entry> _entries(BuildContext context, ItemMenuRequest request) {
    final model = HomeScope.of(context);
    final item = request.item;
    final hasRoom = model.layout.placeAnywhere(item) != null;
    final isAtHome = request.shelf == Shelf.home || request.shelf == Shelf.folderAtHome;
    final entries = [
      if (item is Folder)
        _Entry('open', 'Open', () {
          HomeScope.stageOf(context).folder.value = OpenedFolder(id: item.id, isAtHome: isAtHome, place: request.place);
        }),
      if (!isAtHome && hasRoom)
        _Entry('home', 'Place on the home screen', () {
          model.change((layout, _) => layout.placeAnywhere(item));
          HomeScope.stageOf(context).closeAll();
        }),
      if (isAtHome) _Entry('close', 'Remove from here', () => model.change((layout, _) => layout.removeFromHome(item))),
      if (request.shelf == Shelf.folderInLibrary && item is AppItem)
        _Entry('close', 'Take out of the folder', () => model.change((layout, _) => layout.release(item.app))),
      if (item is AppItem) _Entry('info', 'App info', () => model.phone.openAppInfo(model.app(item.app))),
    ];
    return entries;
  }
}

class _Entries extends StatelessWidget {
  const _Entries(this.entries);

  final List<_Entry> entries;

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AioRadius.s16),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AioRadius.s16),
        child: Column(
          children: [
            for (final entry in entries)
              Pressable(
                onPress: () {
                  HomeScope.stageOf(context).menu.value = null;
                  entry.onPress();
                },
                semanticLabel: entry.title,
                builder: (context, states) => Container(
                  height: _entryHeight,
                  padding: const EdgeInsets.symmetric(horizontal: AioSpace.s16),
                  color: states.contains(WidgetState.pressed) ? colours.tint : colours.field,
                  child: Row(
                    spacing: AioSpace.s12,
                    children: [
                      AioIcon(entry.icon, size: AioSpace.s20, colour: colours.muted),
                      Expanded(
                        child: Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AioType.s14Regular.copyWith(color: colours.text),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
