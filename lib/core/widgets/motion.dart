import 'package:flutter/material.dart';

/// Shared motion for the app: one curve, short durations, nothing loops.
/// Every helper falls back to "no animation" when the system asks for reduced motion.
const motionCurve = Curves.easeOutCubic;

bool reducedMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

/// Fades and lifts [child] in once, [index] steps after the first sibling (capped at 7).
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _stepMs = 55;
  static const _durationMs = 420;
  late final int _delayMs = (widget.index > 7 ? 7 : widget.index) * _stepMs;
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _durationMs + _delayMs),
  )..forward();
  late final _t = CurvedAnimation(
    parent: _c,
    curve: Interval(_delayMs / (_durationMs + _delayMs), 1, curve: motionCurve),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reducedMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - _t.value)),
          child: child,
        ),
      ),
    );
  }
}

/// Wraps each item in a [Reveal] so a screen settles in top to bottom.
List<Widget> staggered(List<Widget> items) => [
  for (var i = 0; i < items.length; i++) Reveal(index: i, child: items[i]),
];

/// A whole number that counts up on first show and eases to new values.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, this.style, this.suffix = ''});
  final int value;
  final TextStyle? style;
  final String suffix;

  // Screen readers get the final value, not every step of the count.
  @override
  Widget build(BuildContext context) => Semantics(
    label: '$value$suffix',
    excludeSemantics: true,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 800),
      curve: motionCurve,
      builder: (_, v, _) => Text('${v.round()}$suffix', style: style),
    ),
  );
}

/// Shrinks slightly while a finger is down; taps still reach [child].
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.depth = 0.96});
  final Widget child;
  final double depth; // scale while pressed

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down && !reducedMotion(context) ? widget.depth : 1,
      // Compress quickly, then relax back with a slight overshoot.
      duration: Duration(milliseconds: _down ? 90 : 320),
      curve: _down ? Curves.easeOut : Curves.easeOutBack,
      child: widget.child,
    ),
  );
}

/// A text field gives a small squeeze-and-relax when it gains focus.
class FocusPulse extends StatefulWidget {
  const FocusPulse({super.key, required this.child});
  final Widget child;

  @override
  State<FocusPulse> createState() => _FocusPulseState();
}

class _FocusPulseState extends State<FocusPulse> {
  bool _squeezed = false;

  Future<void> _pulse(bool focused) async {
    if (!focused || reducedMotion(context)) return;
    setState(() => _squeezed = true);
    await Future<void>.delayed(const Duration(milliseconds: 90));
    if (mounted) setState(() => _squeezed = false);
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: _pulse,
    child: AnimatedScale(
      scale: _squeezed ? 0.985 : 1,
      duration: Duration(milliseconds: _squeezed ? 90 : 320),
      curve: _squeezed ? Curves.easeOut : Curves.easeOutBack,
      child: widget.child,
    ),
  );
}
