import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'command_parser.dart';
import 'lamp_api.dart';

enum Conn { checking, online, offline }

enum Phase { idle, listening, sending }

class Outcome {
  const Outcome(this.text, {required this.ok});
  final String text;
  final bool ok;
}

class VoiceController extends ChangeNotifier {
  VoiceController(this._api);

  final LampApi _api;
  final _stt = SpeechToText();
  bool _ready = false;
  bool _submitted = false;

  Conn conn = Conn.checking;
  Phase phase = Phase.idle;
  bool holding = false;
  Map<Zone, Mode> zones = {};
  String heard = '';
  double level = 0; // 0..1, drives the mic ring
  Outcome? outcome;

  Future<void> init() async {
    _ready = await _stt.initialize(onError: _onError, onStatus: _onStatus);
    await refresh();
  }

  Future<void> refresh() async {
    conn = Conn.checking;
    notifyListeners();
    try {
      zones = await _api.status();
      conn = Conn.online;
    } catch (_) {
      conn = Conn.offline;
    }
    notifyListeners();
  }

  Future<void> start({required bool hold}) async {
    if (phase != Phase.idle) return;
    if (!_ready) _ready = await _stt.initialize(onError: _onError, onStatus: _onStatus);
    if (!_ready) {
      outcome = const Outcome(
          'Voice isn’t available. Allow microphone and speech access in Settings.',
          ok: false);
      notifyListeners();
      return;
    }
    holding = hold;
    _submitted = false;
    heard = '';
    outcome = null;
    phase = Phase.listening;
    notifyListeners();
    HapticFeedback.mediumImpact();
    await _stt.listen(
      onResult: _onResult,
      onSoundLevelChange: (db) {
        level = ((db + 2) / 12).clamp(0.0, 1.0); // approximate across platforms
        notifyListeners();
      },
      listenFor: const Duration(seconds: 12),
      pauseFor: const Duration(seconds: 2),
      listenOptions: SpeechListenOptions(partialResults: true, cancelOnError: true),
    );
  }

  /// Tap-to-toggle: stop listening and send what was heard.
  Future<void> finish() async {
    if (phase != Phase.listening) return;
    await _stt.stop();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    await _submit();
  }

  /// Hold-to-talk release.
  Future<void> release() async {
    if (holding) await finish();
  }

  void _onResult(SpeechRecognitionResult r) {
    heard = r.recognizedWords;
    notifyListeners();
    if (r.finalResult && !holding) _submit();
  }

  void _onStatus(String s) {
    if (s == 'done' && phase == Phase.listening && !holding) {
      Future<void>.delayed(const Duration(milliseconds: 300), _submit);
    }
  }

  void _onError(SpeechRecognitionError e) {
    final denied = e.errorMsg.contains('permission');
    if (phase == Phase.listening && !denied) {
      _submit(); // no_match / timeout: falls through to “didn’t hear”
      return;
    }
    phase = Phase.idle;
    level = 0;
    outcome = Outcome(
        denied
            ? 'Microphone access is off. Allow it in Settings to use voice.'
            : 'Voice stopped unexpectedly. Tap the mic to try again.',
        ok: false);
    notifyListeners();
  }

  Future<void> _submit() async {
    if (_submitted) return;
    _submitted = true;
    level = 0;
    final text = heard.trim();
    if (text.isEmpty) {
      phase = Phase.idle;
      outcome = const Outcome('Didn’t hear anything. Tap the mic and try again.', ok: false);
      notifyListeners();
      return;
    }
    await run(text);
  }

  /// Runs a phrase, from voice or from a quick-command chip.
  Future<void> run(String text) async {
    if (phase == Phase.sending) return;
    heard = text;
    final parsed = parseCommand(text);
    final cmd = parsed.command;
    if (cmd == null) {
      phase = Phase.idle;
      outcome = Outcome(parsed.problem!, ok: false);
      notifyListeners();
      return;
    }
    phase = Phase.sending;
    outcome = null;
    notifyListeners();
    try {
      for (final z in cmd.zones) {
        await _api.set(z, cmd.mode);
      }
      zones = {...zones, for (final z in cmd.zones) z: cmd.mode};
      conn = Conn.online;
      outcome = Outcome(
          '${cmd.zones.map((z) => z.label).join(' and ')} set to ${cmd.mode.name}.',
          ok: true);
    } catch (_) {
      conn = Conn.offline;
      outcome = const Outcome(
          'Couldn’t reach the controller. Check your phone is on the lighting Wi-Fi, then try again.',
          ok: false);
    }
    phase = Phase.idle;
    notifyListeners();
  }

  @override
  void dispose() {
    _stt.cancel();
    super.dispose();
  }
}
