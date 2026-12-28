import 'dart:convert';

import 'package:aio_home_screens/app_icon.dart';
import 'package:aio_home_screens/find.dart';
import 'package:aio_home_screens/home_layout.dart';
import 'package:aio_home_screens/home_rows.dart';
import 'package:aio_home_screens/main.dart';
import 'package:aio_home_screens/phone.dart';
import 'package:aio_home_screens/talk.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _apps = [
  for (final name in [
    'Agenda', 'Bank', 'Browser', 'Camera', 'Clock', 'Contacts', 'Files', 'Gallery', 'Google Maps', 'Mail', //
    'Messages', 'Music', 'Notes', 'Obtainium', 'Phone', 'Podcasts', 'Recorder', 'Settings', 'Signal', 'Store',
    'Translate', 'Vanadium', 'Wallet', 'Weather', 'Wiki',
  ])
    PhoneApp(id: name.toLowerCase(), name: name),
  for (var number = 1; number <= 40; number++) PhoneApp(id: 'z$number', name: 'Z $number'),
];

/// The phone's screen: 411 by 923, with a status bar and the bar of the home gesture.
const _screen = Size(411, 923);

class _FakePhone {
  _FakePhone(this.tester);

  final WidgetTester tester;
  final calls = <String>[];
  double sharedHeight = 0;
  String? habits;
  Uint8List? icon;
  bool isIconBroken = false;
  final removed = <String>{};
  Map<String, Object?> layout = {'slots': <Object?>[], 'library': <Object?>[]};
  final _messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<void> start({List<Object?> slots = const [], List<Object?> library = const []}) async {
    layout = {'slots': slots, 'library': library};
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _screen
      ..padding = const FakeViewPadding(top: 40, bottom: 24)
      ..viewPadding = const FakeViewPadding(top: 40, bottom: 24);
    addTearDown(tester.view.reset);
    _messenger.setMockMethodCallHandler(Phone.channel, _answer);
    await tester.pumpWidget(const Screens(phone: Phone()));
    await tester.pumpAndSettle();
  }

  Future<Object?> _answer(MethodCall call) async {
    switch (call.method) {
      case 'apps':
        return [for (final app in _apps) if (!removed.contains(app.id)) {'id': app.id, 'name': app.name}];
      case 'contacts':
        return [if (call.arguments == 'Eva') {'id': 'content:7', 'name': 'Eva'}];
      case 'suggestedContacts':
        final used = (call.arguments as List).cast<String>();
        expect(used.where((id) => !id.startsWith('content:')), isEmpty, reason: 'apps would crowd out contacts');
        return [for (final id in [...used, 'content:8']) {'id': id, 'name': id == 'content:7' ? 'Eva' : 'Noor'}];
      case 'habits':
        return habits;
      case 'saveHabits':
        habits = call.arguments as String;
      case 'layout':
        return jsonEncode(layout);
      case 'saveLayout':
        layout = jsonDecode(call.arguments as String) as Map<String, Object?>;
      case 'shareTouches':
        sharedHeight = call.arguments as double;
      case 'openApp':
        calls.add('openApp ${(call.arguments as Map)['id']}');
      case 'icon':
        if (isIconBroken) throw PlatformException(code: 'lookup');
        return icon;
      case 'askForContacts' || 'takeTouch':
        return null;
      default:
        calls.add('${call.method} ${call.arguments}');
    }
    return null;
  }

  Future<void> say(String method, [Object? argument]) async {
    await _messenger.handlePlatformMessage(
      Phone.channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, argument)),
      (_) {},
    );
    await tester.pump();
  }

  List<Object?> get slots => [
    for (final item in layout['slots']! as List<Object?>)
      switch (item) {
        {'app': final String app} => app,
        {'apps': final List<Object?> apps} => apps,
        _ => null,
      },
  ];
}

/// The smallest picture; what comes after its end is ignored, which tells two versions apart.
Uint8List _icon(int version) => Uint8List.fromList([
  ...base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='),
  version,
]);

/// The version of every icon of Mail that is built, in the rows, folders and the app list.
List<int?> _mailIcons(WidgetTester tester) => [
  for (final icon in find.byWidgetPredicate((widget) => widget is PhoneAppIcon && widget.app.id == 'mail', skipOffstage: false).evaluate())
    switch (find.descendant(of: find.byWidget(icon.widget), matching: find.byType(Image), skipOffstage: false).evaluate().firstOrNull?.widget) {
      Image(image: MemoryImage(:final bytes)) => bytes.last,
      _ => null,
    },
];

Map<String, Object?> _app(String id) => {'app': id};

Map<String, Object?> _folder(List<String> apps, {String name = 'Work'}) => {'id': '1', 'name': name, 'apps': apps};

Offset _slot(WidgetTester tester, int slot) {
  final rows = tester.getRect(find.byType(HomeRows));
  return rows.topLeft + Offset((slot % 4 + 0.5) * rows.width / 4, (slot ~/ homeColumns + 0.5) * rows.height / homeRows);
}

/// Holds [from] and moves to [to] in steps, as a finger does.
Future<TestGesture> _carry(WidgetTester tester, Offset from, Offset to, {int steps = 8}) async {
  final finger = await tester.startGesture(from);
  await tester.pump(const Duration(milliseconds: 400));
  for (var step = 1; step <= steps; step++) {
    await finger.moveTo(Offset.lerp(from, to, step / steps)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 500));
  return finger;
}

double _libraryTop(WidgetTester tester) => tester.getTopLeft(find.text('Agenda').last).dy;

void main() {
  test('apps with a word that starts with the text come first', () {
    expect(findApps(_apps, 'ma').map((app) => app.name), ['Google Maps', 'Mail']);
    expect(findApps(_apps, 'al').map((app) => app.name), ['Gallery', 'Signal', 'Wallet']);
    expect(findApps(_apps, ' '), isEmpty);
  });

  testWidgets('the app list follows the finger up, and goes back when let go too soon', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start();
    expect(find.text('Agenda'), findsNothing);
    final finger = await tester.startGesture(const Offset(200, 860));
    await finger.moveBy(const Offset(0, -30));
    await finger.moveBy(const Offset(0, -100));
    await tester.pump(const Duration(milliseconds: 100));
    final before = _libraryTop(tester);
    await finger.moveBy(const Offset(0, -150));
    await tester.pump(const Duration(milliseconds: 300));
    expect(before - _libraryTop(tester), closeTo(150, 1));
    await finger.moveBy(Offset.zero, timeStamp: const Duration(seconds: 2));
    await finger.up(timeStamp: const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Agenda'), findsNothing);
    expect(phone.sharedHeight, 559);
  });

  testWidgets('a flick opens the list, and pulling at its top closes it', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start();
    await tester.flingFrom(const Offset(200, 860), const Offset(0, -120), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Agenda'), findsOneWidget);
    expect(phone.sharedHeight, 0);

    await tester.dragFrom(const Offset(200, 700), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Agenda').hitTestable(), findsNothing, reason: 'it scrolls');
    await tester.dragFrom(const Offset(200, 300), const Offset(0, 320));
    await tester.pumpAndSettle();
    expect(find.text('Agenda').hitTestable(), findsOneWidget, reason: 'it scrolls back before it closes');
    await tester.dragFrom(const Offset(200, 200), const Offset(0, 700));
    await tester.pumpAndSettle();
    expect(find.text('Agenda'), findsNothing);
  });

  testWidgets('stroking the tiger opens nothing, a quick swipe down opens search', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start();
    final finger = await tester.startGesture(const Offset(200, 350));
    for (var step = 1; step <= 12; step++) {
      final time = Duration(milliseconds: 80 * step);
      await finger.moveBy(Offset(0, step.isEven ? -30 : 34), timeStamp: time);
    }
    await finger.up(timeStamp: const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
    await tester.flingFrom(const Offset(200, 300), const Offset(0, 200), 1800);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsOneWidget);
  });

  testWidgets('search opens the first app, a contact, or asks the tiger', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start();
    for (final text in ['mai', 'Eva', 'why is the sky blue']) {
      await phone.say('left');
      await tester.flingFrom(const Offset(60, 120), const Offset(0, 250), 1500);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue, reason: 'the keyboard is there at once');
      await tester.enterText(find.byType(EditableText), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }
    expect(phone.calls, ['openApp mail', 'openContact content:7', 'askTiger why is the sky blue']);
    expect(find.byType(EditableText), findsNothing, reason: 'the answer comes on the home screen');
  });

  testWidgets('an app goes from the list to the rows, and its place is saved', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start();
    await phone.say('home');
    await tester.pumpAndSettle();
    final finger = await _carry(tester, tester.getCenter(find.text('Browser')), const Offset(200, 870));
    await tester.pump(const Duration(milliseconds: 600));
    await finger.moveTo(_slot(tester, 5) + const Offset(0, 1));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.moveTo(_slot(tester, 5));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(phone.slots, [null, null, null, null, null, 'browser', null, null]);
    expect(find.text('Browser'), findsOneWidget);
    await tester.tap(find.text('Browser'));
    await tester.pumpAndSettle();
    expect(phone.calls, ['openApp browser']);
  });

  testWidgets('apps at home make room, make a folder, and go away', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start(slots: [_app('mail'), _app('clock'), _app('notes')]);
    var finger = await _carry(tester, _slot(tester, 2), _slot(tester, 0) + const Offset(40, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(phone.slots.take(3), ['notes', 'mail', 'clock']);

    finger = await _carry(tester, _slot(tester, 0), _slot(tester, 1));
    await finger.up();
    await tester.pumpAndSettle();
    expect(phone.slots.take(3), [null, ['mail', 'notes'], 'clock']);

    finger = await _carry(tester, _slot(tester, 2), const Offset(200, 75));
    await finger.up();
    await tester.pumpAndSettle();
    expect(phone.slots.take(3), [null, ['mail', 'notes'], null]);
  });

  testWidgets('a folder opens, takes a name, and an app leaves it', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start(slots: [_folder(['mail', 'notes', 'clock'])]);
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Office');
    await tester.pumpAndSettle();
    final finger = await _carry(tester, tester.getCenter(find.text('Notes')), _slot(tester, 7), steps: 20);
    await finger.moveBy(const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(phone.slots, [['mail', 'clock'], ...List.filled(6, null), 'notes']);
    expect(find.text('Office'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    expect(phone.sharedHeight, 559, reason: 'the tiger feels the finger again');
  });

  testWidgets('apps in the list make a folder, and holding one shows a menu', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start();
    await phone.say('home');
    await tester.pumpAndSettle();
    final finger = await _carry(tester, tester.getCenter(find.text('Bank')), tester.getCenter(find.text('Clock')));
    await finger.up();
    await tester.pumpAndSettle();
    expect((phone.layout['library']! as List).single, containsPair('apps', ['clock', 'bank']));
    expect(find.text('Bank'), findsNothing);

    await tester.longPress(find.text('Camera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('App info'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Camera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Place on the home screen'));
    await tester.pumpAndSettle();
    expect(phone.calls, ['openAppInfo camera']);
    expect(phone.slots.first, 'camera');
    expect(find.text('Agenda'), findsNothing, reason: 'the list closes to show it');
  });

  testWidgets('an app that is let go nowhere goes back', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start(slots: [_app('mail')]);
    final finger = await _carry(tester, _slot(tester, 0), const Offset(200, 400));
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getCenter(find.text('Mail')).dy, lessThan(_slot(tester, 0).dy - 40), reason: 'on its way');
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Mail')).dx, closeTo(_slot(tester, 0).dx, 1));
    expect(phone.slots, ['mail'], reason: 'nothing was saved');
  });

  testWidgets('a carried app scrolls the list both ways and makes a folder far down', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start();
    await phone.say('home');
    await tester.pumpAndSettle();
    final finger = await _carry(tester, tester.getCenter(find.text('Bank')), const Offset(200, 790));
    for (var frame = 0; frame < 120; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Z 30').hitTestable(), findsOneWidget, reason: 'it scrolls while the finger keeps still');
    await finger.moveTo(const Offset(200, 110));
    for (var frame = 0; frame < 150; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Agenda').hitTestable(), findsOneWidget);
    await finger.moveTo(const Offset(200, 790));
    for (var frame = 0; frame < 70; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.moveTo(const Offset(200, 500));
    await tester.pump(const Duration(milliseconds: 16));
    final target = find.text('Z 11').hitTestable();
    await finger.moveTo(tester.getCenter(target));
    await tester.pump(const Duration(milliseconds: 16));
    await finger.up();
    await tester.pumpAndSettle();
    expect((phone.layout['library']! as List).single, containsPair('apps', ['z11', 'bank']));
  });

  testWidgets('search starts empty while the finger still moves, and a swipe up closes it', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start();
    await tester.flingFrom(const Offset(60, 120), const Offset(0, 250), 1500);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'mail');
    await tester.pumpAndSettle();
    await tester.flingFrom(const Offset(200, 600), const Offset(0, -200), 1500);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
    final finger = await tester.startGesture(const Offset(60, 120));
    await finger.moveBy(const Offset(0, 40));
    await finger.moveBy(const Offset(0, 100));
    await tester.pump();
    expect(find.byType(EditableText), findsOneWidget);
    expect(find.text('mail'), findsNothing);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a second finger does not disturb what the first one carries', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start(slots: [_app('mail'), _app('clock')]);
    final finger = await _carry(tester, _slot(tester, 0), const Offset(200, 400));
    await tester.tapAt(_slot(tester, 1));
    await tester.flingFrom(const Offset(300, 890), const Offset(0, -200), 1500);
    await tester.pump(const Duration(milliseconds: 500));
    await finger.moveTo(const Offset(200, 76));
    await tester.pump(const Duration(milliseconds: 100));
    await finger.up();
    await tester.pumpAndSettle();
    expect(phone.calls, isEmpty);
    expect(phone.slots.take(2), [null, 'clock']);
    expect(find.text('Agenda'), findsNothing);
  });

  testWidgets('a layout that cannot be read costs the places, not the apps', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start(slots: ['nonsense']);
    expect(tester.takeException(), isNotNull);
    await phone.say('home');
    await tester.pumpAndSettle();
    expect(find.text('Agenda'), findsOneWidget);
  });

  testWidgets('an app has its icon everywhere, also after an update', (tester) async {
    final phone = _FakePhone(tester)..icon = _icon(1);
    await phone.start(slots: [_app('mail')]);
    await phone.say('home');
    await tester.pumpAndSettle();
    expect(_mailIcons(tester), [1]);
    phone.icon = _icon(2);
    await phone.say('appsChanged');
    await tester.pumpAndSettle();
    expect(_mailIcons(tester), [2]);
  });

  testWidgets('an icon that cannot be fetched is said, and tried again', (tester) async {
    final phone = _FakePhone(tester)
      ..icon = _icon(1)
      ..isIconBroken = true;
    await phone.start(slots: [_app('mail')]);
    expect(tester.takeException(), isNotNull);
    expect(_mailIcons(tester), [null]);
    phone.isIconBroken = false;
    final finger = await _carry(tester, _slot(tester, 0), _slot(tester, 5));
    await finger.up();
    await tester.pumpAndSettle();
    await phone.say('home');
    await tester.pumpAndSettle();
    expect(_mailIcons(tester), [1]);
  });

  testWidgets('an app that is removed while its menu is open is not placed', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start(slots: [_app('mail')]);
    await phone.say('home');
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Bank'));
    await tester.pumpAndSettle();
    phone.removed.add('bank');
    await phone.say('appsChanged');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Place on the home screen'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(phone.slots.whereType<String>(), ['mail']);
  });

  testWidgets('back closes one thing at a time, and the microphone works', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start(library: [_folder(['mail', 'notes'])]);
    await phone.say('home');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsOneWidget);
    await phone.say('backMoved', 0.5);
    await phone.say('back');
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
    expect(find.text('Agenda'), findsOneWidget);
    await phone.say('back');
    await tester.pumpAndSettle();
    expect(find.text('Agenda'), findsNothing);
    await tester.tap(find.byType(MicrophoneButton));
    await phone.say('say', 'Hello Chris');
    await tester.pumpAndSettle();
    expect(phone.calls, ['pressMicrophone null']);
    await tester.tap(find.text('Hello Chris'));
    await tester.pumpAndSettle();
    expect(find.text('Hello Chris'), findsNothing);
  });

  testWidgets('the button says how the conversation stands, and a sliding finger still ends it', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start();
    final button = find.byType(MicrophoneButton);
    for (final (state, label) in [
      ('starting', 'One moment'), ('listening', 'Listening'), ('thinking', 'Thinking'), ('speaking', 'Speaking'), //
    ]) {
      await phone.say('talk', state);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(label), findsOneWidget);
      phone.calls.clear();
      await tester.tapAt(tester.getRect(button).centerRight - const Offset(20, 0));
      expect(phone.calls, ['pressMicrophone null'], reason: state);
    }
    for (final slide in const [Offset(0, -30), Offset(0, 25), Offset(60, 0)]) {
      phone.calls.clear();
      final finger = await tester.startGesture(tester.getCenter(button));
      await tester.pump(const Duration(milliseconds: 200));
      await finger.moveBy(slide / 2);
      await finger.moveBy(slide / 2);
      await finger.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(phone.calls, ['pressMicrophone null'], reason: '$slide');
      expect(find.text('Agenda'), findsNothing);
    }
    phone.calls.clear();
    final finger = await tester.startGesture(tester.getCenter(button));
    await finger.moveBy(const Offset(0, -150));
    await finger.up();
    expect(phone.calls, isEmpty, reason: 'let go beside the button');
    await phone.say('talk', 'over');
    await tester.pumpAndSettle();
    expect(find.text('Speaking'), findsNothing);
    expect(tester.getSize(button), const Size.square(microphoneSize));
    await tester.flingFrom(tester.getCenter(button), const Offset(0, -300), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Agenda'), findsOneWidget);
    expect(phone.calls, isEmpty);
  });

  testWidgets('the list is sorted by hand, and shows no apps of the home screen', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start(slots: [_app('agenda'), _folder(['bank', 'mail'])]);
    await phone.say('home');
    await tester.pumpAndSettle();
    expect(find.text('Browser'), findsOneWidget);
    expect(find.text('Agenda'), findsOneWidget, reason: 'only on the home screen');
    expect(find.text('Mail'), findsNothing);

    final clock = tester.getCenter(find.text('Clock'));
    final finger = await _carry(tester, tester.getCenter(find.text('Files')), clock - const Offset(38, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getCenter(find.text('Clock')).dx, greaterThan(clock.dx + 50), reason: 'it makes room');
    expect(phone.layout['library'], isEmpty, reason: 'nothing is saved yet');
    await finger.up();
    await tester.pumpAndSettle();
    final names = [for (final item in phone.layout['library']! as List) (item as Map)['app']];
    expect(names.take(5), ['browser', 'camera', 'files', 'clock', 'contacts']);
    expect(names, isNot(contains('agenda')));
    expect(names, hasLength(_apps.length - 3));

    phone.removed.add('camera');
    await phone.say('appsChanged');
    await tester.pumpAndSettle();
    final places = [for (final name in ['Browser', 'Files', 'Clock', 'Contacts']) tester.getCenter(find.text(name)).dx];
    expect(places, [...places]..sort());
  });

  testWidgets('an app of a folder in the list gets its own place there', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start(library: [_folder(['mail', 'notes', 'clock']), _app('bank'), _app('agenda')]);
    await phone.say('home');
    await tester.pumpAndSettle();
    final goal = tester.getCenter(find.text('Agenda')) - const Offset(38, 0);
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    final finger = await _carry(tester, tester.getCenter(find.text('Notes')), goal, steps: 20);
    await finger.moveBy(const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await finger.up();
    await tester.pumpAndSettle();
    final library = (phone.layout['library']! as List).cast<Map<String, Object?>>();
    expect(library.first['apps'], ['mail', 'clock']);
    expect([for (final item in library.skip(1).take(3)) item['app']], ['bank', 'notes', 'agenda']);
  });

  testWidgets('an app of a folder that is let go after the last one becomes the last', (tester) async {
    final phone = _FakePhone(tester);
    phone.removed.addAll([for (final app in _apps.skip(6)) app.id]);
    await phone.start(library: [_folder(['agenda', 'bank', 'browser'])]);
    await phone.say('home');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    final finger = await _carry(tester, tester.getCenter(find.text('Bank')), const Offset(350, 600), steps: 20);
    await finger.moveBy(const Offset(1, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect((phone.layout['library']! as List).last, _app('bank'));
  });

  testWidgets('a removed app is not carried on', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start();
    await phone.say('home');
    await tester.pumpAndSettle();
    final clock = tester.getCenter(find.text('Clock'));
    final finger = await _carry(tester, tester.getCenter(find.text('Files')), clock - const Offset(38, 0));
    phone.removed.add('clock');
    await phone.say('appsChanged');
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Files'), findsOneWidget);
  });

  testWidgets('search suggests what is opened most, and nobody twice', (tester) async {
    final phone = _FakePhone(tester);
    await phone.start(slots: [_app('agenda')]);
    Future<void> openSearch() async {
      await phone.say('left');
      await tester.flingFrom(const Offset(60, 120), const Offset(0, 250), 1500);
      await tester.pumpAndSettle();
    }

    List<String> shown(List<String> names) =>
        names.where((name) => find.text(name).hitTestable().evaluate().isNotEmpty).toList();

    await openSearch();
    expect(find.text('Suggested apps'), findsOneWidget);
    expect(shown(['Agenda', 'Bank', 'Browser', 'Camera', 'Clock', 'Mail']), ['Bank', 'Browser', 'Camera', 'Clock']);
    expect(shown(['Eva', 'Noor']), ['Noor']);
    await tester.enterText(find.byType(EditableText), 'mail');
    await tester.pumpAndSettle();
    expect(find.text('Suggested apps'), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await openSearch();
    await tester.enterText(find.byType(EditableText), 'Eva');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await openSearch();
    expect(tester.getCenter(find.text('Mail')).dx, lessThan(tester.getCenter(find.text('Bank')).dx));
    expect(shown(['Clock']), isEmpty);
    expect(tester.getCenter(find.text('Eva')).dx, lessThan(tester.getCenter(find.text('Noor')).dx));
    await tester.tap(find.text('Mail'));
    await tester.tap(find.text('Eva'));
    expect(phone.calls, ['openApp mail', 'openContact content:7', 'openApp mail', 'openContact content:7']);
  });
}
