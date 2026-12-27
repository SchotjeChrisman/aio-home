import 'package:flutter/widgets.dart';

import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'home_model.dart';
import 'home_screen.dart';
import 'motion.dart';
import 'phone.dart';
import 'stage.dart';

void main() => runApp(const Screens(phone: Phone()));

class Screens extends StatefulWidget {
  const Screens({super.key, required this.phone});

  final Phone phone;

  @override
  State<Screens> createState() => _ScreensState();
}

class _ScreensState extends State<Screens> with TickerProviderStateMixin {
  late final _model = HomeModel(widget.phone);
  late final _stage = Stage(this);

  @override
  void initState() {
    super.initState();
    _model.read();
  }

  @override
  void dispose() {
    _stage.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HomeScope(
    model: _model,
    stage: _stage,
    child: WidgetsApp(
      color: AioColours.light.background,
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
      // Above the navigator, because what a finger carries is drawn there.
      builder: (context, navigator) {
        final isDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
        final colours = isDark ? AioColours.dark : AioColours.light;
        return AioTheme(
          colours: colours,
          child: DefaultTextStyle(
            style: AioType.s14Regular.copyWith(color: colours.text),
            child: ScrollConfiguration(behavior: const StretchingScroll(), child: navigator!),
          ),
        );
      },
      home: const HomeScreen(),
    ),
  );
}
