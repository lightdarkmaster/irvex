# IRVEX

**An offline, privacy-first universal infrared remote for Android phones with a built-in IR blaster.**

IRVEX turns a phone's consumer IR emitter into a complete remote hub for TVs, air
conditioners, lights, fans, set-top boxes, projectors, speakers, DVD players and
custom devices. It needs no account, no internet connection and no cloud service:
the device code catalog, protocol encoders and your saved remotes all live on the
phone. Signals are transmitted through Android's `ConsumerIrManager` via a small
native Kotlin bridge.

> **Hardware requirement:** a physical Android phone with a working IR emitter.
> Phones and emulators without one can still browse the app, build remotes and
> macros, and use backup — sending is disabled with a clear "No IR emitter
> detected" message.

---

## Table of contents

- [What IRVEX does](#what-irvex-does)
- [Features](#features)
- [Technology stack](#technology-stack)
- [Bundled device catalog](#bundled-device-catalog)
- [IR engine and protocols](#ir-engine-and-protocols)
- [Architecture](#architecture)
- [Project structure](#project-structure)
- [Native channel contract](#native-channel-contract)
- [Getting started](#getting-started)
- [Using the app](#using-the-app)
- [Design system](#design-system)
- [Performance and reliability](#performance-and-reliability)
- [Testing and verification](#testing-and-verification)
- [Known limitations](#known-limitations)
- [Documentation](#documentation)
- [Licence and attribution](#licence-and-attribution)

---

## What IRVEX does

| Concern | How IRVEX handles it |
| --- | --- |
| Sending IR | Pure-Dart encoders produce exact microsecond mark/space patterns; a Kotlin `MethodChannel` hands them to `ConsumerIrManager.transmit` at the protocol's carrier frequency. |
| Device codes | 1,456 offline code sets across 730 brands: Flipper-IRDB `.ir` files, probonopd/irdb CSV-derived code sets, plus 2 full-state Midea-compatible AC profiles. Existing 62 code sets are preserved; imported codes are marked untested until confirmed on a real device. No invented codes. |
| Setup | Guided Category → Brand → Test → Remote → Save flow that verifies real buttons against your hardware before saving. |
| Persistence | SQLite stores saved remotes, rooms, favorites, custom buttons, button layouts and macros on device. |
| Extensibility | Build custom remotes from Pronto Hex, captured raw timings or pasted Flipper `.ir` text; automate sequences with macros; move data with JSON backup. |
| Privacy | 100% offline. No telemetry, analytics, ads, accounts or network permissions. |

Development status: **Phases 1–6 complete**, with the visual redesign applied
across all screens. Host checks pass (`flutter analyze`: zero issues;
`flutter test`: 188 tests passing; debug APK builds successfully).
**Real-hardware IR verification is still pending** — see
[Known limitations](#known-limitations).

---

## Features

### Remote library and guided setup

- **Nine device categories:** TV, Air Conditioner, Light / LED, Fan, Set-top
  Box, Projector, Speaker / Soundbar, DVD and Other (custom).
- Category counts and brand lists are derived from the bundled catalog.
- **Brand screen** with a popular-brands row, A–Z list and live search, plus an
  alternate **"My brand isn't listed"** path into the custom remote builder.
- **Template-driven test step:** sends real actions from the selected code set
  (for example `Power`, `Power on`, `On`, and `Volume +` on TVs, or full-state
  frames on ACs), keeping your selections when navigating back.
- Only actions present in the selected code set are shown; unsupported buttons
  are hidden with a "Not in this code set" note instead of sending dummy codes.
- Curated layouts for the 24-key Lethe and 44-key Generic LED controllers.

### Dedicated remote experiences

- **TV remote:** shader-drawn metallic slab (`shaders/remote_body.frag`), D-pad,
  volume/channel rockers, source and number keys, hold-to-repeat on repeatable
  buttons, a **More** sheet for secondary actions, Hero transitions from Home,
  and haptic feedback on press.
- **Air-conditioner remote:** glossy LCD state display, rotating temperature
  dial (17–30 °C) with accessible −/+ buttons, power, mode (Cool / Dry / Fan /
  Auto), fan speed (Auto / Low / Medium / High), swing, sleep, turbo and
  cycling off-timer. Every control transmits a **complete Midea 48-bit state
  frame** so the unit and the app stay in sync.
- **Fixed-device remotes:** shared physical slab for lights, fans, set-top boxes,
  projectors, speakers and DVD players, driven by data templates. Colour keys on
  light remotes use their emitting colour.
- **Custom remotes:** blank-grid builder that accepts user-supplied raw `0000`
  Pronto Hex, raw mark/space microsecond timings, or pasted Flipper `.ir` text.
  Arrange, rename, reorder and delete buttons; save and reopen from Home with
  changes persisted.

### Home, organization and automation

- **Bento-style Home hub:** favorites, suggested room names, room groups,
  collapsing glass navigation bar and a floating glass dock (Home, Macros,
  Backup, IR test).
- **Favorites and rooms** let you pin frequently used remotes and group the rest.
- **Macros:** create, edit, delete, run and stop named sequences with ordered
  steps from saved fixed-action or custom remotes, configurable per-step delay,
  and full pre-validation before the first signal is transmitted. Air
  conditioners are excluded because they send complete state frames.
- **Backup and restore:** versioned JSON payload exported to / imported from the
  system clipboard (remotes, custom buttons and macros). Restore merges by ID —
  matching IDs are replaced, other existing items are kept — with friendly
  validation errors.
- **IR bridge test screen:** reports emitter availability, Android carrier
  frequency ranges and lets you send a diagnostic carrier burst at a chosen
  frequency (38 kHz / 56 kHz) to verify the hardware path.

### Design, motion and accessibility

- Dark-first **Material 3** with a token-driven deep charcoal canvas, one Ember
  accent (`#FF7A45`), muted per-category tints and a warm-paper light theme with
  a sun/moon toggle.
- Glass navigation bars, device cards and bottom sheets, subtle ambient blooms,
  bundled **Plus Jakarta Sans** type, **Microsoft Fluent Emoji 3D** category
  artwork and **Lucide** line icons.
- Spring-animated `RemoteButton`, tilt reflections via `sensors_plus`, LED blink
  and smooth page transitions.
- **Reduced-motion** and **flat low-power** settings (tune icon on remote
  screens): disable spring/tilt/moving reflections or all blur, shaders, glows
  and bevels while keeping IR transmission and haptics intact.
- Responsive layouts tested for narrow widths (320 dp) and enlarged text.

---

## Technology stack

| Layer | Technology | Details |
| --- | --- | --- |
| App framework | **Flutter**, **Dart ^3.14** (null safety) | Android target; other platform folders are Flutter template scaffolding. |
| UI | **Material 3**, custom design tokens | `lib/app/theme/design_tokens.dart`, `app_theme.dart`; dark and light schemes. |
| State management | **flutter_riverpod ^3.5.0** | Providers and `Notifier` controllers for catalog, remotes, setup, macros, settings and bridge. |
| Local database | **sqflite ^2.4.8** | On-device `irvex.db` with `remotes` and `macros` tables; `sqflite_common_ffi` for host tests. |
| Native IR bridge | **Kotlin**, `MethodChannel` (`dev.irvex/ir`) | Wraps Android `android.hardware.ConsumerIrManager`; `TRANSMIT_IR` permission, optional `consumerir` feature. |
| IR engine | Pure Dart, zero platform dependencies | Protocol encoders, Flipper `.ir` / Pronto Hex importers, Midea AC state encoder, validated `IrSignal`. |
| Sensors & motion | **sensors_plus ^7.1.1** | Device tilt for remote reflections; gracefully skipped when unavailable. |
| Graphics & assets | **flutter_svg ^2.6.0**, GLSL fragment shader, `BackdropFilter` | `shaders/remote_body.frag`, 3D WebP artwork, Lucide SVG glyphs, bundled TTF fonts. |
| Code data | Flipper-IRDB (CC0 1.0), probonopd/irdb (irdb licence), Midea 48-bit profile | Pinned open-database files + JSON manifest; startup reads a brand index and parses each brand's code files on demand. |
| Quality | **flutter_test**, **flutter_lints ^6.0.0** | 188 host tests including exact timing vectors, SQLite round-trips, widget flows, overflow and pattern-stability checks. |

---

## Bundled device catalog

The catalog combines two pinned open IR databases:

- [Flipper-IRDB](https://github.com/Lucaslhm/Flipper-IRDB) at commit
  `677dcea60a8bcfb4071062bbb6bf518768505628` (CC0 1.0 Universal): original
  60 curated remotes plus 1,203 additional `.ir` files copied verbatim.
- [probonopd/irdb](https://github.com/probonopd/irdb) at commit
  `3d8325f2e32d3a392220c02ebc1ada29fb03b3e6` (irdb licence; notice and
  obligations in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)): 191 code
  sets converted only for protocols with an exact documented field mapping.

`tool/import_open_irdb.py` is the repeatable importer. It validates every
entry against the Dart importer rules, maps button names onto logical actions,
canonicalises brand aliases, drops duplicates and invalid files, sorts code
sets most-complete-first per brand, marks imports `untested`, and regenerates
[`docs/brand-coverage.md`](docs/brand-coverage.md). Run it from the repo root
with `python tool/import_open_irdb.py` (or pass local `--flipper-dir` /
`--irdb-dir` checkouts). Pre-existing code sets are preserved unchanged.

| Category | Code sets | Brands |
| --- | ---: | ---: |
| TV | 373 | 130 |
| Air Conditioner | 149 | 94 |
| Light / LED | 138 | 113 |
| Fan | 143 | 81 |
| Set-top Box | 93 | 71 |
| Projector | 129 | 66 |
| Speaker / Soundbar | 321 | 128 |
| DVD | 110 | 47 |
| **Total** | **1,456** | **730** |

The startup index exposes brand names and code-set counts immediately; a
brand's `.ir` files are parsed only when that brand is opened or a saved remote
/ macro needs its code set. Full per-brand tables and the list of requested
brands with no usable codes are in
[`docs/brand-coverage.md`](docs/brand-coverage.md). The two Midea AC profiles
are protocol encoders rather than Flipper `.ir` files. Missing brands can be
imported by the user from Flipper `.ir` or Pronto Hex / raw timings in the
custom remote builder; user-supplied codes stay untested until confirmed.

---

## IR engine and protocols

Every encoder returns a validated, unmodifiable `IrSignal` containing a carrier
frequency in Hz, an `IrProtocol` tag and alternating **on/off durations in
microseconds** (even length, all positive, ending with an off/idle space) —
exactly the format required by `ConsumerIrManager.transmit`.

| Encoder | Carrier | Protocol / notes |
| --- | ---: | --- |
| `NecEncoder` | 38 kHz | NEC and extended NEC (`NECext` 16-bit command variant), repeat frames |
| `SamsungEncoder` | 38 kHz | Samsung32, 8/16-bit address with command inverse |
| `SircEncoder` | 40 kHz | Sony SIRC-12 / SIRC-15 / SIRC-20, default three frames |
| `Rc5Encoder` | 36 kHz | RC5 and 7-bit RC5X (Manchester coded) |
| `Rc6Encoder` | 36 kHz | RC6 mode 0 |
| `KaseikyoEncoder` | 37 kHz | Kaseikyo, Panasonic helpers and Flipper packing |
| `RawEncoder` | caller | Captured timings; normalizes odd-length captures with a trailing off gap |
| `MideaAcEncoder` | 38 kHz | Full 48-bit AC state + inverted copy; swing/turbo toggle frames |

Importers:

- **Flipper `.ir` v1** (`FlipperIrImporter`): `Filetype: IR signals file` and
  `IR library file`; parsed protocols above plus raw timings (`frequency`,
  `duty_cycle`, up to 1024 values). Unsupported protocols (RCA, NEC42, Pioneer,
  etc.) and malformed input fail with located `IrImportException` errors.
- **Pronto Hex** (`ProntoHexImporter`): raw modulated `0000` codes, both once
  and repeat sequences, with carrier derivation and word-indexed error messages.
- **AC state** (`AcState`, `AcProfile`, `MideaAcEncoder`): encodes the entire
  AC state — power, mode, fan, temperature, swing, sleep, turbo and timer —
  on every command, based on the public Midea 48-bit frame layout.

Timing tables, field layouts and protocol references are in
[`docs/ir-engine.md`](docs/ir-engine.md).

---

## Architecture

```text
                    ┌──────────────────────────────────────────────┐
                    │ Flutter UI (Riverpod providers / Notifiers)  │
                    │ Home · Setup · TV · AC · Fixed · Custom      │
                    │ Macros · Backup · IR test · Settings          │
                    └───────────────┬──────────────────────────────┘
                                    │
             ┌──────────────────────┼───────────────────────────┐
             ▼                      ▼                           ▼
   Code catalog (assets)   SQLite repositories          Controllers & runners
   On-demand IR catalog   remotes · macros             setup · macros · backup
   2 AC profiles                                                │
             └──────────────────────┬───────────────────────────┘
                                    ▼
              Pure-Dart IR engine: encoders / importers / IrSignal
                                    │
                                    ▼
                  IrBridge → MethodChannel "dev.irvex/ir"
                                    │
                                    ▼
              Kotlin IrMethodChannel (single serial worker)
                                    │
                                    ▼
                    Android ConsumerIrManager.transmit
```

Feature code follows a layered `domain / data / application / presentation`
layout, while `lib/core` holds the platform bridge, IR engine, database and
settings. Tests substitute `FakeIrBridge` and in-memory repositories so the
entire app can be verified on the host without an IR emitter.

---

## Project structure

```text
lib/
  main.dart                                  ProviderScope + app bootstrap
  app/
    app.dart                                 MaterialApp (light + dark themes)
    theme/
      design_tokens.dart                     Colours, spacing, radii, type, motion
      app_theme.dart                         Material 3 light + dark themes
      theme_mode_provider.dart               Dark-first theme toggle state
    widgets/                                 Backdrop, glass surface, 3D artwork,
                                             icon container, Lucide icon, pressable
  core/
    database/app_database.dart               SQLite schema, seed remotes, provider
    settings/ui_settings.dart                Reduced-motion + flat low-power settings
    motion/tilt_motion.dart                  Sensor-driven tilt
    rendering/remote_shader_provider.dart    GLSL remote body shader
    ir/
      ir_bridge.dart                         Bridge contract, models, errors
      method_channel_ir_bridge.dart          Dart side of the MethodChannel
      ir_bridge_provider.dart                Riverpod provider for the bridge
      frequency_format.dart                  kHz display formatting
      ir_protocol.dart                       IrProtocol enum
      ir_signal.dart                         Validated transmit-ready signal model
      ir_engine.dart                         Barrel export for the pure-Dart engine
      ac/                                    AC state model + brand profile registry
      encoders/                              NEC, Samsung32, SIRC, RC5, RC5X, RC6,
                                             Kaseikyo, RAW, Midea AC, waveform builder
      importers/                             Flipper .ir v1 + raw Pronto Hex parsers
  features/
    ir_test/                                 Diagnostic burst, controller, test UI
    remotes/
      domain/                                Categories, actions, code sets, catalog,
                                             saved/custom remote models, templates
      data/                                  Asset catalog loader + SQLite repositories
      application/                           Catalog, saved remotes, setup, transmitter
      presentation/
        home/home_screen.dart                Favorites, rooms, Add, Macros, Backup
        setup/                               Category, Brand, Test flow
        tv/                                  TV layout, slab, shader controls
        ac/ac_remote_screen.dart             AC LCD, temperature dial, full-state sends
        devices/                             Generic fixed slab + per-type wrappers
        custom/custom_remote_screens.dart    Builder, import sheets, arrange editor
        shared/                              Remote button, glass, press spring,
                                             hold-to-repeat, sheets, status views
    macros/                                  Macro model, repository, runner, UI
    backup/                                  Versioned JSON backup service + UI
assets/
  assets/irdb/                               sample_catalog.json, catalog assets, licences
  fonts/                                     Plus Jakarta Sans TTFs + OFL licence
  icons/3d/                                  Fluent Emoji 3D WebP + MIT licence
  icons/lucide/                              Lucide SVGs + ISC licence
shaders/remote_body.frag                     Fragment shader for the TV slab
android/app/src/main/
  AndroidManifest.xml                        TRANSMIT_IR permission + optional IR feature
  kotlin/com/example/irvex/
    MainActivity.kt                          Registers / disposes the MethodChannel
    ir/IrMethodChannel.kt                    ConsumerIrManager wrapper
tool/                                        Catalog rebuild scripts + asset provenance
test/                                        Engine, database, controller, widget,
                                             overflow and pattern-stability tests
docs/                                        Architecture, engine, phases, design tokens
THIRD_PARTY_NOTICES.md
```

---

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
`IrException` with a user-readable message, which `IrTransmitter` turns into
friendly inline errors on screens.

---

## Getting started

### Requirements

- Flutter SDK with Dart **^3.14** (see `pubspec.yaml`).
- Android SDK / JDK for building the APK.
- An **Android phone with a built-in IR blaster** for real transmission.
  `android.permission.TRANSMIT_IR` is declared as a normal permission;
  `android.hardware.consumerir` is optional so the app can install on phones
  without IR and explain why sending is unavailable.

### Install and build

```powershell
flutter pub get
flutter devices
flutter run -d <android-device-id>
flutter build apk --debug
```

The debug APK is written to `build/app/outputs/flutter-apk/app-debug.apk` and
can also be installed with `adb install -r <apk-path>`. USB debugging must be
enabled on the phone.

---

## Using the app

1. **Home** opens in dark mode with three seeded sample remotes grouped under
   Living Room, Bedroom and Kitchen (the Samsung TV is favorited). Toggle the
   theme with the sun/moon button, or use the floating dock for Macros, Backup
   and IR test.
2. **Add a remote** → choose a category and brand → test **Power** and a second
   action (for example **Volume +**) → answer **Yes** → save from the Save
   sheet. The remote appears on Home and can be favorited or assigned a room.
3. **TV / AC / fixed devices:** tap buttons to transmit; hold repeatable keys
   for repeated signals; use **More** on a TV for secondary actions; change AC
   temperature, mode, fan, swing, sleep, turbo and timer on the LCD remote;
   open the tune icon for reduced-motion and flat low-power modes.
4. **Other → Start blank remote:** add buttons from Pronto Hex, raw timings or
   pasted Flipper `.ir` text, arrange them, test and save. Reopen to edit.
5. **Macros:** create a named macro, add ordered steps from saved fixed or
   custom remotes, set per-step delays, then Run or Stop.
6. **Backup:** create a versioned JSON backup and copy it; later paste it back
   and Restore (matching IDs are replaced, other items are kept).
7. **IR test** (sensors icon / dock): verify emitter availability and carrier
   ranges, point the phone at a camera or IR receiver, and send a test burst at
   38 kHz or an unsupported frequency to check error handling.

---

## Design system

Defined in `lib/app/theme/design_tokens.dart` and documented with previews in
[`docs/design-tokens.md`](docs/design-tokens.md):

- **Canvas:** deep charcoal `#0B0C0F` (default) with subtle Ember and slate
  backdrop blooms; warm paper `#F4F1EB` in light mode. One Ember accent
  `#FF7A45`; muted per-category tints limited to small dots, halos and card
  blooms.
- **Glass:** navigation bars, device cards, floating dock and bottom sheets
  (24 px blur, translucent fill, subtle top highlight); replaced with opaque
  surfaces in flat low-power mode.
- **Type:** Plus Jakarta Sans (400/500/600/700/800) with four sizes per screen
  plus a strict 8 pt spacing grid and `sm=12 / md=20 / lg=28 / pill` radii.
- **Motion:** restrained 200–350 ms springs, press scale, scroll-driven
  collapsing Home title, Hero transitions, tilt and reflections — all
  configurable via reduced-motion / flat mode.
- **Artwork:** Microsoft Fluent Emoji 3D WebP category emblems (optimized
  192 px) and Lucide SVG line icons; adaptive Android launcher icon included.

---

## Performance and reliability

- **On-demand catalog parsing:** the startup manifest index exposes brands and
  counts without parsing imported `.ir` sources; a brand's code sets are parsed
  only when selected (and off-main-thread in release/profile builds via
  `Isolate.run`) so startup stays fast. The decoded manifest is cached per
  asset bundle so opening saved remotes does not re-decode the JSON index.
- **Bounded GPU work:** glass surfaces share a `BackdropGroup` layer with capped
  blur radii and repaint boundaries; remote buttons cache their painted face
  and animate with a GPU transform; the TV slab tilts via a cached transform
  instead of repainting the shader on every accelerometer sample. Tilt is
  sampled at the UI interval and the full-screen ambient backdrop stays static.
- **Snappy motion:** shared fast/medium/page timings are 140 / 200 / 240 ms,
  the press spring is stiffer, and reduced-motion/flat low-power modes still
  make every transition instant.
- **Serial native transmit worker:** `ConsumerIrManager.transmit` blocks for the
  full pattern duration. A single dedicated Kotlin thread keeps the UI
  responsive while preserving strict command order and timing.
- **Pattern stability guardrail:** `test/core/ir/ir_pattern_stability_test.dart`
  freezes an FNV-1a digest over every catalog signal and AC state encoding, so
  refactors cannot silently alter timing or carrier frequencies.
- **Defensive hardware probing:** emitter availability and carrier ranges are
  checked before transmitting, capability results are cached, and unsupported
  frequencies produce actionable messages listing supported ranges.
- **Validated inputs:** all `IrSignal` patterns, custom button timings, macro
  steps, backup JSON and catalog entries are validated with descriptive errors
  before anything is sent or persisted.

---

## Testing and verification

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

Host verification currently: **`flutter analyze` reports zero issues**,
**`flutter test` passes all 188 tests**, and `flutter build apk --debug`
succeeds. Test coverage includes native channel/controller/screen tests, exact
protocol encoder vectors, Flipper `.ir` and Pronto Hex importer cases, the
frozen IR pattern digest, SQLite schema/round-trips, catalog provenance,
controller logic, AC/fixed/custom/macro/backup widget flows, design tokens and
narrow-screen/enlarged-text overflow checks.

### Hardware verification checklist

The following still needs to be run on a physical phone with an IR emitter:

1. **IR test:** Home → IR test (sensors icon / dock) → confirm **Available**
   and carrier ranges; send 38 kHz toward another phone's camera to see the
   flicker; try 56 kHz to check unsupported-frequency handling.
2. **TV flow:** Add remote → TV → Samsung → Power → Yes → Volume + → Yes →
   save, reopen from Home, try More, hold-to-repeat, theme toggle and tune
   settings.
3. **Fixed devices:** Add remote → Light / LED → Generic → test the 44-key
   controller (and colour keys); repeat for Fan, Set-top Box, Projector,
   Speaker and DVD.
4. **AC:** Add remote → Air Conditioner → Midea or Generic → test Power and
   Temp + → change temperature, mode, fan, swing, sleep, turbo and timer;
   confirm a real Midea-compatible unit responds.
5. **Custom, macros and backup:** add a Pronto/raw/Flipper button, send it,
   save and reopen; create and run a macro; export and restore JSON.
6. **No-emitter behaviour:** on a phone/emulator without IR, confirm the
   "No IR emitter detected" banner and disabled/refused sending.

---

## Known limitations

- **No physical Android phone has been connected in this environment.** All
  real IR transmission is verified only by encoded-pattern unit tests using
  `FakeIrBridge`; the Phase 1 test signal is a diagnostic carrier burst, not a
  device command.
- **AC support is provisional.** Only the public Midea 48-bit protocol is
  implemented (exposed under `Midea` and `Generic`), because the target AC
  brand/model was not supplied. Other AC brands need their own profiles. AC
  state is not persisted between openings, and AC steps are unavailable in
  macros because each command sends full state.
- **Open databases, supported protocols only.** Flipper protocols outside the supported encoder
  list (for example RCA, NEC42, Pioneer) are not imported, and there is no
  universal-code search. Custom remotes accept pasted text rather than external
  file picking.
- **Backup uses JSON text and the clipboard**, not file pickers or cloud sync.
- Tilt and shader effects are skipped in flat low-power mode, reduced-motion
  mode and environments without motion sensors.
- Android is the supported platform; `ios/`, `web/`, `windows/`, `macos/` and
  `linux/` are unmodified Flutter scaffolding and do not have an IR emitter
  bridge.

---

## Documentation

- [`docs/design-tokens.md`](docs/design-tokens.md) — token system, glass rules,
  typography, motion, icon audit and Home previews
  (`docs/previews/home-dark.png`, `home-empty-dark.png`, `home-light.png`)
- [`docs/phase-4-6.md`](docs/phase-4-6.md) — catalog tables, AC protocol,
  persistence, feature checklist and known limits
- [`docs/ir-engine.md`](docs/ir-engine.md) — protocol timing tables, importer
  rules, Midea encoding and public references
- [`docs/device-remotes-architecture.md`](docs/device-remotes-architecture.md) —
  device list, data-driven layout contract and phase mapping
- [`docs/phase-3-sample-flow.md`](docs/phase-3-sample-flow.md) — historical
  Phase 3 review build
- [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) — third-party assets and
  protocol documentation attribution

---

## Licence and attribution

IRVEX is released under the **MIT License** ([`LICENSE`](LICENSE)).

Bundled third-party material retains its own licence, summarized in
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md):

- **Flipper-IRDB** code sets — CC0 1.0 Universal
- **probonopd/irdb** derived code sets — irdb custom licence (notice, prior issue
  notification and copy-availability terms in `THIRD_PARTY_NOTICES.md`)
- **Plus Jakarta Sans** — SIL Open Font License 1.1
- **Microsoft Fluent Emoji 3D** — MIT
- **Lucide** — ISC
- Protocol encoders were written clean-room from public documentation; no
  GPL-3.0 source from IRremoteESP8266 was copied.
