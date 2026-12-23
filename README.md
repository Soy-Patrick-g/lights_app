# Lights – voice and touch control

Flutter app for an ESP32 home-lighting prototype. Living supports on, off and
automatic lighting. Bedroom supports on and off.

## Run

1. Install Flutter and run `flutter pub get`.
2. Set `kControllerUrl` in `lib/lamp_api.dart` to the ESP32 address.
3. Connect the phone to the controller’s local Wi-Fi and run `flutter run`.
4. Run `flutter analyze` and `flutter test` for checks.

Tap a quick command or use the microphone. “Enable automatic lighting” selects
living auto. “Disable automatic lighting” selects living off. The bulb shows the
reported output, and the text shows the mode.

## Controller contract

See [docs/api.md](docs/api.md) for endpoints, JSON examples and presentation text.

## Platform setup

- Android needs microphone and internet permissions, local HTTP enabled, and a
  speech recognition service query.
- iOS needs microphone, speech recognition and local-network usage descriptions
  and an appropriate local HTTP transport exception.

Speech recognition and controller connectivity should also be checked on a real
phone with the ESP32 firmware.
