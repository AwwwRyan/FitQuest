import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import 'glass.dart';
import 'motion.dart';

// The small glass pieces every screen shares (D-068): chips, round buttons, the mic FAB,
// sheets, confirm dialogs and toasts. Glass is used where something floats over content.

Duration _d(BuildContext c, int ms) => reducedMotion(c) ? Duration.zero : Duration(milliseconds: ms);

/// The lavender gloss of the primary button, reused for "on" states.
const _gloss = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xF5ECDCFF), Color(0xE6D4ADFC)],
);

/// Small glass pill. Selected = lavender tint and rim. 48 dp tall hit area around a 40 dp pill.
class GlassChip extends StatelessWidget {
  const GlassChip({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.leading,
    this.selected = false,
    this.semanticLabel,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  /// Non-font icon (e.g. an exercise SVG), tinted like [icon] via IconTheme.
  final Widget? leading;
  final bool selected;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final fade = onTap == null ? 0.4 : 1.0; // dim content only; no Opacity over the blur (Impeller)
    final style = Theme.of(
      context,
    ).textTheme.labelLarge!.copyWith(color: (selected ? Colors.white : Q.text).withValues(alpha: fade));
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: PressScale(
        depth: 0.94,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: SizedBox(
              height: 40,
              child: Stack(
                fit: StackFit.passthrough,
                children: [
                  GlassSurface(
                    fill: 0.07,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Center(
                      widthFactor: 1,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null || leading != null) ...[
                            IconTheme(
                              data: IconThemeData(
                                size: 18,
                                color: (selected ? Colors.white : Q.lavender).withValues(alpha: fade),
                              ),
                              child: leading ?? Icon(icon),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(label, style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ), // large text never overflows
                        ],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedContainer(
                        duration: _d(context, 220),
                        curve: motionCurve,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: Q.lavender.withValues(alpha: selected ? 0.28 : 0),
                          border: Border.all(color: Q.lavender.withValues(alpha: selected ? 0.6 : 0)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round glass icon button. [active] swaps the glass for the lavender gloss (navy icon).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 48,
    this.active = false,
    this.danger = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final bool active, danger;

  @override
  Widget build(BuildContext context) {
    final color = (active ? Q.bg : (danger ? Q.danger : Colors.white)).withValues(alpha: onPressed == null ? 0.35 : 1);
    final glyph = AnimatedSwitcher(
      duration: _d(context, 220),
      transitionBuilder: (c, a) => ScaleTransition(
        scale: a,
        child: FadeTransition(opacity: a, child: c),
      ),
      child: Icon(icon, key: ValueKey(icon), size: size * 0.46, color: color),
    );
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: tooltip,
        excludeSemantics: true,
        child: PressScale(
          depth: 0.9,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPressed,
            child: SizedBox(
              width: size < 48 ? 48 : size,
              height: size < 48 ? 48 : size,
              child: Center(
                child: SizedBox(
                  width: size,
                  height: size,
                  child: active
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: _gloss,
                            border: Border.all(color: Q.white55),
                            boxShadow: [
                              BoxShadow(
                                color: Q.lavender.withValues(alpha: 0.35),
                                blurRadius: 22,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Center(child: glyph),
                        )
                      : GlassSurface(
                          fill: onPressed == null ? 0.04 : 0.10,
                          strong: size >= 56,
                          child: Center(child: glyph),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom-right round action for the thumb. While [active] a soft glow breathes around it.
class GlassFab extends StatefulWidget {
  const GlassFab({
    super.key,
    required this.icon,
    required this.activeIcon,
    required this.tooltip,
    required this.active,
    required this.onPressed,
  });
  final IconData icon, activeIcon;
  final String tooltip;
  final bool active;
  final VoidCallback? onPressed;

  @override
  State<GlassFab> createState() => _GlassFabState();
}

class _GlassFabState extends State<GlassFab> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didUpdateWidget(GlassFab old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.active && !reducedMotion(context)) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) => DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: widget.active
            ? [
                BoxShadow(
                  color: Q.lavender.withValues(alpha: 0.25 + 0.3 * _c.value),
                  blurRadius: 18 + 22 * _c.value,
                  spreadRadius: 2 + 6 * _c.value,
                ),
              ]
            : const [],
      ),
      child: child,
    ),
    child: GlassIconButton(
      icon: widget.active ? widget.activeIcon : widget.icon,
      tooltip: widget.tooltip,
      onPressed: widget.onPressed,
      size: 64,
      active: widget.active,
    ),
  );
}

/// Glass look without the blur, for cards inside scrolling lists (blur there costs a frame
/// per card per scroll tick; DESIGN_SPEC "Glass").
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.highlight = false});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool highlight; // lavender rim, e.g. a row that needs attention or is selected

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(Q.radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        color: Q.white6,
        border: Border.all(color: highlight ? Q.lavender.withValues(alpha: 0.6) : Q.white14),
      ),
      child: Stack(
        children: [
          Padding(padding: padding, child: child),
          Positioned.fill(child: IgnorePointer(child: GlassHighlight(r, 0.16))),
        ],
      ),
    );
  }
}

/// Glass panel used by sheets and dialogs: frosted, navy-tinted so text keeps its contrast.
class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, required this.borderRadius, this.padding = EdgeInsets.zero});
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => GlassSurface(
    borderRadius: borderRadius,
    fill: 0.08,
    blur: 28,
    strong: true,
    child: DecoratedBox(
      decoration: BoxDecoration(color: Q.card.withValues(alpha: 0.72), borderRadius: borderRadius),
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// Modal bottom sheet on glass, with a grab handle; follows the keyboard.
Future<T?> showGlassSheet<T>(BuildContext context, {required WidgetBuilder builder}) => showModalBottomSheet<T>(
  context: context,
  // Root navigator, so the shell's floating nav bar never covers the sheet's buttons.
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  barrierColor: Q.bg.withValues(alpha: 0.55),
  builder: (c) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
    child: GlassPanel(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 4),
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Q.white30, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            Flexible(child: builder(c)),
          ],
        ),
      ),
    ),
  ),
);

/// Centered glass dialog: the page blurs behind it and the card springs in.
Future<T?> showGlassDialog<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: dismissible,
      barrierLabel: 'Close',
      barrierColor: Colors.transparent,
      transitionDuration: _d(context, 320),
      pageBuilder: (c, _, _) => SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.viewInsetsOf(c).bottom),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Material(
                type: MaterialType.transparency,
                child: GlassPanel(
                  borderRadius: BorderRadius.circular(28),
                  padding: const EdgeInsets.all(24),
                  child: builder(c),
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (c, a, _, child) {
        final t = CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
        return Stack(
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8 * a.value, sigmaY: 8 * a.value),
                child: ColoredBox(color: Q.bg.withValues(alpha: 0.45 * a.value)),
              ),
            ),
            FadeTransition(
              opacity: a,
              child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(t), child: child),
            ),
          ],
        );
      },
    );

/// "Delete this meal?"-style question. Returns true only when the user confirms.
Future<bool> showGlassConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  IconData icon = Icons.help_outline,
  bool danger = false,
}) async =>
    await showGlassChoice(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      icon: icon,
      danger: danger,
    ) ??
    false;

/// Two-answer question: true = confirm, false = the other answer, null = dismissed.
Future<bool?> showGlassChoice(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  IconData icon = Icons.help_outline,
  bool danger = false,
}) {
  return showGlassDialog<bool>(
    context,
    builder: (c) {
      final text = Theme.of(c).textTheme;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (danger ? Q.danger : Q.lavender).withValues(alpha: 0.16),
                border: Border.all(color: (danger ? Q.danger : Q.lavender).withValues(alpha: 0.4)),
              ),
              child: Icon(icon, color: danger ? Q.danger : Q.lavender),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(title, textAlign: TextAlign.center, style: text.titleLarge),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: Q.textSecondary),
          ),
          const SizedBox(height: 24),
          if (danger)
            GlassButton(label: confirmLabel, danger: true, onPressed: () => Navigator.pop(c, true))
          else
            GlossyButton(label: confirmLabel, onPressed: () => Navigator.pop(c, true)),
          const SizedBox(height: 10),
          GlassButton(label: cancelLabel, onPressed: () => Navigator.pop(c, false)),
        ],
      );
    },
  );
}

/// Floating glass toast at the bottom. Pass the messenger when the screen may be closing.
/// [action] adds one text button (e.g. Undo, D-087); tapping it closes the toast.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showGlassToast(
  ScaffoldMessengerState messenger,
  String message, {
  IconData icon = Icons.check_circle_outline,
  String? action,
  VoidCallback? onAction,
}) {
  messenger.hideCurrentSnackBar();
  return messenger.showSnackBar(
    SnackBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      padding: EdgeInsets.zero,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, Q.navClearance), // above the floating nav and save bars
      // TalkBack users need longer to reach an action (Android's own toasts do the same).
      duration: Duration(
        seconds: (action == null ? 4 : 6) * (MediaQuery.of(messenger.context).accessibleNavigation ? 2 : 1),
      ),
      // Raised fill, lavender edge and a shadow: the plain glass panel melted into the navy page.
      content: DecoratedBox(
        decoration: BoxDecoration(
          color: Q.raised,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Q.lavender.withValues(alpha: 0.8), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8))],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: Q.lavender),
              const SizedBox(width: 12),
              Expanded(
                child: Builder(
                  builder: (c) => Text(message, style: Theme.of(c).textTheme.bodyLarge?.copyWith(color: Q.text)),
                ),
              ),
              if (action != null)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Q.lavender, minimumSize: const Size(48, 48)),
                  onPressed: () {
                    messenger.hideCurrentSnackBar();
                    onAction?.call();
                  },
                  child: Text(action),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A value between minus and plus glass buttons; tapping the value opens typing. "—" = not set.
class GlassStepper extends StatelessWidget {
  const GlassStepper({
    super.key,
    required this.value,
    required this.unit,
    required this.what,
    required this.onMinus,
    required this.onPlus,
    this.onTap,
  });
  final String value, unit, what;
  final VoidCallback? onMinus, onPlus;
  final VoidCallback? onTap; // null: the value can't be typed

  Widget _btn(IconData icon, String tip, VoidCallback? f) => GlassIconButton(
    icon: icon,
    size: 36,
    tooltip: tip,
    onPressed: f == null
        ? null
        : () {
            HapticFeedback.selectionClick();
            f();
          },
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        _btn(Icons.remove, 'Decrease $what', onMinus),
        Expanded(
          child: Semantics(
            button: true,
            liveRegion: true,
            label: '${value == '—' ? 'Not set' : '$value $unit'}, $what.${onTap == null ? '' : ' Tap to type.'}',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedSwitcher(
                      duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 160),
                      transitionBuilder: (c, a) => FadeTransition(
                        opacity: a,
                        child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: c),
                      ),
                      child: Text(
                        value,
                        key: ValueKey(value),
                        style: text.titleMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ),
                    Text(unit, style: text.labelSmall?.copyWith(color: Q.textSecondary)),
                  ],
                ),
              ),
            ),
          ),
        ),
        _btn(Icons.add, 'Increase $what', onPlus),
      ],
    );
  }
}
