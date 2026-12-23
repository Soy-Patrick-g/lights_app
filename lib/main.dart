// Keep the Material import compatible with stable Flutter releases.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'theme.dart';
import 'voice_screen.dart';

void main() => runApp(const LightsApp());

class LightsApp extends StatelessWidget {
  const LightsApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Lights',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Palette.light, Brightness.light),
        darkTheme: buildTheme(Palette.dark, Brightness.dark),
        themeMode: ThemeMode.system,
        home: const VoiceScreen(),
      );
}
