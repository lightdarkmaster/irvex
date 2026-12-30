# IRVEX

An offline Android universal IR remote for phones with a built-in IR blaster.
The app uses Flutter, Dart null safety, dark-first Material 3 with a light
theme, Riverpod, and a native Kotlin bridge over Android's `ConsumerIrManager`.

## Status

- [x] **Phase 1 — Native IR bridge + hardware test screen**
- [x] **Phase 2 — Protocol encoders, importers + unit tests**
- [x] **Phase 3 — Home / Category / Brand / Test / TV Remote flow**
- [x] **Phase 4 — SQLite persistence + multi-device catalog and fixed remotes**
- [x] **Phase 5 — Air-conditioner support (Midea 48-bit full-state profile)**
- [x] **Phase 6 — Custom remotes, macros and JSON backup/restore**

The local catalog contains 62 code sets: 60 real Flipper-IRDB `.ir` files
(22 TV, 8 light/LED, 6 each of fan, set-top box, projector, speaker and DVD)
plus two full-state Midea AC profiles (`Midea`, and `Generic` as
Midea-compatible). Saved remotes, favorites, custom buttons and macros persist
in on-device SQLite. The redesign adds glass surfaces, a shader-drawn TV slab,
the rewritten spring `RemoteButton`, Hero transitions, tilt, LED blink, and
reduced-motion / flat low-power settings.

**Hardware verification is still required on a physical phone with an IR
emitter.** No device was connected while building Phases 4–6, and the user’s
AC brand/model was not supplied, so the AC implementation is provisional.
The Phase 1 test signal remains a diagnostic carrier burst, not a device
command.

**Design refresh (in progress):** the token system and Home screen slice are
implemented (deep charcoal, Ember accent, Plus Jakarta Sans, Fluent Emoji 3D
category art, Lucide line icons, collapsing glass nav bar, bento grid and
floating glass dock). Remaining screens, app icon and splash are queued for
subsequent passes. Tokens, icon audit and previews:
[`docs/design-tokens.md`](docs/design-tokens.md).

- Phase 4–6 features, catalog provenance, checks and known limits:
  [`docs/phase-4-6.md`](docs/phase-4-6.md)
- Historical Phase 3 review build:
  [`docs/phase-3-sample-flow.md`](docs/phase-3-sample-flow.md)
- IR engine details, timing tables, importer rules and references:
  [`docs/ir-engine.md`](docs/ir-engine.md)
- Device list, data-driven layout contract and phase mapping:
  [`docs/device-remotes-architecture.md`](docs/device-remotes-architecture.md)

## Project structure

```text
lib/
  main.dart                                  ProviderScope + app bootstrap
  app/
    app.dart                                 MaterialApp + Home wiring
    theme/app_theme.dart                     Material 3 light + dark themes
    theme/theme_mode_provider.dart           Dark-first theme toggle state
  core/database/app_database.dart            SQLite schema, seed remotes, provider
  core/settings/ui_settings.dart             Reduced-motion + flat low-power settings
  core/ir/
    ir_bridge.dart                           Bridge contract, models, errors, validation
    method_channel_ir_bridge.dart            Dart side of the MethodChannel
    ir_bridge_provider.dart                  Riverpod provider for the bridge
    frequency_format.dart                    kHz display formatting
    ir_protocol.dart                         IrProtocol enum
    ir_signal.dart                           Validated transmit-ready signal model
    ir_engine.dart                           Barrel export for the pure-Dart engine
    ac/
      ac_state.dart                          Complete AC state model
      ac_profile.dart                        Brand AC profile registry
    encoders/
      midea_ac_encoder.dart                  Midea 48-bit full-state AC encoder
      waveform_builder.dart                  Run merging + frame-period padding
      encoder_validation.dart                Shared field-width / repeat checks
      nec_encoder.dart                       NEC + extended NEC
      samsung_encoder.dart                   Samsung32
      sirc_encoder.dart                      Sony SIRC 12/15/20
      rc5_encoder.dart                       RC5 + 7-bit RC5X
      rc6_encoder.dart                       RC6 mode 0
      kaseikyo_encoder.dart                  Kaseikyo + Panasonic helpers
      raw_encoder.dart                       Raw timing normalization
    importers/
      ir_import_exception.dart               Located import errors
      flipper_ir_importer.dart               Flipper .ir v1 parser
      pronto_hex_importer.dart               Raw 0000 Pronto Hex parser
  features/ir_test/
    application/ir_test_controller.dart      AsyncNotifier state + test transmission
    domain/diagnostic_burst.dart             Diagnostic timing burst (not a remote code)
    presentation/ir_test_screen.dart         Hardware test UI (reachable from Home)
  features/remotes/
    domain/
      device_category.dart                   Categories, icons, one accent per category
      remote_action_spec.dart                Action metadata (label, icon, repeatability)
      code_set.dart                          Brand/model code set with action -> signal map
      code_catalog.dart                      Offline catalog; brand lists derived from codes
      saved_remote.dart                      Saved remote model (incl. custom buttons)
      custom_remote.dart                     Custom button + JSON helpers
      remote_template.dart                   Data templates/layouts for all device types
      room_presets.dart                      Suggested room names
      tv_remote_template.dart                Data-only TV action/layout definition
    data/
      asset_code_catalog_repository.dart     Loads manifest + Flipper .ir assets
      saved_remotes_repository.dart          Repository boundary + sample seed remotes
      sqlite_saved_remotes_repository.dart   SQLite production store
    application/
      code_catalog_providers.dart            Riverpod catalog provider
      saved_remotes_controller.dart          Save / favorite / delete state
      setup_controller.dart                  Wizard draft; Back keeps selections
      ir_transmitter.dart                    Sends IrSignal + hardware capability cache
    presentation/
      home/home_screen.dart                  Favorites, rooms, Add remote, Macros, Backup
      setup/category_screen.dart             Step 1 category grid
      setup/brand_screen.dart                Step 2 popular row, A-Z, search, custom entry
      setup/test_screen.dart                 Step 3 template-driven test flow
      remote_destination.dart                Chooses the remote screen by category
      tv/tv_remote_screen.dart               TV layout, slab, More sheet, save
      ac/ac_remote_screen.dart               AC LCD, temperature dial, full-state sends
      devices/generic_fixed_remote_screen.dart  Shared fixed-device physical remote
      devices/fixed_device_screens.dart      Thin per-type wrappers
      custom/custom_remote_screens.dart      Custom builder, import sheets, editor
      shared/remote_button.dart              Shared haptic/animated/repeatable button
      shared/glass.dart                      Glass panels/sheets + ambient backdrop
      shared/remote_settings_sheet.dart      Reduced-motion + flat-mode toggles
  features/macros/
    domain/macro.dart                        Macro + delayed step model
    data/macro_repository.dart               SQLite/in-memory repositories + controller
    application/macro_runner.dart            Action resolution + ordered runner
    presentation/macros_screen.dart          Macro list, run/stop, editor
  features/backup/
    backup_service.dart                      Versioned JSON export/parse
    presentation/backup_screen.dart          Clipboard export/restore UI
  assets/irdb/
    sample_catalog.json                      Pinned Flipper-IRDB manifest + AC profiles
    LICENSE-Flipper-IRDB.txt                 CC0 1.0 licence text
    tv/*.ir                                  22 verbatim TV source remotes
    devices/*.ir                             38 verbatim extra device source remotes
tool/
  build_sample_catalog.py                    Rebuilds the TV sample from pinned commit
  build_extra_catalog.py                     Rebuilds extra devices, lights and AC profiles
android/app/src/main/
  AndroidManifest.xml                        TRANSMIT_IR permission + optional IR feature
  kotlin/com/example/irvex/
    MainActivity.kt                          Registers the MethodChannel
    ir/IrMethodChannel.kt                    ConsumerIrManager wrapper
test/
  helpers/fake_ir_bridge.dart
  helpers/ir_engine_test_helpers.dart
  core/ir/method_channel_ir_bridge_test.dart
  core/ir/encoders/*_test.dart               Exact timing + field tests per protocol
  core/ir/importers/*_test.dart              Flipper .ir + Pronto Hex tests
  core/database/app_database_test.dart       SQLite schema, seeding, round-trips
  features/ir_test/ir_test_controller_test.dart
  features/ir_test/ir_test_screen_test.dart
  features/remotes/catalog_test.dart
  features/remotes/controllers_test.dart
  features/remotes/remote_button_test.dart
  features/remotes/remote_visuals_test.dart
  features/remotes/tv_remote_screen_test.dart
  features/remotes/home_flow_test.dart
  features/remotes/phase456_test.dart         AC, fixed devices, custom, macros, backup UI
  features/macros/macro_runner_test.dart
  features/backup/backup_service_test.dart
docs/
  phase-4-6.md
  phase-3-sample-flow.md
  ir-engine.md
  device-remotes-architecture.md
THIRD_PARTY_NOTICES.md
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
flutter test test/core/ir
flutter test test/core/ir/encoders
flutter test test/core/ir/importers
flutter test test/features/remotes
flutter devices
flutter run -d <android-device-id>
flutter build apk --debug
```

The debug APK is written to `build/app/outputs/flutter-apk/app-debug.apk`.

## Verifying Phases 4–6

Full details, catalog tables and limitations are in
[`docs/phase-4-6.md`](docs/phase-4-6.md).

1. Run `flutter analyze` (zero issues) and `flutter test` (173 tests), then
   `flutter build apk --debug`.
2. Launch the app on the phone. Home opens in dark mode with three seeded
   sample remotes grouped under Living Room, Bedroom and Kitchen; the Samsung
   remote is in Favorites.
3. **TV flow:** Add remote → TV → Samsung. Tap **Power**, answer **Yes**, test
   **Volume +**, answer **Yes**. The redesigned TV remote opens with the Save
   sheet. Save and reopen from Home; try More, hold-to-repeat, the tune icon
   (reduced motion / flat mode) and the sun/moon theme toggle.
4. **Other fixed devices:** Add remote → Light / LED → Generic tests the
   44-key controller. Unsupported buttons are hidden with a note; colour keys
   send their mapped codes. Fan, Set-top Box, Projector, Speaker and DVD follow
   the same data-driven flow.
5. **AC:** Add remote → Air Conditioner → Midea (or Generic). Test **Power**
   then **Temp +**, confirm and open the AC remote. Change temperature, mode,
   fan, swing, sleep, turbo and timer; every control sends a complete Midea
   state frame. Save and reopen from Home.
6. **Custom remote:** Add remote → Other → Start blank remote. Add a button
   from Pronto Hex or raw timings, or import Flipper `.ir` text. Rename/delete
   in Arrange, send a button, then Save. Reopen from Home and edit; changes
   persist.
7. **Macros:** Home → Macros → Create macro. Add steps from saved fixed or
   custom remotes, set delays, save and Run. Air conditioners are listed as
   unavailable for macros.
8. **Backup:** Home → Backup → Create backup JSON → Copy; paste JSON back
   (or paste a backup with new IDs) and Restore. Existing items with different
   IDs are kept; matching IDs are replaced.
9. On a phone/emulator without an IR emitter, test, remote, custom and macro
   screens show **No IR emitter detected** and disable or refuse sending.

The hardware checks above are still pending on a real device. No physical
Android phone was available while implementing Phases 4–6.

## Verifying Phase 2

Phase 2 is a pure-Dart engine, so verification is on the host:

1. `flutter test test/core/ir/encoders` — NEC/extended NEC, Samsung32,
   SIRC-12/15/20, RC5/RC5X, RC6 mode 0, Kaseikyo/Panasonic and raw timing
   tests. Tests decode the generated microsecond patterns back into fields and
   check published timing vectors, carrier frequencies and frame periods.
2. `flutter test test/core/ir/importers` — Flipper `.ir` parsed/raw imports,
   error handling, Pronto Hex once/repeat parsing and conversion.
3. `flutter test` — full suite, including the Phase 1 bridge, controller and
   screen tests.
4. `flutter analyze` — zero issues.

There is no new screen in Phase 2. The engine will be wired into remote
screens in Phase 3.

## Verifying Phase 1 on a phone

1. Run `flutter run -d <android-device-id>` with the phone connected over USB
   (USB debugging enabled), or install the debug APK with `adb install -r`.
2. From **Home**, tap the **sensors** icon in the app bar to open
   **IR bridge test**.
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
