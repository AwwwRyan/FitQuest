import 'package:flutter/material.dart';

/// Approved design tokens (docs/DECISIONS.md D-020). Do not change without asking.
abstract final class Q {
  static const bg = Color(0xFF0C134F);
  static const card = Color(0xFF141C66);
  static const raised = Color(0xFF1D267D);
  static const track = Color(0xFF26307F);
  static const purple = Color(0xFF5C469C); // gradients only
  static const lavender = Color(0xFFD4ADFC);
  static const text = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFFB9B3E6);
  static const textTertiary = Color(0xFFEDE0FF);
  // Not in the approved spec: a readable error colour (D-041).
  static const placeholder = Color(0xFF8F89C4);
  static const error = Color(0xFFFFB4AB);
  // White glass tints by strength (white6 = white at 6%). Names for values already on screen, not new colours.
  static const white6 = Color(0x0FFFFFFF);
  static const white8 = Color(0x14FFFFFF);
  static const white10 = Color(0x1AFFFFFF);
  static const white12 = Color(0x1FFFFFFF);
  static const white14 = Color(0x24FFFFFF);
  static const white16 = Color(0x29FFFFFF);
  static const white18 = Color(0x2EFFFFFF);
  static const white25 = Color(0x40FFFFFF);
  static const white30 = Color(0x4CFFFFFF);
  static const white35 = Color(0x59FFFFFF);
  static const white40 = Color(0x66FFFFFF);
  static const white55 = Color(0x8CFFFFFF);
  static const danger = Color(0xFFFFB3BE); // destructive actions: text and outline (DESIGN_SPEC)

  static const radius = 20.0; // cards 16-24
  static const radiusSmall = 16.0;
  static const radiusField = 28.0; // text fields: soft pill
  /// Glass blur on/off. Off swaps every glass surface for a solid fill (slow devices).
  static const glassBlur = true;
  static const navClearance = 110.0; // bottom padding so content clears the floating nav
  static const buttonHeight = 56.0;

  /// Gradient cards: #5C469C -> #1D267D at ~135 degrees.
  static const gradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [purple, raised]);
}
