import 'package:flutter/widgets.dart';

import 'aio/design/theme.dart';
import 'home_layout.dart';
import 'stage.dart';
import 'phone.dart';

/// The app's own icon.
class PhoneAppIcon extends StatelessWidget {
  const PhoneAppIcon({super.key, required this.app, required this.size});

  final PhoneApp app;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icons = HomeScope.of(context).icons;
    return SizedBox.square(
      dimension: size,
      child: FutureBuilder(
        future: icons.fetch(app),
        builder: (context, _) => switch (icons.latest(app)) {
          final icon? => Image.memory(
            icon,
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
