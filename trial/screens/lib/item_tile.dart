import 'package:flutter/widgets.dart';

import 'aio/components/pressable.dart';
import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'app_icon.dart';
import 'home_layout.dart';
import 'stage.dart';
import 'motion.dart';

const iconSize = 60.0;
const tileHeight = 108.0;
const _pressedScale = 0.9;

/// An app or a folder in a grid, with its name.
class ItemTile extends StatelessWidget {
  const ItemTile({super.key, required this.item, this.onOpen, this.showsName = true});

  final GridItem item;

  /// Gets the place of the icon on the screen.
  final ValueChanged<Rect>? onOpen;

  /// Without it the icon stays in the same place.
  final bool showsName;

  @override
  Widget build(BuildContext context) {
    return NamedTile(
      icon: ItemIcon(item: item, size: iconSize),
      name: HomeScope.of(context).nameOf(item),
      showsName: showsName,
      onPress: () => onOpen?.call(iconPlace(context)),
    );
  }
}

/// An icon with a name under it, that can be pressed.
class NamedTile extends StatelessWidget {
  const NamedTile({super.key, required this.icon, required this.name, required this.onPress, this.showsName = true});

  final Widget icon;
  final String name;
  final VoidCallback onPress;
  final bool showsName;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPress: onPress,
      semanticLabel: name,
      builder: (context, states) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: AioSpace.s6,
        children: [
          AnimatedScale(
            scale: states.contains(WidgetState.pressed) ? _pressedScale : 1,
            duration: quick,
            curve: Curves.easeOut,
            child: icon,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AioSpace.s4),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AioType.s12Regular.copyWith(
                color: AioTheme.of(context).text.withValues(alpha: showsName ? 1 : 0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The part of a tile's place that its icon takes; the icon and the name are in the middle together.
Rect iconPlace(BuildContext tile) {
  final place = placeOf(tile);
  final icon = _iconBox(tile);
  return icon ?? Rect.fromCenter(center: place.center, width: iconSize, height: iconSize);
}

Rect? _iconBox(BuildContext tile) {
  Rect? found;
  void look(Element element) {
    if (found != null) return;
    if (element.widget is ItemIcon) {
      found = placeOf(element);
    } else {
      element.visitChildren(look);
    }
  }

  tile.visitChildElements(look);
  return found;
}

Rect placeOf(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}
