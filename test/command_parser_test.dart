import 'package:flutter_test/flutter_test.dart';
import 'package:lights_app/command_parser.dart';
import 'package:lights_app/lamp_api.dart';

void main() {
  test('turn on living area', () {
    final c = parseCommand('Turn on the living area').command!;
    expect(c.zones, [Zone.living]);
    expect(c.mode, Mode.on);
  });

  test('off wins when both words appear', () {
    final c = parseCommand('turn off the lights on bedroom').command!;
    expect(c.zones, [Zone.bedroom]);
    expect(c.mode, Mode.off);
  });

  test('all lights off', () {
    final c = parseCommand('switch everything off').command!;
    expect(c.zones, Zone.values);
    expect(c.mode, Mode.off);
  });

  test('auto applies only to living area', () {
    expect(parseCommand('set all to auto').command!.zones, [Zone.living]);
    expect(parseCommand('bedroom auto').problem, isNotNull);
  });

  test('missing zone or action gives guidance', () {
    expect(parseCommand('turn on').problem, isNotNull);
    expect(parseCommand('living area').problem, isNotNull);
  });
}
