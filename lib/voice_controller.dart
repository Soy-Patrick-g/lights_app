import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'command_parser.dart';
import 'lamp_api.dart';

enum Conn { checking, online, offline, error }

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
  bool _disposed = false;
  Timer? _poll;
  Future<void>? _refreshing;

  Conn conn = Conn.checking;
  Phase phase = Phase.idle;
  bool holding = false;
  LampStatus? status;
  String? statusError;
  String heard = '';
  double level = 0; // 0..1, drives the mic ring
  Outcome? outcome;

  Future<void> init() async {
    // Start status independently of speech initialization.
    resumePolling();
    _ready = await _stt.initialize(onError: _onError, onStatus: _onStatus);
  }

  void resumePolling() {
    if (_disposed || _poll != null) return;
    refresh();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => refresh());
  }

  void pausePolling() {
    _poll?.cancel();
    _poll = null;
  }

  Future<void> refresh() async {
    if (_disposed || phase == Phase.sending) return;
    await _fetchStatus();
  }

  Future<void> _fetchStatus() {
    if (_disposed) return Future.value();
    return _refreshing ??= _loadStatus().whenComplete(() => _refreshing = null);
  }

  Future<void> _loadStatus() async {
    try {
      final result = await _api.status();
      if (_disposed) return;
      status = result;
      statusError = null;
      conn = Conn.online;
    } on LampException catch (e) {
      if (_disposed) return;
      status = null;
      statusError = e.message;
      conn = Conn.error;
    } catch (_) {
      if (_disposed) return;
      status = null;
      statusError = null;
      conn = Conn.offline;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> start({required bool hold}) async {
    if (phase != Phase.idle) return;
    if (!_ready) {
      _ready = await _stt.initialize(onError: _onError, onStatus: _onStatus);
    }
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
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenFor: const Duration(seconds: 12),
        pauseFor: const Duration(seconds: 2),
      ),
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
      outcome = const Outcome(
          'Didn’t hear anything. Tap the mic and try again.',
          ok: false);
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
      await _refreshing;
      for (final z in cmd.zones) {
        await _api.set(z, cmd.mode);
      }
      await _fetchStatus();
      if (conn != Conn.online) {
        outcome = Outcome(
            statusError ??
                'Command sent, but controller status could not be refreshed.',
            ok: false);
      } else {
        outcome = Outcome(
            '${cmd.zones.map((z) => z.label).join(' and ')} set to ${cmd.mode.name}.',
            ok: true);
      }
    } catch (_) {
      status = null;
      conn = Conn.offline;
      outcome = const Outcome(
          'Couldn’t reach the controller. Check your phone is on the lighting Wi-Fi, then try again.',
          ok: false);
    }
    phase = Phase.idle;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    pausePolling();
    _api.close();
    _stt.cancel();
    super.dispose();
  }
}
