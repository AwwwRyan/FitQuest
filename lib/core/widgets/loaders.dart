import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'motion.dart';

/// Live checklist for AI work (D-079). Steps before [step] are done, [step] is active,
/// `step >= steps.length` means finished (100 %). The bar eases toward the end of the active
/// step's share but never fills it: only a real step change moves it on, so it never fakes done.
/// [phrases] rotate under the active step every 2 s. Reduced motion: no easing, spinner or rotation.
class StepLoader extends StatefulWidget {
  const StepLoader({super.key, required this.title, required this.steps, required this.step, this.phrases = const []});
  final String title;
  final List<String> steps;
  final int step;
  final List<String> phrases;

  @override
  State<StepLoader> createState() => _StepLoaderState();
}

class _StepLoaderState extends State<StepLoader> {
  Timer? _tick;
  int _ticks = 0; // 100 ms ticks since the active step began

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted && !reducedMotion(context)) setState(() => _ticks++);
    });
  }

  @override
  void didUpdateWidget(StepLoader old) {
    super.didUpdateWidget(old);
    if (old.step != widget.step) _ticks = 0;
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final still = reducedMotion(context);
    final n = widget.steps.length;
    final secs = _ticks / 10;
    final share = still ? 0.0 : 0.9 * (1 - math.exp(-secs / 2.5)); // of the active step
    final p = widget.step >= n ? 1.0 : (widget.step + share) / n;
    final pct = '${(p * 100).round()}%';
    final phrase = widget.phrases.isEmpty ? null : widget.phrases[still ? 0 : (secs ~/ 2) % widget.phrases.length];
    final active = widget.step < n ? widget.steps[widget.step] : 'Done';

    return Semantics(
      liveRegion: true,
      label: '${widget.title}, $pct. $active',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        decoration: BoxDecoration(
          color: Q.white6,
          borderRadius: BorderRadius.circular(Q.radius),
          border: Border.all(color: Q.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(widget.title, style: text.titleMedium)),
                Text(
                  pct,
                  style: text.bodyMedium?.copyWith(
                    color: Q.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(value: p, minHeight: 4, color: Q.lavender, backgroundColor: Q.white10),
            ),
            const SizedBox(height: 12),
            for (final (i, label) in widget.steps.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 28, height: 28, child: Center(child: _mark(i, still))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 3),
                          Text(
                            label,
                            style: text.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: i > widget.step ? Q.textSecondary : Q.text,
                            ),
                          ),
                          if (i == widget.step && phrase != null)
                            Text(phrase, style: text.bodyMedium?.copyWith(color: Q.textSecondary)),
                        ],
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

  Widget _mark(int i, bool still) {
    final Widget w;
    if (i < widget.step) {
      w = Container(
        key: const ValueKey('done'),
        width: 24,
        height: 24,
        decoration: const BoxDecoration(color: Q.lavender, shape: BoxShape.circle),
        child: const Icon(Icons.check, size: 16, color: Q.bg),
      );
    } else if (i == widget.step) {
      w = still
          ? const Icon(Icons.more_horiz, key: ValueKey('now'), color: Q.lavender)
          : const SizedBox(
              key: ValueKey('now'),
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 3, color: Q.lavender),
            );
    } else {
      w = Container(
        key: const ValueKey('todo'),
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Q.white25, width: 2),
        ),
      );
    }
    return AnimatedSwitcher(
      duration: still ? Duration.zero : const Duration(milliseconds: 250),
      transitionBuilder: (c, a) => ScaleTransition(scale: Tween(begin: 0.6, end: 1.0).animate(a), child: c),
      child: w,
    );
  }
}

/// A shimmering placeholder box shaped like the content that will replace it (D-079).
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, required this.height, this.radius = 8});
  final double? width;
  final double height, radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reducedMotion(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Q.white14;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final x = -1.5 + 3 * _c.value; // sweep from left to right
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              color: base,
              gradient: reducedMotion(context)
                  ? null
                  : LinearGradient(
                      begin: Alignment(x - 0.6, 0),
                      end: Alignment(x + 0.6, 0),
                      colors: [base, Q.lavender.withValues(alpha: 0.28), base],
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// Placeholder for a list row: icon tile, two text lines, a short value.
class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key, this.wide = 0.6});
  final double wide; // width of the first line, as a fraction

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: Q.white6,
      borderRadius: BorderRadius.circular(Q.radius),
      border: Border.all(color: Q.white12),
    ),
    child: Row(
      children: [
        const Skeleton(width: 40, height: 40, radius: 12),
        const SizedBox(width: 14),
        Expanded(
          child: LayoutBuilder(
            builder: (_, c) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: c.maxWidth * wide, height: 14, radius: 7),
                const SizedBox(height: 8),
                Skeleton(width: c.maxWidth * 0.4, height: 12, radius: 6),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        const Skeleton(width: 44, height: 14, radius: 7),
      ],
    ),
  );
}

/// Placeholder list announced once to screen readers.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 3, required this.label});
  final int count;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Column(
      children: [
        for (var i = 0; i < count; i++) SkeletonRow(wide: const [0.62, 0.48, 0.7, 0.55][i % 4]),
      ],
    ),
  );
}

/// Busy state for a button (D-082): what is happening, three dots that pulse in turn, and a light sweep across
/// the pill (the skeleton's motion). Reduced motion: the label alone, still. Fills its parent; the parent clips.
class ButtonBusy extends StatefulWidget {
  const ButtonBusy({super.key, required this.label, required this.style, this.sweep = true});
  final String label;
  final TextStyle? style;
  final bool sweep;

  @override
  State<ButtonBusy> createState() => _ButtonBusyState();
}

class _ButtonBusyState extends State<ButtonBusy> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reducedMotion(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = reducedMotion(context);
    final color = widget.style?.color ?? Q.bg;
    final text = Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: widget.style);
    if (still) return Center(child: text);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final t = _c.value;
        final x = -1.6 + 3.2 * t;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (widget.sweep)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(x - 0.5, 0),
                    end: Alignment(x + 0.5, 0),
                    colors: [
                      Colors.white.withValues(alpha: 0),
                      Colors.white.withValues(alpha: 0.45),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: text),
                  const SizedBox(width: 8),
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Opacity(
                        // each dot peaks a third of a cycle after the previous one
                        opacity: 0.3 + 0.7 * (0.5 + 0.5 * math.cos(2 * math.pi * (t - i / 3))).clamp(0.0, 1.0),
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
