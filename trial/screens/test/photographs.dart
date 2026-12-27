// Pictures to look at, in build/photographs: dev/run.sh sh -c 'cd screens && flutter test test/photographs.dart'
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aio_home_screens/home_rows.dart';
import 'package:aio_home_screens/main.dart';
import 'package:aio_home_screens/phone.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _screen = Size(411, 923);
const _names = [
  'Agenda', 'Bank', 'Browser', 'Camera', 'Clock', 'Contacts', 'Files', 'Gallery', 'Google Maps', 'Mail', //
  'Messages', 'Music', 'Notes', 'Obtainium', 'Phone', 'Podcasts', 'Recorder', 'Settings', 'Signal', 'Store',
  'Translate', 'Vanadium', 'Wallet', 'Weather', 'Wiki', 'Authenticator', 'Calculator', 'Radio', 'Trains', 'Tickets',
];
final _picture = GlobalKey();

Map<String, Object?> _app(String id) => {'app': id};

Future<Uint8List> _icon(String id) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final colour = HSLColor.fromAHSL(1, id.hashCode % 360, 0.55, 0.55).toColor();
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 192, 192), const Radius.circular(96)), Paint()..color = colour);
  canvas.drawCircle(const Offset(96, 96), 40, Paint()..color = const Color(0xCCFFFFFF));
  final image = await recorder.endRecording().toImage(192, 192);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

Future<void> _photograph(WidgetTester tester, String name) async {
  // The icons are decoded in a few steps, outside the time of the test.
  for (var step = 0; step < 4; step++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump();
  }
  await tester.runAsync(() async {
    final boundary = _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('../build/photographs/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    Future<void> load(String family, String path) async {
      final loader = FontLoader(family)..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
      await loader.load();
    }

    await load('Manrope', 'assets/fonts/Manrope.ttf');
    final packages = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, Object?>;
    final lucide = (packages['packages']! as List).cast<Map<String, Object?>>().firstWhere(
      (package) => package['name'] == 'lucide_icons_flutter',
    );
    final fonts = Directory(Uri.parse('${lucide['rootUri']}/assets').toFilePath());
    for (final file in fonts.listSync(recursive: true).whereType<File>().where((file) => file.path.endsWith('.ttf'))) {
      final weight = RegExp(r'(\d+)').firstMatch(file.uri.pathSegments.last)?.group(1) ?? '';
      await load('packages/lucide_icons_flutter/Lucide$weight', file.path);
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('photographs in ${brightness.name}', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _screen
        ..padding = const FakeViewPadding(top: 40, bottom: 24)
        ..viewPadding = const FakeViewPadding(top: 40, bottom: 24);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      final icons = <String, Uint8List>{};
      await tester.runAsync(() async {
        for (final name in _names) {
          icons[name] = await _icon(name);
        }
      });
      final names = [..._names]..sort();
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(Phone.channel, (call) async => switch (call.method) {
        'apps' => [for (final name in names) {'id': name, 'name': name}],
        'icon' => icons[call.arguments],
        'contacts' => [{'id': '1', 'name': 'Maaike'}],
        'layout' => jsonEncode({
          'slots': [
            _app('Phone'), _app('Messages'), _app('Camera'), _app('Vanadium'), //
            _app('Mail'), null, {'id': '1', 'name': 'Travel', 'apps': ['Google Maps', 'Trains', 'Weather', 'Translate', 'Tickets']}, _app('Music'), //
            _app('Signal'), _app('Clock'), null, _app('Settings'),
          ],
          'folders': [{'id': '2', 'name': 'Work', 'apps': ['Files', 'Notes', 'Recorder']}],
        }),
        _ => null,
      });
      Future<void> say(String method, [Object? argument]) async {
        await messenger.handlePlatformMessage(
          Phone.channel.name,
          const StandardMethodCodec().encodeMethodCall(MethodCall(method, argument)),
          (_) {},
        );
        await tester.pump();
      }

      Future<void> photograph(String name) => _photograph(tester, '${brightness.name}-$name');
      late final ui.Image tiger;
      await tester.runAsync(() async {
        final bytes = File('../build/tiger-${brightness.name}.png').readAsBytesSync();
        tiger = (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
      });
      final behind = brightness == Brightness.dark ? const Color(0xFF26272B) : const Color(0xFFF1F1F3);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _picture,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ColoredBox(
              color: behind,
              child: Stack(
                fit: StackFit.expand,
                children: [RawImage(image: tiger, fit: BoxFit.fill), const Screens(phone: Phone())],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await say('say', 'The moon pulls at the sea, and that is why it goes up and down twice a day.');
      await say('talk', 'speaking');
      await tester.pump(const Duration(milliseconds: 500));
      await photograph('1-home');
      for (final state in ['starting', 'listening', 'thinking']) {
        await say('talk', state);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        await photograph('1-$state');
      }
      await say('say', '');
      await say('talk', 'over');
      await tester.pumpAndSettle();

      var finger = await tester.startGesture(const Offset(200, 860));
      await finger.moveBy(const Offset(0, -30));
      await finger.moveBy(const Offset(0, -380));
      await tester.pump();
      await photograph('2-list-halfway');
      await finger.up();
      await say('home');
      await say('left');
      await say('home');
      await tester.pumpAndSettle();
      await photograph('3-list');
      final place = tester.getCenter(find.text('Calculator'));
      finger = await tester.startGesture(place);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 300));
      await photograph('4-menu');
      await finger.moveTo(place + const Offset(20, 60));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      await photograph('5-carrying');
      await finger.moveTo(const Offset(200, 870));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 800));
      final rows = tester.getRect(find.byType(HomeRows));
      for (final step in [0, 1]) {
        await finger.moveTo(rows.topLeft + Offset(rows.width * 0.33 + step, rows.height / 6));
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.pump(const Duration(milliseconds: 300));
      await photograph('6-making-room');
      await finger.up();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Travel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      await photograph('7-folder-opening');
      await tester.pumpAndSettle();
      await photograph('8-folder');
      await say('left');
      await tester.flingFrom(const Offset(60, 120), const Offset(0, 250), 1500);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'ma');
      await tester.pumpAndSettle();
      await photograph('9-search');
      await say('left');
      await tester.pumpAndSettle();
    });
  }
}
