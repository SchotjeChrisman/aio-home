import 'package:flutter/widgets.dart';

import 'home_layout.dart';
import 'stage.dart';

/// Opens the app, or the folder, out of the place of its icon.
void openItem(BuildContext context, GridItem item, Rect place, {required bool isAtHome}) {
  final model = HomeScope.of(context);
  if (model.carried != null) return; // A second finger.
  switch (item) {
    case AppItem(:final app):
      model.phone.openApp(model.app(app), from: place);
    case Folder(:final id):
      HomeScope.stageOf(context).folder.value = OpenedFolder(id: id, isAtHome: isAtHome, place: place);
  }
}
