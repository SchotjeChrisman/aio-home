import 'package:flutter/widgets.dart';

import 'home_layout.dart';
import 'home_model.dart';
import 'motion.dart';

/// The menu of an item, beside the place of its icon.
class ItemMenuRequest {
  const ItemMenuRequest({required this.item, required this.shelf, required this.place});

  final GridItem item;
  final Shelf shelf;
  final Rect place;
}

/// A folder that was opened from the place of its icon.
class OpenedFolder {
  const OpenedFolder({required this.id, required this.isAtHome, required this.place});

  final String id;
  final bool isAtHome;
  final Rect place;
}

/// What is open over the tiger. One thing can be open over another: a menu over a folder
/// over the app list.
class Stage {
  Stage(TickerProvider vsync)
    : library = Sheet(vsync: vsync, opensUpwards: true),
      search = Sheet(vsync: vsync, opensUpwards: false);

  final Sheet library;
  final Sheet search;
  final folder = ValueNotifier<OpenedFolder?>(null);
  final menu = ValueNotifier<ItemMenuRequest?>(null);

  /// The finger that carries an item, on the screen.
  Offset? carrying;

  late final Listenable changes = Listenable.merge([library, search, folder, menu]);

  bool get isTigerFree => !library.isOpen && !search.isOpen && folder.value == null && menu.value == null;

  /// Closes what is on top. False when nothing was open.
  bool closeTop() {
    if (menu.value != null) {
      menu.value = null;
    } else if (folder.value != null) {
      folder.value = null;
    } else if (search.isOpen) {
      search.close();
    } else if (library.isOpen) {
      library.close();
    } else {
      return false;
    }
    return true;
  }

  void closeAll() {
    while (closeTop()) {}
  }

  /// Without movement, for when another app is in front.
  void closeAllUnseen() {
    menu.value = null;
    folder.value = null;
    search.closeUnseen();
    library.closeUnseen();
  }

  void dispose() {
    library.dispose();
    search.dispose();
    folder.dispose();
    menu.dispose();
  }
}

/// Gives everything below it the model and the stage, and rebuilds it when the model changes.
class HomeScope extends InheritedNotifier<HomeModel> {
  const HomeScope({super.key, required HomeModel model, required this.stage, required super.child})
    : super(notifier: model);

  final Stage stage;

  static HomeModel of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HomeScope>()!.notifier!;

  /// Without rebuilding for its changes.
  static HomeModel readFrom(BuildContext context) => context.getInheritedWidgetOfExactType<HomeScope>()!.notifier!;

  static Stage stageOf(BuildContext context) => context.getInheritedWidgetOfExactType<HomeScope>()!.stage;
}
