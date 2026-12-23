import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/dictation.dart';

void main() {
  test('a pause inside one session keeps the earlier chunk', () {
    final t = Transcript('');
    t.update('bench', done: false);
    t.update('bench three sets of eight', done: false);
    expect(t.update('bench three sets of eight', done: true), 'bench three sets of eight'); // chunk marked done
    t.update('then', done: false);
    expect(t.update('then squats', done: false), 'bench three sets of eight then squats');
  });

  test('a new chunk without a done flag is still kept', () {
    final t = Transcript('');
    t.update('bench three sets of eight at sixty', done: false);
    expect(t.update('squat', done: false), 'bench three sets of eight at sixty squat');
  });

  test('a final result that repeats the whole session is not doubled', () {
    final t = Transcript('');
    t.update('bench three sets', done: true);
    t.update('squat five', done: false);
    expect(t.update('bench three sets squat five', done: true), 'bench three sets squat five');
  });

  test('a restarted session appends to what was there, including typed text', () {
    final t = Transcript('Gym:');
    t.update('bench three sets', done: false);
    t.newSession();
    expect(t.update('ran five k', done: false), 'Gym: bench three sets ran five k');
  });

  test('normal revisions while speaking replace the current chunk', () {
    final t = Transcript('');
    t.update('bench 3', done: false);
    expect(t.update('bench three sets', done: false), 'bench three sets');
  });
}
