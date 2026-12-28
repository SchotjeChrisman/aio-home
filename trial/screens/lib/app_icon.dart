import 'package:flutter/widgets.dart';

import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'home_layout.dart';
import 'stage.dart';
import 'phone.dart';

/// The round plate under everything that can be opened.
class IconPlate extends StatelessWidget {
  const IconPlate({super.key, required this.size, required this.child});

  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // Opaque, because a carried icon is over others.
        color: Color.alphaBlend(colours.line, colours.background),
        shape: BoxShape.circle,
      ),
      child: child,
    );
  }
}

/// The app's own icon in one colour, as Android's themed icons are.
class PhoneAppIcon extends StatelessWidget {
  const PhoneAppIcon({super.key, required this.app, required this.size});

  final PhoneApp app;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icons = HomeScope.of(context).icons;
    return IconPlate(
      size: size,
      child: FutureBuilder(
        future: icons.fetch(app),
        builder: (context, _) => switch (icons.latest(app)) {
          final icon? => Image.memory(
            icon,
            width: size,
            height: size,
            color: AioTheme.of(context).text,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
          null => const SizedBox(),
        },
      ),
    );
  }
}

/// Someone's first letter.
class ContactIcon extends StatelessWidget {
  const ContactIcon({super.key, required this.contact, required this.size});

  final PhoneContact contact;
  final double size;

  @override
  Widget build(BuildContext context) => IconPlate(
    size: size,
    child: Text(
      contact.name.characters.take(1).toString().toUpperCase(),
      textScaler: TextScaler.noScaling,
      style: AioType.s16Bold.copyWith(fontSize: size * 0.4, height: 1, color: AioTheme.of(context).text),
    ),
  );
}

/// An app's icon, or a folder with the first four of its apps in it.
class ItemIcon extends StatelessWidget {
  const ItemIcon({super.key, required this.item, required this.size});

  final GridItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final model = HomeScope.of(context);
    return switch (item) {
      AppItem(:final app) => PhoneAppIcon(app: model.app(app), size: size),
      Folder(:final apps) => _FolderIcon(
        size: size,
        icons: [
          for (final app in apps.take(4))
            PhoneAppIcon(key: ValueKey(app), app: model.app(app), size: size * 0.34),
        ],
      ),
    };
  }
}

class _FolderIcon extends StatelessWidget {
  const _FolderIcon({required this.size, required this.icons});

  final double size;
  final List<Widget> icons;

  @override
  Widget build(BuildContext context) {
    final gap = size * 0.06;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.13),
      decoration: BoxDecoration(color: AioTheme.of(context).muted33, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Wrap(spacing: gap, runSpacing: gap, children: icons),
    );
  }
}
