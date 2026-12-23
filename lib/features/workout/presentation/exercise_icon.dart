import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

// Icon for an exercise by what it is (D-073, D-075). Matches words in the name, so custom
// exercises ("morning jog", "spin class") get a fitting icon too. Icons are UIX Icons (MIT),
// SVGs in assets/icons/exercises. First match wins, so specific words come first.

const _cardio = [
  (['swim', 'pool'], 'swimming-laps'),
  (['row'], 'rowing'),
  (['cycl', 'bike', 'spin'], 'cycling'),
  (['hik', 'trek'], 'hiking'),
  (['stair', 'step', 'incline'], 'treadmill-incline'),
  (['skipping', 'jump rope', 'rope'], 'jump-rope'),
  (['walk'], 'person-walking'),
  (['run', 'jog', 'sprint'], 'person-running'),
];

const _strength = [
  (['pulldown'], 'lat-pulldown'),
  (['pull-up', 'pull up', 'chin', 'hanging', 'dip', 'muscle-up'], 'chin-up'),
  (['incline', 'decline'], 'adjustable-bench'),
  (['bench', 'chest press'], 'bench-press'),
  (['squat'], 'squat-lift'),
  (['leg curl', 'hamstring'], 'leg-curl'),
  (['leg press', 'leg extension'], 'leg-extension'),
  (['calf'], 'calf-raise'),
  (['overhead', 'shoulder press', 'arnold', 'military'], 'arnold-press'),
  (['deadlift', 'barbell', 'hip thrust', 'skull', 'clean', 'snatch'], 'barbell-loaded'),
  (['cable', 'pushdown', 'face pull'], 'cable-puller'),
  (['plank', 'crunch', 'sit-up', 'sit up', 'leg raise', 'ab ', 'core'], 'core-muscles'),
];

/// Default icons when nothing in the name matches.
const cardioIcon = 'treadmill';
const strengthIcon = 'dumbbell';

/// Icon key (asset file name) for an exercise.
String exerciseIcon(String name, {required bool cardio}) {
  final n = '${name.trim().toLowerCase()} ';
  for (final (words, icon) in cardio ? _cardio : _strength) {
    if (words.any(n.contains)) return icon;
  }
  return cardio ? cardioIcon : strengthIcon;
}

/// Decorative exercise icon; the exercise name next to it carries the meaning.
class ExerciseIcon extends StatelessWidget {
  const ExerciseIcon(this.name, {super.key, required this.cardio, this.size = 22, this.color});
  final String name;
  final bool cardio;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        'assets/icons/exercises/${exerciseIcon(name, cardio: cardio)}.svg',
        width: size,
        height: size,
        excludeFromSemantics: true,
        colorFilter: ColorFilter.mode(color ?? IconTheme.of(context).color!, BlendMode.srcIn),
      );
}
