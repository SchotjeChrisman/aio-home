import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'aio/components/pressable.dart';
import 'aio/design/icons.dart';
import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'motion.dart';

/// As the Kotlin side names them.
enum TalkState { over, starting, listening, thinking, speaking }

const microphoneSize = 68.0;
const _talkingWidth = 228.0;
const _iconSize = 28.0;
const _pressedScale = 0.95;
const _movement = Duration(milliseconds: 1100);
const _widestRing = 9.0;
const _onDark = Color(0xFFFFFFFF);
const _onGold = Color(0xFF18181B);

/// Starts the conversation. While there is one it is a wide bar that says how it stands, and
/// a tap anywhere on it ends the conversation.
class MicrophoneButton extends StatefulWidget {
  const MicrophoneButton({super.key, required this.state, required this.onPress});

  final TalkState state;
  final VoidCallback onPress;

  @override
  State<MicrophoneButton> createState() => _MicrophoneButtonState();
}

class _MicrophoneButtonState extends State<MicrophoneButton> with SingleTickerProviderStateMixin {
  late final _moving = AnimationController(vsync: this, duration: _movement);
  var _isPressed = false;

  bool get _isTalking => widget.state != TalkState.over;

  @override
  void initState() {
    super.initState();
    if (_isTalking) _moving.repeat();
  }

  @override
  void didUpdateWidget(MicrophoneButton old) {
    super.didUpdateWidget(old);
    if (!_isTalking) {
      _moving.stop();
    } else if (!_moving.isAnimating) {
      _moving.repeat();
    }
  }

  @override
  void dispose() {
    _moving.dispose();
    super.dispose();
  }

  void _press() {
    HapticFeedback.lightImpact();
    widget.onPress();
  }

  void _setPressed(bool isPressed) => setState(() => _isPressed = isPressed);

  void _onTapUp(TapUpDetails details) {
    if ((Offset.zero & context.size!).contains(details.localPosition)) _press();
  }

  String get _label => switch (widget.state) {
    TalkState.over => 'Talk to the tiger',
    TalkState.starting => 'One moment',
    TalkState.listening => 'Listening',
    TalkState.thinking => 'Thinking',
    TalkState.speaking => 'Speaking',
  };

  (Color, Color) _coloursOf(AioColours colours) => switch (widget.state) {
    TalkState.over => (colours.accent, colours.onAccent),
    TalkState.starting => (colours.muted, colours.background),
    TalkState.listening => (colours.agentMaroon, _onDark),
    TalkState.thinking => (colours.agentGold, _onGold),
    TalkState.speaking => (colours.agentNavy, _onDark),
  };

  @override
  Widget build(BuildContext context) {
    final (colour, onColour) = _coloursOf(AioTheme.of(context));
    return Pressable(
      onPress: _press,
      semanticLabel: _isTalking ? '$_label. End the conversation' : _label,
      builder: (context, _) => Listener(
        onPointerDown: (_) => _setPressed(true),
        onPointerUp: (_) => _setPressed(false),
        onPointerCancel: (_) => _setPressed(false),
        child: RawGestureDetector(
          excludeFromSemantics: true,
          gestures: {
            // A finger that slides over the button still presses it.
            TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              () => TapGestureRecognizer(preAcceptSlopTolerance: null, postAcceptSlopTolerance: null),
              (recognizer) => recognizer.onTapUp = _onTapUp,
            ),
          },
          child: AnimatedScale(
            scale: _isPressed ? _pressedScale : 1,
            duration: quick,
            child: ExcludeSemantics(child: _button(colour, onColour)),
          ),
        ),
      ),
    );
  }

  Widget _button(Color colour, Color onColour) => AnimatedContainer(
    duration: calm,
    curve: Curves.easeOutCubic,
    width: _isTalking ? _talkingWidth : microphoneSize,
    height: microphoneSize,
    decoration: BoxDecoration(color: colour, borderRadius: BorderRadius.circular(microphoneSize / 2)),
    child: Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        if (widget.state == TalkState.listening) _ring(colour),
        AnimatedSwitcher(
          duration: quick,
          child: _isTalking
              ? _status(onColour)
              : Center(child: AioIcon('voice', size: _iconSize, colour: onColour)),
        ),
      ],
    ),
  );

  /// Goes out from the button, again and again.
  Widget _ring(Color colour) => AnimatedBuilder(
    animation: _moving,
    builder: (context, _) {
      final width = _widestRing * _moving.value;
      return Positioned.fill(
        left: -width,
        top: -width,
        right: -width,
        bottom: -width,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: colour.withValues(alpha: 0.5 * (1 - _moving.value)), width: 3),
            borderRadius: BorderRadius.circular(microphoneSize / 2 + width),
          ),
        ),
      );
    },
  );

  Widget _status(Color colour) => OverflowBox(
    key: ValueKey(widget.state),
    // It does not fit yet while the button is still growing.
    minWidth: _talkingWidth,
    maxWidth: _talkingWidth,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AioSpace.s14),
      child: Row(
        children: [
          SizedBox.square(dimension: 40, child: Center(child: _sign(colour))),
          Expanded(
            child: Text(
              _label,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: AioType.s14SemiBold.copyWith(color: colour, fontSize: 16),
              textScaler: TextScaler.noScaling,
            ),
          ),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: colour.withValues(alpha: 0.18), shape: BoxShape.circle),
            child: AioIcon('close', size: 22, colour: colour),
          ),
        ],
      ),
    ),
  );

  Widget _sign(Color colour) => switch (widget.state) {
    TalkState.over || TalkState.listening => AioIcon('voice', size: _iconSize, colour: colour),
    TalkState.starting || TalkState.thinking => CustomPaint(size: const Size(28, 8), painter: _Dots(_moving, colour)),
    TalkState.speaking => CustomPaint(size: const Size(26, 26), painter: _Bars(_moving, colour)),
  };
}

/// Three dots that light up one after another.
class _Dots extends CustomPainter {
  _Dots(this.movement, this.colour) : super(repaint: movement);

  final Animation<double> movement;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    for (var dot = 0; dot < 3; dot++) {
      final light = 0.5 + 0.5 * cos(2 * pi * (movement.value - dot / 4));
      final centre = Offset(size.height / 2 + dot * (size.width - size.height) / 2, size.height / 2);
      canvas.drawCircle(centre, size.height / 2, Paint()..color = colour.withValues(alpha: 0.3 + 0.7 * light));
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.colour != colour;
}

/// Four bars that go up and down like a sound.
class _Bars extends CustomPainter {
  _Bars(this.movement, this.colour) : super(repaint: movement);

  final Animation<double> movement;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    const count = 4;
    final width = size.width / (2 * count - 1);
    for (var bar = 0; bar < count; bar++) {
      final height = size.height * (0.6 + 0.4 * sin(2 * pi * (2 * movement.value + bar * 0.3)));
      final place = Rect.fromLTWH(2 * bar * width, (size.height - height) / 2, width, height);
      canvas.drawRRect(RRect.fromRectAndRadius(place, Radius.circular(width / 2)), Paint()..color = colour);
    }
  }

  @override
  bool shouldRepaint(_Bars old) => old.colour != colour;
}

/// What the tiger says when it does not say it aloud. A tap puts it away.
class Bubble extends StatelessWidget {
  const Bubble({super.key, required this.text, required this.highest, required this.onTap});

  final String text;
  final double highest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    return AnimatedSwitcher(
      duration: calm,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, progress) => FadeTransition(
        opacity: progress,
        child: ScaleTransition(
          scale: progress.drive(Tween(begin: 0.9, end: 1)),
          alignment: Alignment.bottomCenter,
          child: child,
        ),
      ),
      child: text.isEmpty
          ? const SizedBox()
          : GestureDetector(
              onTap: onTap,
              child: AnimatedSize(
                duration: quick,
                alignment: Alignment.bottomCenter,
                child: Container(
                  constraints: BoxConstraints(maxHeight: highest),
                  padding: const EdgeInsets.symmetric(horizontal: AioSpace.s20, vertical: AioSpace.s14),
                  decoration: BoxDecoration(color: colours.field, borderRadius: BorderRadius.circular(AioRadius.s20)),
                  child: SingleChildScrollView(
                    child: Text(text, style: AioType.s15RegularParagraph.copyWith(color: colours.text)),
                  ),
                ),
              ),
            ),
    );
  }
}
