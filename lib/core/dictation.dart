import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'voice_vocab.dart';

/// Keeps listening until the user taps Stop (D-069). Android ends a recognition session after a
/// short silence it won't let us change; we start a new one and keep appending, so a pause to
/// think doesn't end the dictation. Hard stop after 2 minutes or when the app goes to background.
class Dictation {
  Dictation({required this.onText, required this.onActive, required this.onFail, this.vocab});

  /// Picks and fixes what was heard (D-076); null keeps the recogniser's top guess.
  final VoiceVocab? vocab;

  /// The whole text so far (what was there before + everything heard).
  final void Function(String text) onText;
  final void Function(bool listening) onActive;
  final void Function(String message) onFail;

  final _stt = SpeechToText();
  bool _ready = false, _want = false, _restartQueued = false;
  var _t = Transcript('');
  DateTime _lastStart = DateTime(0);
  Timer? _cap;
  AppLifecycleListener? _life;

  bool get active => _want;

  Future<void> start(String current) async {
    if (_want) return;
    if (!_ready) {
      _ready = await _stt.initialize(onStatus: _status, onError: _error);
      if (!_ready) {
        onFail("Voice input isn't available. Allow the microphone for QuestFit, or type instead.");
        return;
      }
    }
    _t = Transcript(current);
    _want = true;
    onActive(true);
    _cap = Timer(const Duration(minutes: 2), stop);
    _life ??= AppLifecycleListener(onPause: stop, onHide: stop);
    await _listen();
  }

  Future<void> _listen() async {
    if (!_want) return;
    _t.newSession(); // everything heard so far is kept; the new session appends
    _lastStart = DateTime.now();
    await _stt.listen(
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
        listenFor: const Duration(minutes: 2),
        pauseFor: const Duration(seconds: 30),
      ),
      onResult: (r) {
        if (!_want) return;
        final heard = r.recognizedWords;
        final shown = vocab?.apply([heard, for (final a in r.alternates) if (a.recognizedWords != heard) a.recognizedWords]);
        onText(_t.update(heard, done: r.resultTypeValue != ResultType.partial, shown: shown));
      },
    );
  }

  void _status(String s) {
    if (_want && (s == 'done' || s == 'notListening')) _restart();
  }

  void _error(SpeechRecognitionError e) {
    if (!_want) return;
    // Silence and "didn't catch that" are normal pauses, not failures.
    if (e.errorMsg == 'error_no_match' || e.errorMsg == 'error_speech_timeout') return _restart();
    stop();
    onFail('Voice input stopped. Tap the mic to try again, or type instead.');
  }

  /// At most one restart per 500 ms; 'done' and 'notListening' often arrive together.
  void _restart() {
    if (_restartQueued) return;
    _restartQueued = true;
    final wait = const Duration(milliseconds: 500) - DateTime.now().difference(_lastStart);
    Future.delayed(wait.isNegative ? Duration.zero : wait, () {
      _restartQueued = false;
      if (_want && !_stt.isListening) _listen();
    });
  }

  Future<void> stop() async {
    if (!_want) return;
    _want = false;
    _cap?.cancel();
    onActive(false);
    await _stt.stop();
  }

  void dispose() {
    _want = false;
    _cap?.cancel();
    _life?.dispose();
    _stt.cancel();
  }
}

/// Joins what the recognizer reports into one growing text. Android's recognizer splits speech
/// at pauses: it marks a chunk as done ("intermediate" result) and then reports only the new
/// words, so each finished chunk has to be kept here, or a pause wipes what came before.
class Transcript {
  Transcript(String initial) : _base = initial.trim(), _start = initial.trim();

  String _base; // kept text: what was there before + finished chunks (as shown)
  String _start; // _base when the current recognition session began
  String _seg = ''; // the chunk being heard now (as shown)
  // The recogniser's own words, for the repeat checks: a corrected chunk may differ (D-076).
  String _segRaw = '', _sessionRaw = '';

  String get text => [_base, _seg].where((s) => s.isNotEmpty).join(' ');

  /// [heard] is the recogniser's top guess; [shown] is what to display for it (corrected).
  String update(String heard, {required bool done, String? shown}) {
    heard = heard.trim();
    if (heard.isEmpty) return text;
    if (_sessionRaw.isNotEmpty && _norm(heard).startsWith(_norm(_sessionRaw))) {
      _base = _start; // the recognizer repeated the whole session; don't double it
      _sessionRaw = '';
    } else if (_segRaw.isNotEmpty && heard.length < _segRaw.length ~/ 2 && !_norm(_segRaw).startsWith(_norm(heard))) {
      _commit(); // a new chunk began without the last one being flagged as done
    }
    _segRaw = heard;
    _seg = (shown ?? heard).trim();
    final t = text;
    if (done) _commit();
    return t;
  }

  void newSession() {
    _commit();
    _start = _base;
    _sessionRaw = '';
  }

  void _commit() {
    _base = text;
    _sessionRaw = [_sessionRaw, _segRaw].where((s) => s.isNotEmpty).join(' ');
    _seg = _segRaw = '';
  }

  static String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}
