import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/logo.dart';
import '../../../core/widgets/motion.dart';
import '../data/auth_repository.dart';

/// Welcome + sign-in (approved mock). Content sits at the bottom; the whole page
/// scrolls on short or landscape screens so the button is always reachable.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool _busy = false;
  String? _error;
  late final _terms = TapGestureRecognizer()..onTap = _notLive;
  late final _privacy = TapGestureRecognizer()..onTap = _notLive;

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  // Terms and the privacy policy are published in Phase 8 (privacy: questfit.aryansrivastava.dev/privacy).
  void _notLive() => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(content: Text("This page isn't available yet.")),
    );

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } on SignInCancelled {
      // User backed out: no error message.
    } catch (_) {
      _error = "Couldn't sign you in. Check your connection and try again.";
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final small = text.bodySmall?.copyWith(color: Q.textSecondary);
    final link = small?.copyWith(
      color: Q.lavender,
      decoration: TextDecoration.underline,
      decorationColor: Q.lavender,
    );

    return Scaffold(
      backgroundColor: Q.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Placed by the mock's geometry, scaled to screen width: the photo is
          // 2.22x as wide as the screen, shifted 0.38 left and 0.02 up, so the
          // head is cropped and the hand, shorts and socks fill the top half.
          LayoutBuilder(
            builder: (context, box) => Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  left: -0.38 * box.maxWidth,
                  top: -0.02 * box.maxWidth,
                  width: 2.22 * box.maxWidth,
                  child: Image.asset(
                    'assets/images/hero_sprint.jpg',
                    fit: BoxFit.fitWidth,
                    cacheWidth: 1170,
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            ),
          ),
          // Purple wash fading into navy; text always sits on solid navy.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.25, 0.5, 0.6],
                colors: [
                  Color(0x735C469C),
                  Color(0xA60C134F),
                  Color(0xF20C134F),
                  Q.bg,
                ],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 40),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Reveal(child: LogoLockup()),
                        const SizedBox(height: 160),
                        const Spacer(),
                        Reveal(
                          index: 1,
                          child: Semantics(
                            header: true,
                            child: Text(
                              'Say the workout.\nSnap the plate.\nKeep climbing.',
                              style: text.displaySmall?.copyWith(
                                fontSize: 34,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Reveal(
                          index: 2,
                          child: Text(
                            'Log training and food in seconds, and get weekly quests built from how you actually train.',
                            style: text.bodyLarge?.copyWith(
                              color: Q.textTertiary,
                              fontSize: 14,
                              letterSpacing: 0,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            Reveal(index: 3, child: const _Pill('Workouts')),
                            Reveal(index: 4, child: const _Pill('Food')),
                            Reveal(index: 5, child: const _Pill('Streaks')),
                          ],
                        ),
                        const SizedBox(height: 28),
                        Reveal(
                          index: 6,
                          child: PressScale(child: _GoogleButton(
                            busy: _busy,
                            onPressed: _busy ? null : _signIn,
                          )),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              style: text.bodyMedium?.copyWith(color: Q.error),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Center(
                          child: Text.rich(
                            TextSpan(
                              style: small,
                              children: [
                                const TextSpan(
                                  text: 'By continuing you agree to the ',
                                ),
                                TextSpan(
                                  text: 'Terms',
                                  style: link,
                                  recognizer: _terms,
                                ),
                                const TextSpan(text: ' and '),
                                TextSpan(
                                  text: 'Privacy Policy',
                                  style: link,
                                  recognizer: _privacy,
                                ),
                                const TextSpan(text: '.'),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: Q.raised,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Q.track),
    ),
    child: Text(label, style: Theme.of(context).textTheme.labelMedium),
  );
}

/// White Google button (Google brand rules: official G, neutral surface).
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, required this.onPressed});
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1F1F1F),
          disabledBackgroundColor: Colors.white,
          disabledForegroundColor: const Color(0xFF5F6368),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Q.radius),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Color(0xFF1F1F1F),
                ),
              )
            else
              Image.asset(
                'assets/brand/google_g.png',
                width: 22,
                height: 22,
                excludeFromSemantics: true,
              ),
            const SizedBox(width: 12),
            Text(busy ? 'Signing in…' : 'Continue with Google'),
          ],
        ),
      ),
    );
  }
}
