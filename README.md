# Lights – voice control screen

1. `flutter create lights_app`, then copy `lib/`, `test/` and `pubspec.yaml` over the generated ones.
2. `flutter pub get`, then `flutter test` (parser tests) and `flutter run` on a real phone (speech needs a device).
3. Set the ESP32 address in `lib/lamp_api.dart` (`kControllerUrl`).

ESP32 contract expected by the app:
- `GET /status` → `{"living":"auto","bedroom":"off"}`
- `POST /zone/living|bedroom` with `{"mode":"on|off|auto"}` → 200 (bedroom has no auto)

Platform setup
- Android `AndroidManifest.xml`: `RECORD_AUDIO`, `INTERNET`, `android:usesCleartextTraffic="true"` on `<application>`, and a `<queries>` entry for `android.speech.RecognitionService`.
- iOS `Info.plist`: `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription`, `NSLocalNetworkUsageDescription`, and an ATS exception for local HTTP.
