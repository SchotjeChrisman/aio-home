import 'package:flutter/widgets.dart';

import 'app_icons.dart';
import 'home_layout.dart';
import 'phone.dart';

/// Where an item is, or was picked up.
enum Shelf { home, library, folderAtHome, folderInLibrary }

/// An item under the finger.
class Carried {
  const Carried(this.item, this.from, {required this.size});

  final GridItem item;
  final Shelf from;

  /// Of its tile.
  final Size size;

  /// The middle of the tile when its corner is at [corner].
  Offset middleAt(Offset corner) => corner + size.center(Offset.zero);

  bool get isFromHome => from == Shelf.home || from == Shelf.folderAtHome;
}

/// Where an item was let go; it moves from there to its place.
class Landing {
  const Landing(this.key, this.shelf, this.middle);

  final String key;
  final Shelf shelf;
  final Offset middle;
}

/// The apps and where they are, shared by everything on the home screen.
class HomeModel extends ChangeNotifier {
  HomeModel(this.phone);

  final Phone phone;
  late final icons = AppIcons(phone);
  var _apps = <String, PhoneApp>{};
  var _saved = HomeLayout.empty;
  Carried? _carried;
  Landing? _landing;

  /// From A to Z.
  Iterable<PhoneApp> get apps => _apps.values;
  PhoneApp app(String id) => _apps[id]!;
  bool get isRead => _apps.isNotEmpty;

  /// What is gone stays saved until the next change, because an update can take an app away for a moment.
  late HomeLayout layout = _saved;

  Carried? get carried => _carried;
  Landing? get landing => _landing;

  /// The app list: folders first, then the apps that are in none.
  List<GridItem> get library {
    final inFolders = {for (final folder in layout.folders) ...folder.apps};
    final folders = [...layout.folders]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return [
      ...folders,
      for (final id in _apps.keys)
        if (!inFolders.contains(id)) AppItem(id),
    ];
  }

  String nameOf(GridItem item) => switch (item) {
    AppItem(:final app) => this.app(app).name,
    Folder(name: '') => 'Folder',
    Folder(:final name) => name,
  };

  Future<void> read() async {
    final saved = await phone.layout();
    if (saved != null) _saved = _read(saved);
    await readApps();
  }

  /// The apps are worth more than their places, so a layout that cannot be read starts afresh.
  HomeLayout _read(String saved) {
    try {
      return HomeLayout.fromJson(saved);
    } catch (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'home layout'));
      return HomeLayout.empty;
    }
  }

  Future<void> readApps() async {
    _apps = {for (final app in await phone.apps()) app.id: app};
    layout = _saved.only(_apps.keys.toSet());
    icons.fetchAgain();
    notifyListeners();
  }

  void pickUp(Carried carried) {
    _carried = carried;
    _landing = null;
    notifyListeners();
  }

  /// The finger let go at [middle], after which the item moves to its place on [shelf].
  void putDown({Offset? middle, Shelf? shelf}) {
    final carried = _carried;
    if (carried == null) return;
    _carried = null;
    if (middle != null) _landing = Landing(carried.item.key, shelf ?? carried.from, middle);
    notifyListeners();
  }

  /// False when there is no room.
  bool change(HomeLayout? Function(HomeLayout layout, String newId) make) {
    final changed = make(layout, DateTime.now().microsecondsSinceEpoch.toString())
        // An open menu or a carried item can be of an app that was removed meanwhile.
        ?.only(_apps.keys.toSet());
    if (changed == null) return false;
    layout = changed;
    _saved = changed;
    phone.saveLayout(changed.toJson());
    notifyListeners();
    return true;
  }
}

