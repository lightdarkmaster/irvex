# IRVEX

An offline Android universal IR remote for phones with a built-in IR blaster.
The app uses Flutter, Dart null safety, Material 3 in dark mode, Riverpod, and a
native Kotlin bridge over Android's `ConsumerIrManager`.

## Status

- [x] **Phase 1 — Native IR bridge + hardware test screen**
- [ ] Phase 2 — Protocol encoders + unit tests
- [ ] Phase 3 — TV remote + setup wizard
- [ ] Phase 4 — Database import + other devices
- [ ] Phase 5 — AC support
- [ ] Phase 6 — Custom remotes, macros, backup

No remote-control codes are bundled yet. The Phase 1 test signal is only a
diagnostic carrier burst, not a device command.

## Phase 1 structure

```text
lib/
  main.dart                                  ProviderScope + app bootstrap
  app/
    app.dart                                 MaterialApp / dark theme wiring
    theme/app_theme.dart                     Material 3 light + dark themes
  core/ir/
    ir_bridge.dart                           Bridge contract, models, errors, validation
    method_channel_ir_bridge.dart            Dart side of the MethodChannel
    ir_bridge_provider.dart                  Riverpod provider for the bridge
    frequency_format.dart                    kHz display formatting
  features/ir_test/
    application/ir_test_controller.dart      AsyncNotifier state + test transmission
    domain/diagnostic_burst.dart             Diagnostic timing burst (not a remote code)
    presentation/ir_test_screen.dart         Hardware test UI
android/app/src/main/
  AndroidManifest.xml                        TRANSMIT_IR permission + optional IR feature
  kotlin/com/example/irvex/
    MainActivity.kt                          Registers the MethodChannel
    ir/IrMethodChannel.kt                    ConsumerIrManager wrapper
test/
  helpers/fake_ir_bridge.dart
  core/ir/method_channel_ir_bridge_test.dart
  features/ir_test/ir_test_controller_test.dart
  features/ir_test/ir_test_screen_test.dart
```

## Native channel contract

Channel: `dev.irvex/ir`

| Method | Arguments | Success result |
| --- | --- | --- |
| `hasIrEmitter` | none | `Boolean` |
| `getCarrierFrequencies` | none | `List<Map<String, Int>>` with `min` and `max` in Hz |
| `transmit` | `frequency: Int`, `pattern: List<Int>` | `null` |

`pattern` alternates on/off durations in microseconds. It must be non-empty,
have an even number of entries, and contain only positive values. Android
rejects odd-length patterns.

Error codes: `NO_IR_EMITTER`, `UNSUPPORTED_FREQUENCY`, `INVALID_ARGUMENTS`,
`PERMISSION_DENIED`, `TRANSMIT_FAILED`, `IR_UNAVAILABLE`.

Frequency support is validated against the ranges reported by Android. If the
driver reports no ranges, the bridge lets `ConsumerIrManager.transmit` make the
final decision and maps an `IllegalArgumentException` to
`UNSUPPORTED_FREQUENCY`. Dart maps every platform error to a typed
`IrException` with a user-readable message.

## Commands

```powershell
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run -d <android-device-id>
flutter build apk --debug
```

The debug APK is written to `build/app/outputs/flutter-apk/app-debug.apk`.

## Verifying Phase 1 on a phone

1. Run `flutter run -d <android-device-id>` with the phone connected over USB
   (USB debugging enabled), or install the debug APK with `adb install -r`.
2. The app opens on **IR bridge test** in dark mode.
3. Confirm the **IR emitter** panel shows **Available** and lists the carrier
   ranges reported by Android.
4. Point the phone's top edge at another phone's camera (front cameras often
   show IR as a faint purple-white flicker) or at an IR receiver, then tap
   **Send test burst** at 38 kHz.
5. A **Burst sent at 38 kHz** card and a camera flicker confirm the emitter
   path. Haptic feedback fires when the button is pressed.
6. Select 56 kHz and send. If the phone does not report 56 kHz, the app shows
   **Frequency not supported** plus the native message and supported ranges.
7. On a phone or emulator without an emitter, the screen shows
   **No IR emitter detected** and keeps **Send test burst** disabled.
