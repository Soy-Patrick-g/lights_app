// Keep the Material import compatible with stable Flutter releases.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'lamp_api.dart';
import 'theme.dart';
import 'voice_controller.dart';

class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key});

  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> with WidgetsBindingObserver {
  late final VoiceController c = VoiceController(LampApi())..init();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Initialize only after the observer is registered.
    c;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      c.resumePolling();
    } else {
      c.pausePolling();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final listening = c.phase == Phase.listening;
            final hint = !listening
                ? 'Tap to talk, or press and hold'
                : c.holding
                    ? 'Release to send'
                    : 'Listening. Tap to send';
            return CustomScrollView(slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Text('Lights', style: t.headlineSmall),
                        const Spacer(),
                        _LinkPill(c),
                      ]),
                      const SizedBox(height: 16),
                      _Zones(c),
                      const Spacer(),
                      _Transcript(c),
                      const Spacer(),
                      Center(child: _MicButton(c)),
                      Center(
                        child: Text(hint,
                            style: t.bodyMedium?.copyWith(color: p.inkSoft)),
                      ),
                      const SizedBox(height: 20),
                      _QuickCommands(c),
                    ],
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _LinkPill extends StatelessWidget {
  const _LinkPill(this.c);
  final VoiceController c;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final (label, dot) = switch (c.conn) {
      Conn.online => ('Connected', p.accent),
      Conn.offline => ('Offline. Tap to retry', p.danger),
      Conn.error => ('Status error. Tap to retry', p.danger),
      Conn.checking => ('Checking…', p.inkSoft),
    };
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: c.conn == Conn.offline || c.conn == Conn.error ? c.refresh : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ]),
        ),
      ),
    );
  }
}

class _Zones extends StatelessWidget {
  const _Zones(this.c);
  final VoiceController c;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final t = Theme.of(context).textTheme;
    final rows = <Widget>[];
    for (final z in Zone.values) {
      final zoneStatus = c.status?.zones[z];
      final m = zoneStatus?.mode;
      final lit = zoneStatus?.lightOn == true;
      if (rows.isNotEmpty) rows.add(Divider(height: 1, color: p.line));
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(children: [
          Semantics(
            label: zoneStatus == null
                ? 'Light state unknown'
                : (lit ? 'Light on' : 'Light off'),
            child: Icon(lit ? Icons.lightbulb : Icons.lightbulb_outline,
                color: lit ? p.accent : p.inkSoft),
          ),
          const SizedBox(width: 12),
          Text(z.label, style: t.titleMedium),
          const Spacer(),
          Text(
            m == null
                ? '–'
                : '${m.name[0].toUpperCase()}${m.name.substring(1)}',
            style: t.titleMedium?.copyWith(
                color: lit ? p.ink : p.inkSoft,
                fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ]),
      ));
    }
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(children: [
        ...rows,
        if (c.statusError != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(c.statusError!,
                style: t.bodyMedium?.copyWith(color: p.danger)),
          ),
      ]),
    );
  }
}

class _Transcript extends StatelessWidget {
  const _Transcript(this.c);
  final VoiceController c;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final t = Theme.of(context).textTheme;
    final empty = c.heard.isEmpty;
    final text = empty
        ? (c.phase == Phase.listening
            ? 'Listening…'
            : 'Say “turn on living area”')
        : c.heard;
    final o = c.outcome;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        text,
        style: GoogleFonts.bricolageGrotesque(
          fontSize: 32,
          height: 1.15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.5,
          color: empty ? p.inkSoft : p.ink,
        ),
      ),
      const SizedBox(height: 16),
      Semantics(
        liveRegion: true,
        child: c.phase == Phase.sending
            ? Text('Sending…', style: t.bodyLarge?.copyWith(color: p.inkSoft))
            : o == null
                ? const SizedBox(height: 24)
                : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(
                        o.ok ? Icons.check_circle_outline : Icons.error_outline,
                        size: 20,
                        color: o.ok ? p.accent : p.danger),
                    const SizedBox(width: 8),
                    Expanded(child: Text(o.text, style: t.bodyLarge)),
                  ]),
      ),
    ]);
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton(this.c);
  final VoiceController c;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final listening = c.phase == Phase.listening;
    final busy = c.phase == Phase.sending;
    final still = MediaQuery.of(context).disableAnimations;
    final ring = listening && !still ? 104 + 64 * c.level : 104.0;
    return Semantics(
      button: true,
      label: listening ? 'Stop listening and send command' : 'Voice command',
      hint: 'Tap to start. Press and hold to talk.',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap:
            busy ? null : (listening ? c.finish : () => c.start(hold: false)),
        onLongPressStart: busy ? null : (_) => c.start(hold: true),
        onLongPressEnd: (_) => c.release(),
        child: SizedBox(
          width: 176,
          height: 176,
          child: Stack(alignment: Alignment.center, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOutExpo,
              width: ring,
              height: ring,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.accent.withValues(alpha: listening ? 0.2 : 0),
              ),
            ),
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: listening ? p.accent : p.surface,
                border: Border.all(
                    color: listening ? p.accent : p.line, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(listening ? Icons.graphic_eq : Icons.mic_none,
                  size: 40, color: listening ? p.onAccent : p.ink),
            ),
          ]),
        ),
      ),
    );
  }
}

class _QuickCommands extends StatelessWidget {
  const _QuickCommands(this.c);
  final VoiceController c;

  static const _items = {
    'Living area on': 'turn on living area',
    'Living area off': 'turn off living area',
    'Living area auto': 'enable automatic lighting',
    'Bedroom on': 'turn on bedroom',
    'Bedroom off': 'turn off bedroom',
    'All off': 'turn off all lights',
  };

  @override
  Widget build(BuildContext context) {
    final idle = c.phase == Phase.idle;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final e in _items.entries)
        ActionChip(
          label: Text(e.key),
          onPressed: idle ? () => c.run(e.value) : null,
        ),
    ]);
  }
}
