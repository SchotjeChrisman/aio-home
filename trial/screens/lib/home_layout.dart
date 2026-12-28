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
const homeRows = 2;
const _slotCount = homeColumns * homeRows;

/// Where the apps are: in the rows on the home screen or in the app list, never in both and
/// never twice. Every change gives a new layout.
class HomeLayout {
  const HomeLayout({required this.slots, required this.library});

  static final empty = HomeLayout(slots: List.filled(_slotCount, null), library: const []);

  /// Earlier versions had more rows, and knew only the folders of the app list.
  factory HomeLayout.fromJson(String text) {
    final json = jsonDecode(text) as Map<String, Object?>;
    final saved = [for (final item in json['slots']! as List) item == null ? null : _itemFromJson(item as Map)];
    final slots = [for (var slot = 0; slot < _slotCount; slot++) saved.elementAtOrNull(slot)];
    final folders = <Folder>[];
    for (final item in saved.skip(_slotCount).nonNulls) {
      final free = slots.indexOf(null);
      if (free >= 0) {
        slots[free] = item;
      } else if (item is Folder) {
        folders.add(item);
      }
    }
    final library = [for (final item in (json['library'] ?? json['folders'])! as List) _itemFromJson(item as Map)];
    // What was on the home screen was in the app list too.
    final placed = {for (final item in [...slots.nonNulls, ...folders]) ...item.apps};
    // A folder on the home screen had the id of the one in the app list, which can hold other apps by now.
    final ids = {for (final item in [...slots, ...folders]) if (item is Folder) item.id};
    final listed = [
      for (final item in _withoutApps(library, placed.contains))
        item is Folder && ids.contains(item.id) ? item.copyWith(id: '${item.id}-listed') : item,
    ];
    return HomeLayout(slots: slots, library: [...folders, ...listed]);
  }

  final List<GridItem?> slots;

  /// What has a place of its own in the app list, in order. Apps that are nowhere come after it,
  /// from A to Z; until the list is sorted by hand, only its folders are here.
  final List<GridItem> library;

  bool get isHomeEmpty => slots.every((item) => item == null);

  Set<String> get apps => {for (final item in [...slots.nonNulls, ...library]) ...item.apps};

  String toJson() => jsonEncode({
    'slots': [for (final item in slots) item == null ? null : _itemToJson(item)],
    'library': [for (final item in library) _itemToJson(item)],
  });

  /// Without what is no longer on the phone.
  HomeLayout only(Set<String> installed) => _without((app) => !installed.contains(app));

  /// As if [item] was nowhere.
  HomeLayout without(GridItem item) => _without(item.apps.contains);

  /// Gives [item] back to the app list, where a folder stays a folder.
  HomeLayout removeFromHome(GridItem item) {
    final rest = without(item);
    return item is Folder ? rest._with(library: [...rest.library, item]) : rest;
  }

  /// Puts [item] in [slot] and pushes what is there towards the nearest free place.
  /// Null when the rows are full.
  HomeLayout? place(GridItem item, int slot) {
    final rest = without(item);
    final slots = [...rest.slots];
    if (slots[slot] != null) {
      final free = _nearestFree(slots, slot);
      if (free == null) return null;
      final step = free > slot ? -1 : 1;
      for (var place = free; place != slot; place += step) {
        slots[place] = slots[place + step];
      }
    }
    slots[slot] = item;
    return rest._with(slots: slots);
  }

  HomeLayout? placeAnywhere(GridItem item) {
    final free = without(item).slots.indexOf(null);
    return free < 0 ? null : place(item, free);
  }

  /// Puts [item] together with what is in [slot]; a new folder gets [newId].
  HomeLayout? combine(GridItem item, int slot, {required String newId}) {
    final rest = without(item);
    final target = rest.slots[slot];
    if (target == null) return place(item, slot);
    final slots = [...rest.slots]..[slot] = _together(target, item, newId);
    return rest._with(slots: slots);
  }

  /// Puts [app] in the app list together with [onto], an app or a folder there.
  HomeLayout gather(String app, GridItem onto, {required String newId}) {
    if (onto.apps.contains(app)) return this;
    final rest = release(app);
    final library = [...rest.library];
    final index = library.indexWhere((item) => item.key == onto.key);
    final folder = _together(index < 0 ? onto : library[index], AppItem(app), newId);
    index < 0 ? library.add(folder) : library[index] = folder;
    return rest._with(library: library);
  }

  /// Takes [app] out of its folder in the app list.
  HomeLayout release(String app) => _with(library: _withoutApps(library, (each) => each == app));

  /// Sorts the app list as in [order], which has [item] in its new place.
  HomeLayout arrange(GridItem item, List<GridItem> order) => _with(
    library: [for (final each in order) each.key == item.key ? each : _shrunk(each, item.apps.contains)].nonNulls.toList(),
  );

  HomeLayout rename(String folderId, String name) {
    GridItem renamed(GridItem item) => item is Folder && item.id == folderId ? item.copyWith(name: name) : item;
    return HomeLayout(
      slots: [for (final item in slots) item == null ? null : renamed(item)],
      library: [for (final item in library) renamed(item)],
    );
  }

  Folder? folder(String id, {required bool isAtHome}) =>
      (isAtHome ? slots : library).whereType<Folder>().where((folder) => folder.id == id).firstOrNull;

  HomeLayout _with({List<GridItem?>? slots, List<GridItem>? library}) =>
      HomeLayout(slots: slots ?? this.slots, library: library ?? this.library);

  HomeLayout _without(bool Function(String app) isGone) => HomeLayout(
    slots: [for (final item in slots) item == null ? null : _shrunk(item, isGone)],
    library: _withoutApps(library, isGone),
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
GridItem? _shrunk(GridItem item, bool Function(String app) isGone) {
  final left = [for (final app in item.apps) if (!isGone(app)) app];
  return switch ((item, left)) {
    (_, []) => null,
    (Folder(), [final app]) => AppItem(app),
    (Folder(), _) => (item as Folder).copyWith(apps: left),
    (AppItem(), _) => item,
  };
}

/// In a list that is not sorted by hand, the last app of a folder goes back between the others.
List<GridItem> _withoutApps(List<GridItem> library, bool Function(String app) isGone) {
  final isSorted = library.any((item) => item is AppItem);
  final left = [for (final item in library) _shrunk(item, isGone)].nonNulls;
  return [for (final item in left) if (isSorted || item is Folder) item];
}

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
