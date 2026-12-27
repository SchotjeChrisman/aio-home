import 'package:flutter/widgets.dart';

import 'aio/components/pressable.dart';
import 'aio/design/icons.dart';
import 'aio/design/theme.dart';
import 'aio/design/tokens.g.dart';
import 'motion.dart';

/// As the Kotlin side names them.
enum TalkState { over, listening, thinking, speaking }

const microphoneSize = 68.0;
const _iconSize = 28.0;
const _pressedScale = 0.92;
const _breath = Duration(milliseconds: 1100);
const _widestRing = 0.28;

/// Starts and ends the conversation, and shows how it stands with AIO's three agent colours.
class MicrophoneButton extends StatefulWidget {
  const MicrophoneButton({super.key, required this.state, required this.onPress});

  final TalkState state;
  final VoidCallback onPress;

  @override
  State<MicrophoneButton> createState() => _MicrophoneButtonState();
}

class _MicrophoneButtonState extends State<MicrophoneButton> with SingleTickerProviderStateMixin {
  late final _breathing = AnimationController(vsync: this, duration: _breath);

  @override
  void didUpdateWidget(MicrophoneButton old) {
    super.didUpdateWidget(old);
    if (widget.state == old.state) return;
    if (widget.state == TalkState.over) {
      _breathing.animateTo(0, duration: calm);
    } else if (!_breathing.isAnimating) {
      _breathing.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breathing.dispose();
    super.dispose();
  }

  Color _colour(AioColours colours) => switch (widget.state) {
    TalkState.over => colours.accent,
    TalkState.listening => colours.agentMaroon,
    TalkState.thinking => colours.agentGold,
    TalkState.speaking => colours.agentNavy,
  };

  @override
  Widget build(BuildContext context) {
    final colours = AioTheme.of(context);
    final colour = _colour(colours);
    final isOver = widget.state == TalkState.over;
    return Pressable(
      onPress: widget.onPress,
      semanticLabel: isOver ? 'Talk to the tiger' : 'End the conversation',
      builder: (context, states) => AnimatedScale(
        scale: states.contains(WidgetState.pressed) ? _pressedScale : 1,
        duration: quick,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            ScaleTransition(
              scale: _breathing.drive(Tween(begin: 1.0, end: 1 + _widestRing).chain(CurveTween(curve: Curves.easeInOut))),
              child: _circle(colour.withValues(alpha: isOver ? 0 : 0.25)),
            ),
            _circle(colour),
            AioIcon('voice', size: _iconSize, colour: isOver ? colours.onAccent : const Color(0xFFFFFFFF)),
          ],
        ),
      ),
    );
  }

  Widget _circle(Color colour) => AnimatedContainer(
    duration: calm,
    width: microphoneSize,
    height: microphoneSize,
    decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
  );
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
