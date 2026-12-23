import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'motion.dart';

/// Page padding used by every tab screen.
const pagePadding = EdgeInsets.symmetric(horizontal: 20);

class GradientCard extends StatelessWidget {
  const GradientCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      gradient: Q.gradient,
      borderRadius: BorderRadius.circular(Q.radius),
    ),
    child: child,
  );
}

/// Flat card on the card surface.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = Q.card,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(Q.radius),
    ),
    child: child,
  );
}

/// Full-bleed photo header with the navy scrim from the spec:
/// ~0.1 alpha at the top, ~0.6 at 40%, solid navy at the bottom.
class PhotoHeader extends StatelessWidget {
  const PhotoHeader({
    super.key,
    required this.asset,
    required this.child,
    this.height = 280,
    this.leading,
  });
  final String asset;
  final Widget child;
  final double height;
  /// Top-left action, e.g. the back button.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: height + top,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/$asset.jpg',
            fit: BoxFit.cover,
            cacheWidth: 1080,
            excludeFromSemantics: true,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.4, 1],
                colors: [
                  Q.bg.withValues(alpha: 0.1),
                  Q.bg.withValues(alpha: 0.6),
                  Q.bg,
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, top + 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (leading != null)
                  Align(alignment: Alignment.centerLeft, child: leading),
                const Spacer(),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Photo card: transparent until 25%, then ~0.95 navy at the bottom.
class PhotoCard extends StatelessWidget {
  const PhotoCard({
    super.key,
    required this.asset,
    required this.title,
    this.subtitle,
    this.onTap,
    this.height = 190,
    this.width,
    this.showPlus = false,
    this.semanticLabel,
  });
  final String asset;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final double height;
  final double? width;
  final bool showPlus;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: onTap != null,
      label: semanticLabel ?? title,
      excludeSemantics: true,
      child: PressScale(
        child: SizedBox(
          height: height,
          width: width,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Q.radius),
            child: Material(
              color: Q.card,
              child: InkWell(
                onTap: onTap,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/$asset.jpg',
                      fit: BoxFit.cover,
                      cacheWidth: 700,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, 0.25, 1],
                          colors: [
                            Colors.transparent,
                            Colors.transparent,
                            Q.bg.withValues(alpha: 0.95),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: text.titleLarge),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style: text.bodySmall?.copyWith(
                                color: Q.textTertiary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (showPlus)
                      const Positioned(
                        top: 10,
                        right: 10,
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: Q.lavender,
                          child: Icon(Icons.add, size: 20, color: Q.bg),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class QProgressBar extends StatelessWidget {
  const QProgressBar({
    super.key,
    required this.value,
    this.height = 10,
    this.semanticLabel,
  });
  final double value; // 0..1
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    value: '${(value.clamp(0, 1) * 100).round()}%',
    child: ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0, 1).toDouble()),
        duration: reducedMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 700),
        curve: motionCurve,
        builder: (_, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: height,
          backgroundColor: Q.track,
          color: Q.lavender,
        ),
      ),
    ),
  );
}

/// Row of equal pills, [filled] of [total] lit (quest progress, water cups).
/// Segments fill left to right, one after another.
class SegmentBar extends StatelessWidget {
  const SegmentBar({
    super.key,
    required this.total,
    required this.filled,
    this.height = 10,
    this.gap = 4,
  });
  final int total;
  final int filled;
  final double height;
  final double gap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$filled of $total',
    excludeSemantics: true,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: filled.toDouble()),
      duration: reducedMotion(context)
          ? Duration.zero
          : Duration(milliseconds: 250 + 150 * filled),
      curve: Curves.easeOut,
      builder: (_, v, _) => Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(height),
                child: Container(
                  height: height,
                  color: Q.track,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: (v - i).clamp(0, 1).toDouble(),
                    child: const ColoredBox(
                      color: Q.lavender,
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class MiniTile extends StatelessWidget {
  const MiniTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.sub,
    this.onGradient = false,
  });
  final IconData icon;
  final String label;
  final String value;
  final String? sub; // e.g. "of 135 g"
  final bool onGradient; // darker inset when sitting on a gradient card

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Semantics(
        label: '$label $value${sub == null ? '' : ' $sub'}',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: onGradient ? Q.bg.withValues(alpha: 0.35) : Q.card,
            borderRadius: BorderRadius.circular(Q.radiusSmall),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: Q.lavender),
              const SizedBox(height: 8),
              Text(value, style: text.titleLarge),
              Text(
                label,
                style: text.bodySmall?.copyWith(color: Q.textTertiary),
              ),
              if (sub != null)
                Text(
                  sub!,
                  style: text.bodySmall?.copyWith(color: Q.textTertiary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Friendly empty state used where a screen has no data yet.
class EmptyNote extends StatelessWidget {
  const EmptyNote({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SurfaceCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Q.lavender),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: text.bodyMedium?.copyWith(color: Q.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}
