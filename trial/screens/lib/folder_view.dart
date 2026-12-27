import 'dart:math';

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import 'aio/components/inputs/field_text.dart';
import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'app_opening.dart';
import 'carry.dart';
import 'home_layout.dart';
import 'home_model.dart';
import 'item_tile.dart';
import 'motion.dart';
import 'stage.dart';

const _columns = 3;
const _mostRows = 4;
const _tileWidth = 96.0;
const _nameHeight = 52.0;

/// Shows the folder that is open: it grows out of its icon and goes back into it.
class FolderView extends StatefulWidget {
  const FolderView({super.key});

  @override
  State<FolderView> createState() => _FolderViewState();
}

class _FolderViewState extends State<FolderView> with SingleTickerProviderStateMixin {
  late final _stage = HomeScope.stageOf(context);
  late final _openness = AnimationController(vsync: this);

  /// Stays while it closes, and while one of its apps is under the finger.
  OpenedFolder? _shown;

  @override
  void initState() {
    super.initState();
    _stage.folder.addListener(_follow);
  }

  @override
  void dispose() {
    _stage.folder.removeListener(_follow);
    _openness.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    HomeScope.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _tidy());
  }

  void _follow() {
    final folder = _stage.folder.value;
    if (folder == null) {
      FocusManager.instance.primaryFocus?.unfocus();
    } else {
      setState(() => _shown = folder);
    }
    final goal = folder == null ? 0.0 : 1.0;
    _openness
        .animateWith(SpringSimulation(settling, _openness.value, goal, 0, snapToEnd: true))
        .whenComplete(_tidy);
    if (folder == null) setState(() {});
  }

  /// Lets go of a folder that has closed, or that lost its apps.
  void _tidy() {
    final shown = _shown;
    if (!mounted || shown == null) return;
    final model = HomeScope.of(context);
    final isGone = model.layout.folder(shown.id, isAtHome: shown.isAtHome) == null;
    if (isGone && _stage.folder.value?.id == shown.id) _close();
    final isClosed = _stage.folder.value == null && !_openness.isAnimating && model.carried == null;
    if (isGone || isClosed) setState(() => _shown = null);
  }

  void _close() => _stage.folder.value = null;

  /// The card itself takes nothing, so the finger has left it. The app goes on to the grid behind.
  void _onLeftCard(DragTargetDetails<Carried> details) {
    if (_stage.menu.value == null) _close();
  }

  @override
  Widget build(BuildContext context) {
    final model = HomeScope.of(context);
    final shown = _shown;
    if (shown == null) return const SizedBox();
    final folder = model.layout.folder(shown.id, isAtHome: shown.isAtHome);
    if (folder == null) return const SizedBox();
    return IgnorePointer(
      ignoring: _stage.folder.value == null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DragTarget<Carried>(
            onMove: _onLeftCard,
            builder: (context, _, _) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _close,
              child: FadeTransition(
                opacity: _openness,
                child: ColoredBox(color: AioTheme.of(context).background.withValues(alpha: 0.7)),
              ),
            ),
          ),
          Center(
            child: _GrowingFrom(
              place: shown.place,
              openness: _openness,
              child: _Card(folder: folder, isAtHome: shown.isAtHome),
            ),
          ),
        ],
      ),
    );
  }
}

/// Moves and scales [child] between [place] and its own place.
class _GrowingFrom extends StatelessWidget {
  const _GrowingFrom({required this.place, required this.openness, required this.child});

  final Rect place;
  final Animation<double> openness;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).center(Offset.zero);
    return AnimatedBuilder(
      animation: openness,
      builder: (context, child) {
        final value = openness.value;
        return Opacity(
          opacity: min(1, value * 2.5),
          child: Transform.translate(
            offset: (place.center - screen) * (1 - value),
            child: Transform.scale(scale: 0.2 + 0.8 * value, child: child),
          ),
        );
      },
      child: child,
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.folder, required this.isAtHome});

  final Folder folder;
  final bool isAtHome;

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    final model = HomeScope.of(context);
    final rows = min((folder.apps.length / _columns).ceil(), _mostRows);
    return GestureDetector(
      onTap: () {}, // Not for the closing area behind the card.
      child: Container(
        width: _columns * _tileWidth + 2 * AioSpace.s16,
        padding: const EdgeInsets.all(AioSpace.s16),
        decoration: BoxDecoration(
          color: Color.alphaBlend(colours.surface, colours.background),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: colours.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: _nameHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AioSpace.s12, vertical: AioSpace.s6),
                child: FieldText(
                  value: folder.name,
                  placeholder: 'Name this folder',
                  style: AioType.s16Bold.copyWith(color: colours.text),
                  onChange: (name) => model.change((layout, _) => layout.rename(folder.id, name)),
                  onSubmit: () => FocusManager.instance.primaryFocus?.unfocus(),
                ),
              ),
            ),
            SizedBox(
              height: rows * tileHeight,
              child: GridView.count(
                crossAxisCount: _columns,
                childAspectRatio: _tileWidth / tileHeight,
                padding: EdgeInsets.zero,
                children: [
                  for (final app in folder.apps)
                    Carry(
                      key: ValueKey(app),
                      item: AppItem(app),
                      shelf: isAtHome ? Shelf.folderAtHome : Shelf.folderInLibrary,
                      child: ItemTile(
                        item: AppItem(app),
                        onOpen: (place) => openItem(context, AppItem(app), place, isAtHome: isAtHome),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
