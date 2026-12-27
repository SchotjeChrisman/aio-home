import 'package:flutter/widgets.dart';

import 'aio/components/pressable.dart';
import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'app_icon.dart';
import 'phone.dart';

const _iconSize = 48.0;
const _widestTile = 96.0;
const _tileHeight = 92.0;

/// Every app from A to Z. A long press opens Android's page about the app.
class AppGrid extends StatelessWidget {
  const AppGrid({super.key, required this.phone, required this.apps});

  final Phone phone;
  final List<PhoneApp> apps;

  @override
  Widget build(BuildContext context) => GridView.builder(
    padding: const EdgeInsets.all(AioSpace.s16),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: _widestTile,
      mainAxisExtent: _tileHeight,
    ),
    itemCount: apps.length,
    itemBuilder: (context, index) => _tile(context, apps[index]),
  );

  Widget _tile(BuildContext context, PhoneApp app) => GestureDetector(
    onLongPress: () => phone.openAppInfo(app),
    child: Pressable(
      onPress: () => phone.openApp(app),
      semanticLabel: app.name,
      builder: (context, states) => Column(
        spacing: AioSpace.s6,
        children: [
          PhoneAppIcon(phone: phone, app: app, size: _iconSize),
          Text(
            app.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AioType.s11Regular.copyWith(color: AioTheme.of(context).muted),
          ),
        ],
      ),
    ),
  );
}
