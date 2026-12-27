import 'package:flutter/foundation.dart';

import 'phone.dart';

/// The apps' own icons, each fetched once until the apps on the phone change.
class AppIcons {
  AppIcons(this._phone);

  final Phone _phone;
  final _latest = <String, Uint8List>{};
  final _fetches = <String, Future<Uint8List?>>{};

  /// The last known icon, to show while a newer one is fetched.
  Uint8List? latest(PhoneApp app) => _latest[app.id];

  Future<Uint8List?> fetch(PhoneApp app) => _fetches[app.id] ??= _fetch(app);

  void fetchAgain() => _fetches.clear();

  /// Without an icon the app still works, and the next change on the home screen tries again.
  Future<Uint8List?> _fetch(PhoneApp app) async {
    try {
      final icon = await _phone.icon(app);
      if (icon != null) _latest[app.id] = icon;
      return icon;
    } catch (error, stack) {
      _fetches.remove(app.id);
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'app icons'));
      return null;
    }
  }
}
