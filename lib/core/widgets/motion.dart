import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// Shared motion for the app: one curve, short durations, nothing loops.
/// Every helper falls back to "no animation" when the system asks for reduced motion.
const motionCurve = Curves.easeOutCubic;

bool reducedMotion(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Wipes [child] in from the top with a soft mask edge and a small lift, [index] steps after
/// the first sibling (capped at 7). A mask, not a fade, so it reads as an entrance (D-093 rule 5).
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0, this.animate = true});
  final Widget child;
  final int index;
  final bool animate;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _stepMs = 55;
  static const _durationMs = 420;
  late final int _delayMs = (widget.index > 7 ? 7 : widget.index) * _stepMs;
  // Decided once: a rebuild (data arriving) must not cut a running entrance short.
  late final bool _on = widget.animate;
  // Created in initState, not lazily: a lazy controller first touched in dispose() would make a
  // ticker on a deactivated element.
  late final AnimationController _c;
  late final CurvedAnimation _t;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _durationMs + _delayMs),
      value: _on ? 0 : 1,
    )..forward();
    _t = CurvedAnimation(
      parent: _c,
      curve: Interval(_delayMs / (_durationMs + _delayMs), 1, curve: motionCurve),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_on || reducedMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) {
        final t = _t.value;
        if (t >= 1) return child!;
        // The visible edge runs from above the top to past the bottom; 0.25 is its soft fade.
        final edge = -0.25 + 1.5 * t;
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [Colors.white, Colors.transparent],
            stops: [edge.clamp(0.0, 1.0), (edge + 0.25).clamp(0.0, 1.0)],
          ).createShader(r),
          child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
        );
      },
    );
  }
}

final _seen = <String>{};

/// Wraps each item in a [Reveal] so a screen settles in top to bottom. With [once], the screen
/// animates only on its first visit in this app session: screens you return to all the time
/// stop moving (D-093 rule 7).
List<Widget> staggered(List<Widget> items, {String? once}) {
  final animate = once == null || _seen.add(once);
  return [for (var i = 0; i < items.length; i++) Reveal(index: i, animate: animate, child: items[i])];
}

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

/// AnimatedSwitcher transition: cross-fade through a short blur, so a swap reads as a morph,
/// not a glitch (D-093 rule 3). Use with a key per state.
Widget blurSwitch(Widget child, Animation<double> a) => AnimatedBuilder(
  animation: a,
  child: child,
  builder: (context, c) {
    final sigma = 6 * (1 - a.value);
    return Opacity(
      opacity: a.value,
      child: sigma < 0.05
          ? c
          : ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: c,
            ),
    );
  },
);

/// How long a [GlossyButton] holds its success state before the screen moves on (D-093 rule 1).
Future<void> confirmPause({int ms = 900}) => Future.delayed(Duration(milliseconds: ms));
