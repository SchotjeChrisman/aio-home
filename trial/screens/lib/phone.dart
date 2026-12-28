import 'package:flutter/services.dart';

/// An app on the phone, as the app list shows it.
class PhoneApp {
  const PhoneApp({required this.id, required this.name});

  /// Android's name for the app and its first screen.
  final String id;
  final String name;
}

/// Someone from the phone's contacts.
class PhoneContact {
  const PhoneContact({required this.id, required this.name});

  /// Android's address of the contact, which no app's name looks like.
  final String id;
  final String name;

  static bool isId(String id) => id.startsWith('content:');
}

/// The Kotlin side of the app, which knows the phone.
class Phone {
  const Phone();

  static const channel = MethodChannel('aio_home/screens');

  void listen(Future<void> Function(MethodCall call) onCall) => channel.setMethodCallHandler(onCall);

  Future<List<PhoneApp>> apps() async {
    final apps = await channel.invokeListMethod<Map<Object?, Object?>>('apps');
    return [for (final app in apps!) PhoneApp(id: app['id']! as String, name: app['name']! as String)];
  }

  /// A picture of which only the opacity counts.
  Future<Uint8List?> icon(PhoneApp app) => channel.invokeMethod<Uint8List>('icon', app.id);

  Future<List<PhoneContact>> contacts(String text) => _contactsFrom('contacts', text);

  Future<List<PhoneContact>> _contactsFrom(String method, Object argument) async {
    final contacts = await channel.invokeListMethod<Map<Object?, Object?>>(method, argument);
    return [
      for (final contact in contacts!) PhoneContact(id: contact['id']! as String, name: contact['name']! as String),
    ];
  }

  /// Good guesses for whom to open; the contacts in [used] come first.
  Future<List<PhoneContact>> suggestedContacts(List<String> used) => _contactsFrom('suggestedContacts', used);

  /// The app grows out of [from], the place of its icon on the screen.
  Future<void> openApp(PhoneApp app, {required Rect from}) => channel.invokeMethod('openApp', {
    'id': app.id,
    'left': from.left,
    'top': from.top,
    'width': from.width,
    'height': from.height,
  });

  Future<void> openAppInfo(PhoneApp app) => channel.invokeMethod('openAppInfo', app.id);

  Future<void> openContact(PhoneContact contact) => channel.invokeMethod('openContact', contact.id);

  Future<void> askTiger(String text) => channel.invokeMethod('askTiger', text);

  /// Starts the conversation, or ends it.
  Future<void> pressMicrophone() => channel.invokeMethod('pressMicrophone');

  Future<void> openTrial() => channel.invokeMethod('openTrial');

  Future<void> askForContacts() => channel.invokeMethod('askForContacts');

  /// The layout as it was saved, or null the first time.
  Future<String?> layout() => channel.invokeMethod<String>('layout');

  Future<void> saveLayout(String layout) => channel.invokeMethod('saveLayout', layout);

  /// What was opened how often, as it was saved, or null the first time.
  Future<String?> habits() => channel.invokeMethod<String>('habits');

  Future<void> saveHabits(String habits) => channel.invokeMethod('saveHabits', habits);

  /// From the top of the screen down to [height] the tiger feels a finger too.
  Future<void> shareTouches({required double height}) => channel.invokeMethod('shareTouches', height);

  /// The finger that is down now is not for the tiger after all.
  Future<void> takeTouch() => channel.invokeMethod('takeTouch');
}
