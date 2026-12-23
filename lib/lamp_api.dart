import 'dart:convert';
import 'package:http/http.dart' as http;

/// ESP32 address on the local Wi-Fi. Change to match your firmware.
const kControllerUrl = 'http://192.168.4.1';

enum Zone { living, bedroom }

enum Mode { on, off, auto }

extension ZoneInfo on Zone {
  String get label => this == Zone.living ? 'Living area' : 'Bedroom';
  bool get hasAuto => this == Zone.living;
}

class LampException implements Exception {
  LampException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ZoneStatus {
  const ZoneStatus(this.mode, this.lightOn);
  final Mode mode;
  final bool lightOn;
}

class LampStatus {
  const LampStatus(this.zones, {required this.motion, required this.dark});
  final Map<Zone, ZoneStatus> zones;
  final bool motion;
  final bool dark;

  factory LampStatus.parse(String body) {
    Never invalid() => throw LampException('Invalid controller status.');
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return invalid();
    }
    if (decoded is! Map<String, dynamic>) return invalid();
    final zones = <Zone, ZoneStatus>{};
    for (final zone in Zone.values) {
      final value = decoded[zone.name];
      if (value is! Map<String, dynamic> || value['light_on'] is! bool) {
        return invalid();
      }
      final matches = Mode.values.where((m) => m.name == value['mode']);
      if (matches.isEmpty || (matches.first == Mode.auto && !zone.hasAuto)) {
        return invalid();
      }
      zones[zone] = ZoneStatus(matches.first, value['light_on'] as bool);
    }
    final sensors = decoded['sensors'];
    if (sensors is! Map<String, dynamic> ||
        sensors['motion'] is! bool ||
        sensors['dark'] is! bool) {
      return invalid();
    }
    return LampStatus(Map.unmodifiable(zones),
        motion: sensors['motion'] as bool, dark: sensors['dark'] as bool);
  }
}

/// HTTP contract documented in docs/api.md.
class LampApi {
  LampApi({this.baseUrl = kControllerUrl, http.Client? client})
      : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  static const _timeout = Duration(seconds: 4);

  Future<LampStatus> status() async {
    final r = await _client.get(Uri.parse('$baseUrl/status')).timeout(_timeout);
    if (r.statusCode != 200) {
      throw LampException('Controller replied ${r.statusCode}');
    }
    return LampStatus.parse(r.body);
  }

  Future<void> set(Zone zone, Mode mode) async {
    final r = await _client
        .post(
          Uri.parse('$baseUrl/zone/${zone.name}'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'mode': mode.name}),
        )
        .timeout(_timeout);
    if (r.statusCode != 200) {
      throw LampException('Controller replied ${r.statusCode}');
    }
  }

  void close() => _client.close();
}
