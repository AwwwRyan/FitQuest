import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/dictation.dart';
import 'package:questfit/core/voice_vocab.dart';
import 'package:questfit/features/workout/domain/exercises.dart';

void main() {
  final names = [for (final e in exerciseLibrary) e.name];
  VoiceVocab workout() => VoiceVocab(names, fuzzy: true, filler: workoutFiller);

  test('misheard exercise names are fixed', () {
    final v = workout();
    expect(v.fix('3 sets of car prices'), '3 sets of calf raises');
    expect(v.fix('cuff raises 4 sets'), 'calf raises 4 sets');
    expect(v.fix('dead lift 100 kg'), 'deadlift 100 kg');
    expect(v.fix('lat pull down'), 'lat pulldown');
  });

  test('real words and other exercises are left alone', () {
    final v = workout();
    for (final s in [
      'leg raise 3 sets',
      'dumbbell curl 12 reps',
      'pull ups 3 sets of 8',
      '3 sets of 10 at 60 kg',
      'warm up then squat',
      'squad 5 reps', // too short to tell apart; the AI handles it
      'bench breast 5 reps', // the extra "t" changes the sound; the AI handles it
    ]) {
      expect(v.fix(s), s, reason: s);
    }
    for (final n in names) {
      expect(v.fix(n), n, reason: n); // no library exercise turns into another
    }
  });

  test('best guess names more known phrases, but numbers must match', () {
    final v = workout();
    expect(v.best(['3 sets of car prices', '3 sets of calf raises']), '3 sets of calf raises');
    expect(v.best(['3 sets of car prices', '4 sets of calf raises']), '3 sets of car prices');
    expect(v.best(['bench press', 'bench breast']), 'bench press'); // tie keeps the top guess
  });

  test('food: best guess only, no sound-alike fixing', () {
    final v = VoiceVocab(commonFoods, fuzzy: false)..add(['moong dal chilla']);
    expect(v.best(['brown rice and dull', 'brown rice and dal']), 'brown rice and dal');
    expect(v.best(['two eggs', 'too eggs']), 'two eggs');
    expect(v.best(['200 g pawn ear', '200 g paneer']), '200 g paneer');
    expect(v.best(['moon dial chiller', 'moong dal chilla']), 'moong dal chilla'); // the user's own food
    expect(v.apply(['a solid bowl']), 'a solid bowl');
  });

  test('a repeated session is not doubled when chunks were corrected', () {
    final t = Transcript('');
    final v = workout();
    t.update('3 sets of car prices', done: true, shown: v.fix('3 sets of car prices'));
    final out = t.update(
      '3 sets of car prices then plank',
      done: false,
      shown: v.fix('3 sets of car prices then plank'),
    );
    expect(out, '3 sets of calf raises then plank');
  });
}
