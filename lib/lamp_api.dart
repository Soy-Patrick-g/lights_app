import 'dart:convert';
import 'package:http/http.dart' as http;

/// ESP32 address on the local Wi-Fi. Change to match your firmware.
const kControllerUrl = 'http://192.168.4.1';

enum Zone { living, bedroom }

enum Mode { on, off, auto }

extension ZoneInfo on Zone {
  String get label => this == Zone.living ? 'Living area' : 'Bedroom';
  bool get hasAuto => this == Zone.living; // PIR + LDR live here only
}

class LampException implements Exception {
  LampException(this.message);
  final String message;
}

/// Contract: GET /status -> {"living":"auto","bedroom":"off"}
///           POST /zone/<living|bedroom>  {"mode":"on|off|auto"}
class LampApi {
  LampApi({this.baseUrl = kControllerUrl});

  final String baseUrl;
  static const _timeout = Duration(seconds: 4);

  Future<Map<Zone, Mode>> status() async {
    final r = await http.get(Uri.parse('$baseUrl/status')).timeout(_timeout);
    if (r.statusCode != 200) throw LampException('Controller replied ${r.statusCode}');
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return {for (final z in Zone.values) z: _mode(j[z.name])};
  }

  Future<void> set(Zone zone, Mode mode) async {
    final r = await http
        .post(
          Uri.parse('$baseUrl/zone/${zone.name}'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'mode': mode.name}),
        )
        .timeout(_timeout);
    if (r.statusCode != 200) throw LampException('Controller replied ${r.statusCode}');
  }

  Mode _mode(Object? v) =>
      Mode.values.firstWhere((m) => m.name == v, orElse: () => Mode.off);
}
