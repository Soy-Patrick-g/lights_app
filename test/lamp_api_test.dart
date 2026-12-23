import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lights_app/lamp_api.dart';

const validStatus = '''
{"living":{"mode":"auto","light_on":false},
 "bedroom":{"mode":"on","light_on":true},
 "sensors":{"motion":false,"dark":true}}
''';

void main() {
  test('parses modes, actual output and sensors independently', () {
    final status = LampStatus.parse(validStatus);
    expect(status.zones[Zone.living]!.mode, Mode.auto);
    expect(status.zones[Zone.living]!.lightOn, isFalse);
    expect(status.zones[Zone.bedroom]!.mode, Mode.on);
    expect(status.zones[Zone.bedroom]!.lightOn, isTrue);
    expect(status.motion, isFalse);
    expect(status.dark, isTrue);
  });

  for (final body in [
    'not json',
    'null',
    '[]',
    '{}',
    validStatus.replaceFirst('"auto"', '"unknown"'),
    validStatus.replaceFirst('"on"', '"auto"'),
    validStatus.replaceFirst('"light_on":false', '"light_on":"false"'),
    validStatus.replaceFirst('"motion":false', '"motion":0'),
    validStatus.replaceFirst('"dark":true', '"other":true'),
  ]) {
    test('rejects malformed status $body', () {
      expect(() => LampStatus.parse(body), throwsA(isA<LampException>()));
    });
  }

  test('uses the specified paths and JSON body', () async {
    final requests = <http.Request>[];
    final api = LampApi(
        baseUrl: 'http://controller',
        client: MockClient((r) async {
          requests.add(r);
          return http.Response(r.method == 'GET' ? validStatus : '', 200);
        }));
    await api.status();
    await api.set(Zone.living, Mode.auto);
    await api.set(Zone.bedroom, Mode.off);
    expect(requests.map((r) => '${r.method} ${r.url.path}'),
        ['GET /status', 'POST /zone/living', 'POST /zone/bedroom']);
    expect(jsonDecode(requests[1].body), {'mode': 'auto'});
    expect(jsonDecode(requests[2].body), {'mode': 'off'});
    api.close();
  });

  test('reports non-200 responses', () async {
    final api =
        LampApi(client: MockClient((_) async => http.Response('', 400)));
    await expectLater(
        api.set(Zone.bedroom, Mode.auto), throwsA(isA<LampException>()));
    await expectLater(api.status(), throwsA(isA<LampException>()));
    api.close();
  });
}
