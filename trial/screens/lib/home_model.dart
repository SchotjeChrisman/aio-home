import 'package:flutter/widgets.dart';

import 'app_icons.dart';
import 'habits.dart';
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
  var _habits = Habits.none;
  var _suggestedContacts = const <PhoneContact>[];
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

  /// The app list: what has a place there, then the apps that are nowhere yet.
  List<GridItem> get library {
    final placed = layout.apps;
    return [
      ...layout.library,
      for (final id in _apps.keys)
        if (!placed.contains(id)) AppItem(id),
    ];
  }

  /// What was opened most, without the apps that are in sight on the home screen anyway.
  List<PhoneApp> suggestedApps(int count) {
    final inSight = {for (final item in layout.slots) if (item is AppItem) item.app};
    final others = _apps.keys.where((id) => !inSight.contains(id));
    return [for (final id in _habits.strongestFirst(others, DateTime.now()).take(count)) _apps[id]!];
  }

  /// Who was opened most, then favourites, then who was changed last.
  List<PhoneContact> get suggestedContacts => _suggestedContacts;

  String nameOf(GridItem item) => switch (item) {
    AppItem(:final app) => this.app(app).name,
    Folder(name: '') => 'Folder',
    Folder(:final name) => name,
  };

  Future<void> read() async {
    final saved = await phone.layout();
    if (saved != null) _saved = _read(saved, HomeLayout.fromJson, HomeLayout.empty);
    final habits = await phone.habits();
    if (habits != null) _habits = _read(habits, Habits.fromJson, Habits.none);
    await readApps();
    await readSuggestedContacts();
  }

  Future<void> readSuggestedContacts() async {
    final used = _habits.ids(DateTime.now()).where(PhoneContact.isId).toList();
    _suggestedContacts = await phone.suggestedContacts(used);
    notifyListeners();
  }

  Future<void> openApp(PhoneApp app, {required Rect from}) {
    _addHabit(app.id);
    return phone.openApp(app, from: from);
  }

  Future<void> openContact(PhoneContact contact) {
    _addHabit(contact.id);
    return phone.openContact(contact);
  }

  /// Nothing is told to redraw, because the screen is about to make way.
  void _addHabit(String id) {
    _habits = _habits.after(id, DateTime.now());
    phone.saveHabits(_habits.toJson());
  }

  /// The apps are worth more than their places, so what cannot be read starts afresh.
  T _read<T>(String saved, T Function(String saved) read, T afresh) {
    try {
      return read(saved);
    } catch (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'home layout'));
      return afresh;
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

