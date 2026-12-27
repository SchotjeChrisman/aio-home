import 'package:flutter/widgets.dart';

import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'app_grid.dart';
import 'phone.dart';
import 'search_screen.dart';

void main() => runApp(const Screens(phone: Phone()));

/// Shows the screen that the Kotlin side asks for: nothing, search or the app list.
class Screens extends StatefulWidget {
  const Screens({super.key, required this.phone});

  final Phone phone;

  @override
  State<Screens> createState() => _ScreensState();
}

class _ScreensState extends State<Screens> {
  var _shown = '';
  var _apps = const <PhoneApp>[];

  /// Another number makes a search start empty.
  var _timesShown = 0;

  @override
  void initState() {
    super.initState();
    Phone.channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'show':
          setState(() {
            _shown = call.arguments as String;
            _timesShown++;
          });
        case 'appsChanged':
          await _readApps();
      }
    });
    _readApps();
  }

  Future<void> _readApps() async {
    final apps = await widget.phone.apps();
    if (mounted) setState(() => _apps = apps);
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: AioColours.light.background,
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
        PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    home: Builder(
      builder: (context) => AioTheme(
        colours: MediaQuery.platformBrightnessOf(context) == Brightness.dark ? AioColours.dark : AioColours.light,
        child: AioPage(child: SafeArea(child: _screen())),
      ),
    ),
  );

  Widget _screen() => switch (_shown) {
    'search' => SearchScreen(key: ValueKey(_timesShown), phone: widget.phone, apps: _apps),
    'apps' => AppGrid(key: ValueKey(_timesShown), phone: widget.phone, apps: _apps),
    _ => const SizedBox(),
  };
}
