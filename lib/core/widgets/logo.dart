import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Bar colours, left to right. From the supplied logo (design/brand/questfit-mark.svg).
const logoBarColors = [Color(0xFF5C469C), Color(0xFFA58BE0), Q.lavender];

/// Three ascending bars.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.height = 32});
  final double height;

  @override
  Widget build(BuildContext context) {
    // Proportions of the mark: tallest bar 82 units, bars 22 wide, gaps 7, bars 36/56/82 tall.
    final w = height * 22 / 82;
    final gap = height * 7 / 82;
    const rel = [36 / 82, 56 / 82, 1.0];
    return SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Container(
              width: w,
              height: height * rel[i],
              decoration: BoxDecoration(
                color: logoBarColors[i],
                borderRadius: BorderRadius.circular(w * 6 / 22),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Mark + "QuestFit" wordmark, as on the welcome screen.
class LogoLockup extends StatelessWidget {
  const LogoLockup({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'QuestFit',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const LogoMark(),
        const SizedBox(width: 10),
        Text('QuestFit', style: Theme.of(context).textTheme.headlineSmall),
      ],
    ),
  );
}
