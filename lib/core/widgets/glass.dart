import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'loaders.dart';
import 'motion.dart';

/// Pill slide used by every glass selector (DESIGN_SPEC "Motion").
const pillCurve = Cubic(0.34, 1.45, 0.64, 1.0);
const pillDuration = Duration(milliseconds: 460);

Duration _dur(BuildContext c, Duration d) => reducedMotion(c) ? Duration.zero : d;

/// Frosted glass: white fill, blur, 1 px rim, top highlight, soft shadow.
/// One switch (`Q.glassBlur`) swaps the blur for a solid fill on slow devices.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
    this.fill = 0.08,
    this.blur = 18,
    this.strong = false,
    this.padding,
  });
  final Widget child;
  final BorderRadius borderRadius;
  final double fill; // white alpha
  final double blur;
  final bool strong; // nav and "+": bigger shadow
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: Q.glassBlur ? Colors.white.withValues(alpha: fill) : Q.raised.withValues(alpha: 0.85),
        borderRadius: borderRadius,
        border: Border.all(color: Q.white18),
      ),
      child: Stack(
        children: [
          Padding(padding: padding ?? EdgeInsets.zero, child: child),
          Positioned.fill(child: _Highlight(borderRadius, 0.22)),
        ],
      ),
    );
    final shadow = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF040828).withValues(alpha: strong ? 0.5 : 0.3),
            blurRadius: strong ? 32 : 20,
            offset: Offset(0, strong ? 12 : 6),
          ),
        ],
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough, // fill tight parents (e.g. Expanded stat tiles)
      children: [
        // Shadow only outside the shape, so it doesn't darken the glass from behind.
        Positioned.fill(
          child: ClipPath(clipper: _OutsideOf(borderRadius), child: shadow),
        ),
        ClipRRect(
          borderRadius: borderRadius,
          child: Q.glassBlur
              ? BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                  child: surface,
                )
              : surface,
        ),
      ],
    );
  }
}

class _OutsideOf extends CustomClipper<Path> {
  const _OutsideOf(this.radius);
  final BorderRadius radius;

  @override
  Path getClip(Size size) => Path.combine(
    PathOperation.difference,
    Path()..addRect(Rect.fromLTWH(-80, -80, size.width + 160, size.height + 160)),
    Path()..addRRect(radius.toRRect(Offset.zero & size)),
  );

  @override
  bool shouldReclip(_OutsideOf old) => old.radius != radius;
}

class GlassOption<T> {
  const GlassOption(this.value, this.label);
  final T value;
  final String label;
}

enum GlassLook {
  /// Lavender 30% fill, lavender 55% rim, white selected label.
  soft,

  /// Primary-button gloss, navy selected label.
  glossy,
}

/// One highlight pill slides behind the options; labels change colour, nothing cross-fades.
class GlassSegmentedControl<T> extends StatelessWidget {
  const GlassSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    required this.semanticLabel,
    this.look = GlassLook.soft,
    this.gap = 4,
    this.height = 42,
  });
  final List<GlassOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final String semanticLabel;
  final GlassLook look;
  final double gap;
  final double height; // pill height; the track and tap targets add 4 dp padding each side

  @override
  Widget build(BuildContext context) {
    const pad = 4.0;
    final n = options.length;
    final index = options.indexWhere((o) => o.value == selected).clamp(0, n - 1);
    final glossy = look == GlassLook.glossy;
    final selectedLabel = glossy ? Q.bg : Colors.white;
    final text = Theme.of(context).textTheme.labelLarge!;

    return Semantics(
      container: true,
      label: semanticLabel,
      child: GlassSurface(
        child: SizedBox(
          height: height + 2 * pad,
          child: LayoutBuilder(
            builder: (context, box) {
              final slot = (box.maxWidth - 2 * pad - gap * (n - 1)) / n;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: _dur(context, pillDuration),
                    curve: pillCurve,
                    left: pad + index * (slot + gap),
                    top: pad,
                    width: slot,
                    height: height,
                    child: IgnorePointer(child: _Pill(glossy: glossy)),
                  ),
                  for (var i = 0; i < n; i++)
                    Positioned(
                      left: pad + i * (slot + gap),
                      top: 0,
                      bottom: 0,
                      width: slot,
                      child: Semantics(
                        button: true,
                        selected: i == index,
                        inMutuallyExclusiveGroup: true,
                        label: options[i].label,
                        excludeSemantics: true,
                        child: PressScale(
                          depth: 0.95,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onChanged(options[i].value),
                            child: Center(
                              child: AnimatedDefaultTextStyle(
                                duration: _dur(context, const Duration(milliseconds: 220)),
                                curve: Curves.easeOut,
                                style: text.copyWith(color: i == index ? selectedLabel : Q.textSecondary),
                                child: Text(options[i].label, maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.glossy});
  final bool glossy;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      color: glossy ? null : Q.lavender.withValues(alpha: 0.3),
      gradient: glossy
          ? const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xF5ECDCFF), Color(0xE6D4ADFC)],
            )
          : null,
      border: Border.all(color: glossy ? Q.white55 : Q.lavender.withValues(alpha: 0.55)),
      boxShadow: glossy
          ? [BoxShadow(color: Q.lavender.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 8))]
          : null,
    ),
    child: _Highlight(BorderRadius.circular(999), glossy ? 0.8 : 0.3),
  );
}

class GlassNavItem {
  const GlassNavItem(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// The floating tab pill: a lighter inner pill slides to the active tab.
/// The round "+" is separate (it sits above the fan-out overlay).
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({super.key, required this.items, required this.index, required this.onTap});
  final List<GlassNavItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    const pad = 6.0, gap = 2.0;
    final n = items.length;
    final label = Theme.of(context).textTheme.labelSmall!;
    return GlassSurface(
      fill: 0.10,
      blur: 20,
      strong: true,
      child: SizedBox(
        height: 68,
        child: LayoutBuilder(
          builder: (context, box) {
            final slot = (box.maxWidth - 2 * pad - gap * (n - 1)) / n;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: _dur(context, pillDuration),
                  curve: pillCurve,
                  left: pad + index * (slot + gap),
                  top: pad,
                  bottom: pad,
                  width: slot,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: Q.white16,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF040828).withValues(alpha: 0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: _Highlight(BorderRadius.circular(999), 0.22),
                    ),
                  ),
                ),
                for (var i = 0; i < n; i++)
                  Positioned(
                    left: pad + i * (slot + gap),
                    top: pad,
                    bottom: pad,
                    width: slot,
                    child: Semantics(
                      button: true,
                      selected: i == index,
                      label: items[i].label,
                      excludeSemantics: true,
                      child: PressScale(
                        depth: 0.92,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onTap(i),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: i == index ? 1.08 : 1,
                                duration: _dur(context, pillDuration),
                                curve: pillCurve,
                                child: Icon(
                                  items[i].icon,
                                  size: 22,
                                  color: i == index ? Colors.white : Q.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              AnimatedDefaultTextStyle(
                                duration: _dur(context, const Duration(milliseconds: 220)),
                                curve: Curves.easeOut,
                                style: label.copyWith(
                                  fontSize: 11,
                                  color: i == index ? Colors.white : Q.textSecondary,
                                  fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                                ),
                                child: Text(items[i].label),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One option of a glass radio list: name and description, ring on the right.
class GlassRadioTile extends StatelessWidget {
  const GlassRadioTile({
    super.key,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: '$title, $description',
      excludeSemantics: true,
      child: PressScale(
        depth: 0.98,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: _dur(context, const Duration(milliseconds: 250)),
            curve: motionCurve,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: selected ? Q.lavender.withValues(alpha: 0.22) : Q.white6,
              border: Border.all(color: selected ? Q.lavender.withValues(alpha: 0.6) : Q.white14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleSmall),
                      const SizedBox(height: 2),
                      Text(description, style: text.bodySmall?.copyWith(color: Q.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: _dur(context, const Duration(milliseconds: 250)),
                  curve: motionCurve,
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: selected ? Q.lavender : Q.white35, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: AnimatedScale(
                    scale: selected ? 1 : 0,
                    duration: _dur(context, const Duration(milliseconds: 250)),
                    curve: Curves.easeOutBack,
                    child: const SizedBox(
                      width: 10,
                      height: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Q.lavender),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Light along the top edge that follows the shape's curve and fades out within ~16 dp.
/// Top-edge light used by glass shapes (exposed for the glass kit).
class GlassHighlight extends StatelessWidget {
  const GlassHighlight(this.radius, this.alpha, {super.key});
  final BorderRadius radius;
  final double alpha;
  @override
  Widget build(BuildContext context) => _Highlight(radius, alpha);
}

class _Highlight extends StatelessWidget {
  const _Highlight(this.radius, this.alpha);
  final BorderRadius radius;
  final double alpha;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _HighlightPainter(radius, alpha), child: const SizedBox.expand()),
  );
}

class _HighlightPainter extends CustomPainter {
  const _HighlightPainter(this.radius, this.alpha);
  final BorderRadius radius;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: alpha),
          Colors.white.withValues(alpha: 0),
        ],
        stops: [0, (16 / size.height).clamp(0.05, 1).toDouble()],
      ).createShader(rect);
    canvas.drawRRect(radius.toRRect(rect).deflate(1), paint);
  }

  @override
  bool shouldRepaint(_HighlightPainter old) => old.radius != radius || old.alpha != alpha;
}

/// Round avatar: first initial on a lavender-ringed disc. Photo upload arrives with storage (Phase 2).
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.size = 48, this.onTap, this.semanticLabel, this.image});
  final String name;
  final ImageProvider? image; // the user's photo (D-086); the initial shows without one
  final double size;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '' : name.trim().characters.first.toUpperCase();
    final disc = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size > 60 ? 3 : 2),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment(-0.3, -1),
          end: Alignment(0.3, 1),
          colors: [Q.lavender, Color(0xFF5C469C)],
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Q.raised),
        child: AnimatedSwitcher(
          duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 260),
          transitionBuilder: blurSwitch,
          child: image != null
              ? ClipOval(
                  key: const ValueKey('photo'),
                  child: Image(image: image!, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true),
                )
              : Center(
                  key: const ValueKey('initial'),
                  child: initial.isEmpty
                      ? Icon(Icons.person_outline, size: size * 0.5, color: Q.lavender)
                      : Text(
                          initial,
                          style: Theme.of(
                            context,
                          ).textTheme.headlineMedium?.copyWith(fontSize: size * 0.38, color: Q.lavender),
                        ),
                ),
        ),
      ),
    );
    if (onTap == null) return ExcludeSemantics(child: disc);
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: size < 48 ? 48 : size,
            height: size < 48 ? 48 : size,
            child: Center(child: disc),
          ),
        ),
      ),
    );
  }
}

/// Primary action: glossy lavender pill (DESIGN_SPEC). [busy] shows [busyLabel] with [ButtonBusy] and ignores taps.
class GlossyButton extends StatelessWidget {
  const GlossyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.busyLabel,
    this.doneLabel,
  });
  final String label;
  final String? busyLabel; // e.g. "Saving workout"; defaults to [label]
  final VoidCallback? onPressed;
  final bool busy;

  /// Non-null = the success pause (D-093 rule 1): a check and this text ("Saved") for a moment
  /// after the work finished, in the same pill, before the screen moves on.
  final String? doneLabel;

  @override
  Widget build(BuildContext context) {
    final done = doneLabel != null;
    final enabled = onPressed != null && !busy && !done;
    final style = Theme.of(context).textTheme.titleLarge?.copyWith(color: Q.bg, fontWeight: FontWeight.w700);
    return Semantics(
      button: true,
      enabled: enabled,
      label: done
          ? doneLabel
          : busy
          ? busyLabel ?? label
          : label,
      liveRegion: busy || done,
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          onTap: enabled ? onPressed : null,
          child: Container(
            height: 58,
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias, // keeps the busy sweep inside the pill
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xF5ECDCFF), Color(0xE6D4ADFC)],
              ),
              border: Border.all(color: Q.white55),
              boxShadow: [
                BoxShadow(color: Q.lavender.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 8)),
              ],
            ),
            foregroundDecoration:
                enabled ||
                    busy ||
                    done // working or confirming is not disabled: no dimming
                ? null
                : BoxDecoration(borderRadius: BorderRadius.circular(999), color: Q.bg.withValues(alpha: 0.35)),
            child: AnimatedSwitcher(
              duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 220),
              transitionBuilder: blurSwitch,
              child: done
                  ? Row(
                      key: const ValueKey('done'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_rounded, color: Q.bg, size: 26),
                        const SizedBox(width: 8),
                        Text(doneLabel!, style: style),
                      ],
                    )
                  : busy
                  ? ButtonBusy(key: const ValueKey('busy'), label: busyLabel ?? label, style: style)
                  : Padding(
                      key: const ValueKey('idle'),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary glass pill; [danger] makes it an outlined, red-toned action.
class GlassButton extends StatelessWidget {
  const GlassButton({super.key, required this.label, required this.onPressed, this.danger = false, this.icon});
  final String label;
  final VoidCallback? onPressed; // null = disabled (dimmed, no taps)
  final bool danger;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    // Disabled dims the label only: an Opacity over the backdrop blur is not supported by Impeller.
    final color = (danger ? Q.danger : Q.text).withValues(alpha: onPressed == null ? 0.4 : 1);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color, fontSize: 15),
          ),
        ),
      ],
    );
    final h = danger ? 48.0 : 54.0;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: danger
              ? Container(
                  height: h,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Q.danger.withValues(alpha: 0.45)),
                  ),
                  child: content,
                )
              : SizedBox(
                  height: h,
                  child: GlassSurface(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Center(child: content),
                  ),
                ),
        ),
      ),
    );
  }
}
