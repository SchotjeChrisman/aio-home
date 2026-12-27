import 'package:aio_home_screens/find.dart';
import 'package:aio_home_screens/main.dart';
import 'package:aio_home_screens/phone.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _apps = [PhoneApp(id: 'a', name: 'Calendar'), PhoneApp(id: 'b', name: 'Google Maps'), PhoneApp(id: 'c', name: 'Mail')];

void main() {
  test('apps with a word that starts with the text come first', () {
    expect(findApps(_apps, 'ma').map((app) => app.name), ['Google Maps', 'Mail']);
    expect(findApps(_apps, 'al').map((app) => app.name), ['Calendar']);
    expect(findApps(_apps, ' '), isEmpty);
  });

  testWidgets('search opens the first app, a contact, or asks the tiger', (tester) async {
    final calls = <String>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(Phone.channel, (call) async {
      switch (call.method) {
        case 'apps':
          return [for (final app in _apps) {'id': app.id, 'name': app.name}];
        case 'contacts':
          return [if (call.arguments == 'Eva') {'id': '7', 'name': 'Eva'}];
        case 'icon':
          return null;
      }
      calls.add('${call.method} ${call.arguments}');
      return null;
    });
    Future<void> show(String screen) async {
      await messenger.handlePlatformMessage(
        Phone.channel.name,
        const StandardMethodCodec().encodeMethodCall(MethodCall('show', screen)),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(const Screens(phone: Phone()));
    for (final text in ['mai', 'Eva', 'why is the sky blue']) {
      await show('search');
      expect(tester.testTextInput.isVisible, isTrue, reason: 'the keyboard is there at once');
      await tester.enterText(find.byType(EditableText), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }
    expect(calls, ['openApp c', 'openContact 7', 'askTiger why is the sky blue']);

    await show('apps');
    await tester.tap(find.text('Google Maps'));
    await tester.longPress(find.text('Mail'));
    await tester.pumpAndSettle();
    expect(calls.skip(3), ['openApp b', 'openAppInfo c']);
  });
}
