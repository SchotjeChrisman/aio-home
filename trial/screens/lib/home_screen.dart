import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'app_library.dart';
import 'folder_view.dart';
import 'home_model.dart';
import 'home_rows.dart';
import 'home_swipe.dart';
import 'item_menu.dart';
import 'motion.dart';
import 'search_screen.dart';
import 'stage.dart';
import 'talk.dart';

/// Where Godot draws the tiger, as parts of the screen; godot/home/tiger_home.tscn decides it.
const _tigerPlace = Rect.fromLTRB(0.17, 0.21, 0.91, 0.6);

const _spaceUnderRows = AioSpace.s8;
const _spaceAboveMicrophone = AioSpace.s16;
const _spaceUnderMicrophone = 2 * AioSpace.s16;

/// A stroke over the tiger is slower than this, in logical pixels a second.
const _swipeSpeedOverTiger = 700.0;

/// A finger opens search over this part of the screen's height.
const _searchWay = 0.4;
const _backShrink = 0.12;

/// Everything over the tiger. Where nothing is, the tiger shows through.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _model = HomeScope.readFrom(context);
  late final _stage = HomeScope.stageOf(context);
  final _microphone = GlobalKey();
  var _talk = TalkState.over;
  var _said = '';

  /// How far Android's back gesture is.
  var _back = 0.0;

  double? _sharedHeight;
  var _fingers = 0;

  /// Another number makes a search start empty.
  var _searches = 0;

  @override
  void initState() {
    super.initState();
    _stage.changes.addListener(_shareTouches);
    _stage.search.addListener(_onSearch);
    _stage.search.position.addListener(_startSearchAfresh);
    _model.phone.listen(_onCall);
  }

  @override
  void dispose() {
    _stage.changes.removeListener(_shareTouches);
    _stage.search.removeListener(_onSearch);
    _stage.search.position.removeListener(_startSearchAfresh);
    super.dispose();
  }

  Future<void> _onCall(MethodCall call) async {
    switch (call.method) {
      case 'home':
        _stage.isTigerFree ? _stage.library.open() : _stage.closeAll();
      case 'left':
        _stage.closeAllUnseen();
        setState(() => _back = 0);
      case 'backMoved':
        if (!_stage.isTigerFree) setState(() => _back = call.arguments as double);
      case 'back':
        _stage.closeTop();
        setState(() => _back = 0);
      case 'backCancelled':
        setState(() => _back = 0);
      case 'talk':
        setState(() => _talk = TalkState.values.byName(call.arguments as String));
      case 'say':
        setState(() => _said = call.arguments as String);
      case 'appsChanged':
        await _model.readApps();
      case 'contactsChanged':
        await _model.readSuggestedContacts();
    }
  }

  void _onSearch() {
    if (_stage.search.isOpen) {
      _model.phone.askForContacts();
      _model.readSuggestedContacts();
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  /// Once it is out of sight, so that nobody sees the old search go.
  void _startSearchAfresh() {
    if (_stage.search.position.value == 0 && !_stage.search.isOpen) setState(() => _searches++);
  }

  void _shareTouches() {
    final height = _stage.isTigerFree ? _heightAboveMicrophone(context) : 0.0;
    if (height == _sharedHeight) return;
    _sharedHeight = height;
    _model.phone.shareTouches(height: height);
  }

  double _rowsBottom(BuildContext context) => MediaQuery.viewPaddingOf(context).bottom + _spaceUnderRows;

  double _heightAboveMicrophone(BuildContext context) =>
      MediaQuery.sizeOf(context).height -
      _rowsBottom(context) -
      homeRowsHeight -
      _spaceUnderMicrophone -
      microphoneSize -
      _spaceAboveMicrophone;

  Sheet? _findSheet(Offset start, double moved, Duration time) {
    if (_model.carried != null || _isOnTalkingButton(start)) return null;
    final screen = MediaQuery.sizeOf(context);
    if (moved < 0) return start.dy > screen.height * _tigerPlace.bottom ? _stage.library : null;
    final part = Offset(start.dx / screen.width, start.dy / screen.height);
    final speed = moved / max(time.inMicroseconds, 1) * Duration.microsecondsPerSecond;
    return !_tigerPlace.contains(part) || speed > _swipeSpeedOverTiger ? _stage.search : null;
  }

  /// Ending a conversation must not turn into a swipe.
  bool _isOnTalkingButton(Offset place) {
    if (_talk == TalkState.over) return false;
    final button = _microphone.currentContext!.findRenderObject()! as RenderBox;
    return button.size.contains(button.globalToLocal(place));
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    _stage.library.way = screen.height;
    _stage.search.way = screen.height * _searchWay;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _shareTouches();
    });
    return Listener(
      onPointerDown: (_) => _fingers++,
      onPointerUp: (_) => _onFingerGone(),
      onPointerCancel: (_) => _onFingerGone(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RawGestureDetector(
            behavior: HitTestBehavior.translucent,
            gestures: {
              HomeSwipeRecognizer: GestureRecognizerFactoryWithHandlers<HomeSwipeRecognizer>(
                HomeSwipeRecognizer.new,
                (recognizer) => recognizer
                  ..findSheet = _findSheet
                  ..onStart = ((_) => _model.phone.takeTouch())
                  ..onUpdate = ((details) => recognizer.sheet!.drag(details.delta.dy))
                  ..onEnd = ((details) => recognizer.sheet!.letGo(details.primaryVelocity!)),
              ),
            },
            child: _behindSheets(_home(context)),
          ),
          _backing(isOnTop: _isTop(_stage.library), child: _librarySheet(screen)),
          _backing(isOnTop: _isTop(_stage.search), child: _searchSheet()),
          _backing(isOnTop: _stage.menu.value == null, child: const FolderView()),
          const ItemMenu(),
        ],
      ),
    );
  }

  bool _isTop(Sheet sheet) => sheet.isOpen && _stage.folder.value == null && _stage.menu.value == null;

  /// A tile that is gone cannot say that its item was let go.
  void _onFingerGone() {
    _fingers--;
    if (_fingers > 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _fingers == 0) _model.putDown();
    });
  }

  /// Shrinks what the back gesture is about to close.
  Widget _backing({required bool isOnTop, required Widget child}) => AnimatedScale(
    scale: isOnTop ? 1 - _backShrink * _back : 1,
    duration: _back == 0 ? calm : Duration.zero,
    curve: Curves.easeOutCubic,
    child: child,
  );

  /// The home screen makes way for the sheets.
  Widget _behindSheets(Widget child) => AnimatedBuilder(
    animation: Listenable.merge([_stage.library.position, _stage.search.position]),
    builder: (context, child) {
      final covered = max(_stage.library.position.value, _stage.search.position.value);
      return ColoredBox(
        color: AioTheme.of(context).background.withValues(alpha: covered * 0.6),
        child: Opacity(
          opacity: 1 - covered,
          child: Transform.scale(scale: 1 - 0.06 * covered, child: child),
        ),
      );
    },
    child: child,
  );

  Widget _home(BuildContext context) {
    final insets = MediaQuery.viewPaddingOf(context);
    final screen = MediaQuery.sizeOf(context);
    final isCarryingFromHome = HomeScope.of(context).carried?.isFromHome ?? false;
    return Stack(
      children: [
        Positioned(
          left: AioSpace.s24,
          right: AioSpace.s24,
          bottom: screen.height * (1 - _tigerPlace.top) + AioSpace.s8,
          child: Listener(
            onPointerDown: (_) => _model.phone.takeTouch(),
            child: Bubble(
              text: _said,
              highest: max(80, screen.height * _tigerPlace.top - insets.top - AioSpace.s16),
              onTap: () => setState(() => _said = ''),
            ),
          ),
        ),
        Positioned(
          top: insets.top,
          right: AioSpace.s8,
          child: _TrialButton(isHidden: isCarryingFromHome, onPress: _model.phone.openTrial),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: _rowsBottom(context) + homeRowsHeight + _spaceUnderMicrophone,
          child: Center(
            child: MicrophoneButton(key: _microphone, state: _talk, onPress: _model.phone.pressMicrophone),
          ),
        ),
        Positioned(
          left: AioSpace.s8,
          right: AioSpace.s8,
          bottom: _rowsBottom(context),
          child: const HomeRows(),
        ),
        Positioned(
          top: insets.top + AioSpace.s8,
          left: AioSpace.s24,
          right: AioSpace.s24,
          child: _RemovePlace(isShown: isCarryingFromHome),
        ),
      ],
    );
  }

  Widget _librarySheet(Size screen) => AnimatedBuilder(
    animation: _stage.library.position,
    builder: (context, child) {
      final openness = _stage.library.position.value;
      // Laid out while closed too, so that it opens without a wait.
      return Offstage(
        offstage: openness == 0,
        child: Transform.translate(offset: Offset(0, screen.height * (1 - openness)), child: child),
      );
    },
    child: const RepaintBoundary(child: AppLibrary()),
  );

  Widget _searchSheet() => AnimatedBuilder(
    animation: _stage.search.position,
    builder: (context, child) {
      final openness = _stage.search.position.value;
      return Offstage(
        offstage: openness == 0,
        child: Opacity(
          opacity: openness,
          child: Transform.translate(offset: Offset(0, -64 * (1 - openness)), child: child),
        ),
      );
    },
    child: AioPage(
      child: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (details) => _stage.search.drag(details.delta.dy),
          onVerticalDragEnd: (details) => _stage.search.letGo(details.primaryVelocity!),
          child: SearchScreen(
            key: ValueKey(_searches),
            sheet: _stage.search,
            onAsked: _stage.search.close,
          ),
        ),
      ),
    ),
  );
}

/// Measuring is only for the trial.
class _TrialButton extends StatelessWidget {
  const _TrialButton({required this.isHidden, required this.onPress});

  final bool isHidden;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: isHidden ? 0 : 1,
    duration: quick,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPress,
      child: Padding(
        padding: const EdgeInsets.all(AioSpace.s14),
        child: Text('Trial', style: AioType.s13Regular.copyWith(color: AioTheme.of(context).muted)),
      ),
    ),
  );
}

/// An item of the home screen that is let go here goes away from it; the app stays on the phone.
class _RemovePlace extends StatelessWidget {
  const _RemovePlace({required this.isShown});

  final bool isShown;

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    return IgnorePointer(
      ignoring: !isShown,
      child: AnimatedSlide(
        offset: isShown ? Offset.zero : const Offset(0, -0.4),
        duration: calm,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: isShown ? 1 : 0,
          duration: calm,
          child: DragTarget<Carried>(
            onWillAcceptWithDetails: (_) {
              HapticFeedback.selectionClick();
              return true;
            },
            onAcceptWithDetails: (details) {
              final model = HomeScope.of(context);
              model.change((layout, _) => layout.removeFromHome(details.data.item));
              model.putDown();
            },
            builder: (context, over, _) => AnimatedContainer(
              duration: quick,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: over.isEmpty ? colours.field : colours.agentMaroon,
                borderRadius: BorderRadius.circular(AioRadius.s20),
              ),
              child: Text(
                'Remove from the home screen',
                style: AioType.s14SemiBold.copyWith(color: over.isEmpty ? colours.text : const Color(0xFFFFFFFF)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
