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

  final String id;
  final String name;
}

/// The Kotlin side of the app, which knows the phone.
class Phone {
  const Phone();

  static const channel = MethodChannel('aio_home/screens');

  Future<List<PhoneApp>> apps() async {
    final apps = await channel.invokeListMethod<Map<Object?, Object?>>('apps');
    return [for (final app in apps!) PhoneApp(id: app['id']! as String, name: app['name']! as String)];
  }

  Future<Uint8List?> icon(PhoneApp app) => channel.invokeMethod<Uint8List>('icon', app.id);

  Future<List<PhoneContact>> contacts(String text) async {
    final contacts = await channel.invokeListMethod<Map<Object?, Object?>>('contacts', text);
    return [
      for (final contact in contacts!) PhoneContact(id: contact['id']! as String, name: contact['name']! as String),
    ];
  }

  Future<void> openApp(PhoneApp app) => channel.invokeMethod('openApp', app.id);

  Future<void> openAppInfo(PhoneApp app) => channel.invokeMethod('openAppInfo', app.id);

  Future<void> openContact(PhoneContact contact) => channel.invokeMethod('openContact', contact.id);

  Future<void> askTiger(String text) => channel.invokeMethod('askTiger', text);
}
