import 'lamp_api.dart';

class Command {
  const Command(this.zones, this.mode);
  final List<Zone> zones;
  final Mode mode;
}

class ParseResult {
  const ParseResult.ok(Command this.command) : problem = null;
  const ParseResult.fail(String this.problem) : command = null;
  final Command? command;
  final String? problem;
}

ParseResult parseCommand(String raw) {
  final t = raw
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  bool has(String words) => RegExp('\\b(?:$words)\\b').hasMatch(t);

  final all = has('all|every|everything|both');
  final living = has('living|lounge|sitting');
  final bedroom = has('bedroom|bed room');

  final automatic = has('auto|automatic');
  final disableAuto = automatic && has('disable|off|stop');
  Mode? mode;
  if (disableAuto) {
    mode = Mode.off;
  } else if (automatic) {
    mode = Mode.auto;
  } else if (has('off|out')) {
    mode = Mode.off;
  } else if (has('on')) {
    mode = Mode.on;
  }

  var zones = <Zone>[
    if (all || living) Zone.living,
    if (all || bedroom) Zone.bedroom,
  ];

  if (zones.isEmpty && automatic) zones = [Zone.living];

  if (zones.isEmpty) {
    return const ParseResult.fail(
        'Say which light: living area, bedroom, or all.');
  }
  if (mode == null) {
    return const ParseResult.fail('Say what to do: on, off, or auto.');
  }
  if (automatic && zones.length == 1 && zones.single == Zone.bedroom) {
    return const ParseResult.fail(
        'Bedroom has no auto mode. Try “turn on bedroom”.');
  }
  if (mode == Mode.auto) {
    zones = zones.where((z) => z.hasAuto).toList();
    if (zones.isEmpty) {
      return const ParseResult.fail(
          'Bedroom has no auto mode. Try “turn on bedroom”.');
    }
  }
  return ParseResult.ok(Command(zones, mode));
}
