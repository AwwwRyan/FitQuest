import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../theme/tokens.dart';
import '../widgets/glass.dart';
import '../widgets/glass_kit.dart';
import '../widgets/motion.dart';

/// Keeps every tab alive (like an IndexedStack) and fades the newly selected one in.
Widget tabContainer(BuildContext context, StatefulNavigationShell shell, List<Widget> children) =>
    _TabFade(index: shell.currentIndex, children: children);

class _TabFade extends StatefulWidget {
  const _TabFade({required this.index, required this.children});
  final int index;
  final List<Widget> children;

  @override
  State<_TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<_TabFade> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  late final _t = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  late final _slide = Tween(begin: const Offset(0, 0.015), end: Offset.zero).animate(_t);

  @override
  void didUpdateWidget(_TabFade old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !MediaQuery.disableAnimationsOf(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          for (var i = 0; i < widget.children.length; i++)
            Offstage(
              offstage: i != widget.index,
              child: TickerMode(
                enabled: i == widget.index,
                child: FadeTransition(
                  opacity: i == widget.index ? _t : const AlwaysStoppedAnimation(1),
                  child: SlideTransition(
                    position: i == widget.index ? _slide : const AlwaysStoppedAnimation(Offset.zero),
                    child: widget.children[i],
                  ),
                ),
              ),
            ),
        ],
      );
}

/// Floating glass nav (D-051): a four-tab pill plus a separate round "+" that fans out
/// Workout and Food over a dimmed, blurred screen (D-049).
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  State<AppShell> createState() => _AppShellState();
}

const _tabs = [
  GlassNavItem('Home', Icons.home_outlined),
  GlassNavItem('Body', Icons.favorite_border),
  GlassNavItem('Quests', Icons.flag_outlined),
  GlassNavItem('Progress', Icons.show_chart),
];

class _AppShellState extends State<AppShell> with SingleTickerProviderStateMixin {
  static const _edge = 14.0, _lift = 16.0, _plus = 68.0, _gap = 10.0;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  bool _open = false;
  bool _exitArmed = false; // true while the "press back again" toast shows

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _set(bool open) {
    if (reducedMotion(context)) {
      _c.value = open ? 1 : 0;
    } else {
      open ? _c.forward() : _c.reverse();
    }
    setState(() => _open = open);
  }

  void _go(String route) {
    _set(false);
    context.push(route);
  }

  /// Back: closes quick add, then returns to Home, then on Home needs a second press while the toast shows.
  void _back() {
    if (_open) return _set(false);
    if (widget.shell.currentIndex != 0) return widget.shell.goBranch(0);
    if (_exitArmed) {
      SystemNavigator.pop();
      return;
    }
    _exitArmed = true;
    showGlassToast(ScaffoldMessenger.of(context), 'Press back again to close the app', icon: Icons.logout)
        .closed
        .then((_) => _exitArmed = false);
  }

  @override
  Widget build(BuildContext context) {
    final navBottom = MediaQuery.paddingOf(context).bottom + _lift;
    final shell = widget.shell;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Each tab's navigator reports "can't pop" after a switch; on Android with predictive back that
            // report reaches the system last and Back would close the app. The shell always handles Back.
            NotificationListener<NavigationNotification>(
              onNotification: (n) {
                if (n.canHandlePop) return false;
                const NavigationNotification(canHandlePop: true).dispatch(context);
                return true;
              },
              child: shell,
            ),
            // Navy fade so nav labels keep 4.5:1 when a bright photo scrolls underneath.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: navBottom + 68 + 36,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x000C134F), Color(0xE60C134F)],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: _edge,
              right: _edge + _plus + _gap,
              bottom: navBottom,
              child: GlassNavBar(
                items: _tabs,
                index: shell.currentIndex,
                onTap: (i) {
                  _set(false);
                  shell.goBranch(i, initialLocation: i == shell.currentIndex);
                },
              ),
            ),
            AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final t = _c.value;
                final pop = Curves.easeOutBack.transform(t);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (t > 0)
                      Positioned.fill(
                        child: GestureDetector(
                          onTap: () => _set(false),
                          child: ExcludeSemantics(
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 6 * t, sigmaY: 6 * t),
                              child: ColoredBox(color: Q.bg.withValues(alpha: 0.72 * t)),
                            ),
                          ),
                        ),
                      ),
                    if (t > 0) ...[
                      _Action(
                        right: _edge + 2 + 96 * pop,
                        bottom: navBottom + 2 + 76 * pop,
                        scale: 0.3 + 0.7 * pop,
                        opacity: (t * 2).clamp(0, 1),
                        icon: Icons.fitness_center,
                        label: 'Workout',
                        semantics: 'Log workout',
                        onTap: () => _go('/log-workout'),
                      ),
                      _Action(
                        right: _edge + 2,
                        bottom: navBottom + 2 + 112 * pop,
                        scale: 0.3 + 0.7 * pop,
                        opacity: (t * 2).clamp(0, 1),
                        icon: Icons.restaurant,
                        label: 'Food',
                        semantics: 'Log food',
                        onTap: () => _go('/log-food'),
                      ),
                    ],
                    Positioned(
                      right: _edge,
                      bottom: navBottom,
                      width: _plus,
                      height: _plus,
                      child: PressScale(
                        depth: 0.92,
                        child: Semantics(
                          button: true,
                          label: _open ? 'Close quick add' : 'Quick add',
                          excludeSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _set(!_open),
                            child: GlassSurface(
                              borderRadius: BorderRadius.circular(_plus),
                              fill: 0.10,
                              blur: 20,
                              strong: true,
                              child: Center(
                                child: Transform.rotate(
                                  angle: pop * 0.75 * math.pi,
                                  child: const Icon(Icons.add, size: 30, color: Colors.white),
                                ),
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
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.right,
    required this.bottom,
    required this.scale,
    required this.opacity,
    required this.icon,
    required this.label,
    required this.semantics,
    required this.onTap,
  });
  final double right, bottom, scale, opacity;
  final IconData icon;
  final String label, semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Placed with layout (not Transform.translate) so the moved button still hit-tests.
    return Positioned(
      right: right,
      bottom: bottom,
      width: 64,
      height: 64,
      child: Transform.scale(
        scale: scale,
        child: Opacity(
          opacity: opacity,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: PressScale(
                  depth: 0.92,
                  child: Semantics(
                    button: true,
                    label: semantics,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onTap,
                      child: GlassSurface(
                        borderRadius: BorderRadius.circular(64),
                        fill: 0.12,
                        child: Center(child: Icon(icon, color: Q.lavender, size: 26)),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 72,
                left: -20,
                right: -20,
                child: ExcludeSemantics(
                  child: Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelLarge),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
