import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lights_app/lamp_api.dart';
import 'package:lights_app/voice_controller.dart';

const statusBody = '''
{"living":{"mode":"auto","light_on":false},
 "bedroom":{"mode":"off","light_on":false},
 "sensors":{"motion":false,"dark":true}}
''';

void main() {
  test('successful command reads actual status after posting', () async {
    final paths = <String>[];
    final controller = VoiceController(LampApi(client: MockClient((r) async {
      paths.add('${r.method} ${r.url.path}');
      return http.Response(r.method == 'GET' ? statusBody : '', 200);
    })));
    await controller.run('Enable automatic lighting');
    expect(paths, ['POST /zone/living', 'GET /status']);
    expect(controller.status!.zones[Zone.living]!.mode, Mode.auto);
    expect(controller.status!.zones[Zone.living]!.lightOn, isFalse);
    expect(controller.outcome!.ok, isTrue);
    controller.dispose();
  });

  test('malformed status is visible as an error', () async {
    final controller = VoiceController(
        LampApi(client: MockClient((_) async => http.Response('{}', 200))));
    await controller.refresh();
    expect(controller.conn, Conn.error);
    expect(controller.status, isNull);
    expect(controller.statusError, contains('Invalid'));
    controller.dispose();
  });

  testWidgets('polls without overlap and stops while paused or disposed',
      (tester) async {
    final pending = <Completer<http.Response>>[];
    final controller = VoiceController(LampApi(client: MockClient((_) {
      final response = Completer<http.Response>();
      pending.add(response);
      return response.future;
    })));
    controller.resumePolling();
    await tester.pump();
    expect(pending.length, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(pending.length, 1);
    pending.first.complete(http.Response(statusBody, 200));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(pending.length, 2);
    controller.pausePolling();
    pending.last.complete(http.Response(statusBody, 200));
    await tester.pump();
    await tester.pump(const Duration(seconds: 9));
    expect(pending.length, 2);
    controller.resumePolling();
    await tester.pump();
    expect(pending.length, 3);
    pending.last.complete(http.Response(statusBody, 200));
    await tester.pump();
    controller.dispose();
    await tester.pump(const Duration(seconds: 9));
    expect(pending.length, 3);
  });
}
