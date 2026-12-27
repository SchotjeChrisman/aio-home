import 'dart:convert';

/// What takes one place in a grid: an app or a folder of apps.
sealed class GridItem {
  const GridItem();

  /// Differs between any two items on the same grid.
  String get key;
  List<String> get apps;
}

class AppItem extends GridItem {
  const AppItem(this.app);

  final String app;

  @override
  String get key => app;

  @override
  List<String> get apps => [app];
}

class Folder extends GridItem {
  const Folder({required this.id, required this.name, required this.apps});

  final String id;
  final String name;

  @override
  final List<String> apps;

  @override
  String get key => 'folder:$id';

  Folder copyWith({String? id, String? name, List<String>? apps}) =>
      Folder(id: id ?? this.id, name: name ?? this.name, apps: apps ?? this.apps);
}

const homeColumns = 4;
const homeRows = 3;
const _slotCount = homeColumns * homeRows;

/// Where the apps are: the rows on the home screen, in which an app occurs once, and the
/// folders in the app list. Every change gives a new layout.
class HomeLayout {
  const HomeLayout({required this.slots, required this.folders});

  static final empty = HomeLayout(slots: List.filled(_slotCount, null), folders: const []);

  factory HomeLayout.fromJson(String text) {
    final json = jsonDecode(text) as Map<String, Object?>;
    final slots = [for (final item in json['slots']! as List) item == null ? null : _itemFromJson(item as Map)];
    return HomeLayout(
      slots: [for (var slot = 0; slot < _slotCount; slot++) slots.elementAtOrNull(slot)],
      folders: [for (final folder in json['folders']! as List) _itemFromJson(folder as Map) as Folder],
    );
  }

  final List<GridItem?> slots;
  final List<Folder> folders;

  bool get isHomeEmpty => slots.every((item) => item == null);

  String toJson() => jsonEncode({
    'slots': [for (final item in slots) item == null ? null : _itemToJson(item)],
    'folders': [for (final folder in folders) _itemToJson(folder)],
  });

  /// Without what is no longer on the phone.
  HomeLayout only(Set<String> installed) => _without((app) => !installed.contains(app), isAlsoInFolders: true);

  /// A folder of the app list can have other apps in the rows by now; it goes as a whole.
  HomeLayout removeFromHome(GridItem item) =>
      _with(slots: [for (final each in slots) each?.key == item.key ? null : each])._without(item.apps.contains);

  /// Puts [item] in [slot] and pushes what is there towards the nearest free place.
  /// Null when the rows are full.
  HomeLayout? place(GridItem item, int slot) {
    final slots = [...removeFromHome(item).slots];
    if (slots[slot] != null) {
      final free = _nearestFree(slots, slot);
      if (free == null) return null;
      final step = free > slot ? -1 : 1;
      for (var place = free; place != slot; place += step) {
        slots[place] = slots[place + step];
      }
    }
    slots[slot] = item;
    return _with(slots: slots);
  }

  HomeLayout? placeAnywhere(GridItem item) {
    final free = removeFromHome(item).slots.indexOf(null);
    return free < 0 ? null : place(item, free);
  }

  /// Puts [item] together with what is in [slot]; a new folder gets [newId].
  HomeLayout? combine(GridItem item, int slot, {required String newId}) {
    final rest = removeFromHome(item);
    final target = rest.slots[slot];
    if (target == null) return place(item, slot);
    final slots = [...rest.slots]..[slot] = _together(target, item, newId);
    return _with(slots: slots);
  }

  /// Puts [app] in the app list together with [onto], an app or a folder there.
  HomeLayout gather(String app, GridItem onto, {required String newId}) {
    final folders = _takeOut(this.folders, (each) => each == app);
    final index = folders.indexWhere((folder) => folder.key == onto.key);
    if (index >= 0) return _with(folders: folders..[index] = _together(folders[index], AppItem(app), newId));
    if (onto.apps.contains(app)) return this;
    return _with(folders: [...folders, _together(onto, AppItem(app), newId)]);
  }

  /// Puts [app] back between the others in the app list.
  HomeLayout release(String app) => _with(folders: _takeOut(folders, (each) => each == app));

  HomeLayout rename(String folderId, String name) {
    GridItem? renamed(GridItem? item) => item is Folder && item.id == folderId ? item.copyWith(name: name) : item;
    return HomeLayout(
      slots: [for (final item in slots) renamed(item)],
      folders: [for (final folder in folders) renamed(folder)! as Folder],
    );
  }

  /// A folder that was put on the home screen from the app list has the same id there.
  Folder? folder(String id, {required bool isAtHome}) =>
      (isAtHome ? slots : folders).whereType<Folder>().where((folder) => folder.id == id).firstOrNull;

  HomeLayout _with({List<GridItem?>? slots, List<Folder>? folders}) =>
      HomeLayout(slots: slots ?? this.slots, folders: folders ?? this.folders);

  HomeLayout _without(bool Function(String app) isGone, {bool isAlsoInFolders = false}) => HomeLayout(
    slots: [
      for (final item in slots)
        switch (item) {
          Folder() => _shrunk(item, isGone),
          AppItem() when isGone(item.app) => null,
          _ => item,
        },
    ],
    folders: isAlsoInFolders ? _takeOut(folders, isGone) : folders,
  );
}

int? _nearestFree(List<GridItem?> slots, int from) {
  for (var distance = 1; distance < slots.length; distance++) {
    for (final slot in [from + distance, from - distance]) {
      if (slot >= 0 && slot < slots.length && slots[slot] == null) return slot;
    }
  }
  return null;
}

Folder _together(GridItem target, GridItem added, String newId) => switch (target) {
  Folder() => target.copyWith(apps: {...target.apps, ...added.apps}.toList()),
  AppItem() => Folder(
    id: newId,
    name: added is Folder ? added.name : '',
    apps: {target.app, ...added.apps}.toList(),
  ),
};

/// A folder of one is that app again.
GridItem? _shrunk(Folder folder, bool Function(String app) isGone) {
  final left = [for (final app in folder.apps) if (!isGone(app)) app];
  return switch (left) {
    [] => null,
    [final app] => AppItem(app),
    _ => folder.copyWith(apps: left),
  };
}

List<Folder> _takeOut(List<Folder> folders, bool Function(String app) isGone) =>
    [for (final folder in folders) _shrunk(folder, isGone)].whereType<Folder>().toList();

GridItem _itemFromJson(Map<Object?, Object?> json) => switch (json) {
  {'app': final String app} => AppItem(app),
  {'id': final String id, 'name': final String name, 'apps': final List<Object?> apps} => Folder(
    id: id,
    name: name,
    apps: apps.cast<String>(),
  ),
  _ => throw FormatException('not an app or a folder', json),
};

Map<String, Object?> _itemToJson(GridItem item) => switch (item) {
  AppItem(:final app) => {'app': app},
  Folder(:final id, :final name, :final apps) => {'id': id, 'name': name, 'apps': apps},
};
