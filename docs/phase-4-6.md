# Phases 4–6 — multi-device catalog, AC, custom remotes, macros and backup

This document describes the build after the original Phase 3 review. The user
authorised continuing through Phases 4, 5 and 6 without waiting for approval, so
the Phase 3 review document (`phase-3-sample-flow.md`) is now historical.

## What ships now

| Area | Status |
| --- | --- |
| Code catalog | 62 local code sets: 60 from pinned Flipper-IRDB `.ir` files + 2 full-state Midea AC profiles. No generated device codes. |
| Device types | TV, Air Conditioner, Light / LED (24-key and 44-key layouts), Fan, Set-top Box, Projector, Speaker / Soundbar, DVD, Other (custom). |
| Persistence | SQLite (`sqflite`) for saved remotes and macros; custom buttons are stored as JSON in the remote row. First launch seeds the three original sample TV remotes. |
| Setup flow | Category → Brand → Test → Remote → Save works for every category with catalog codes; Other goes straight to the custom remote builder. The test step uses real template actions (for example `Power`, `Power on`, `On`) and full-state frames for AC. |
| AC | `AcRemoteScreen`: glossy LCD state panel, rotating temperature dial with 17–30 °C range plus accessible −/+ buttons, power, mode (Cool/Dry/Fan/Auto), fan speed (Auto/Low/Medium/High), swing, sleep, turbo and cycling off-timer. Every tap sends the complete state. |
| Fixed devices | Shared `GenericFixedRemoteScreen` (physical slab, LED blink, glass chrome) with thin per-type wrappers and data-defined sections. Buttons without a code are hidden with a “Not in this code set” note. Colours on light remotes use their emitting colour. |
| Custom remotes | Blank-grid builder. Buttons come only from user-supplied Pronto Hex (`0000`), raw mark/space timings, or pasted Flipper `.ir` content. Rename, delete and reorder buttons in the arrange editor; changes persist immediately for saved remotes. |
| Macros | Create/edit/delete named macros, add ordered steps from fixed-action or custom remotes, set per-step delay before sending, reorder, run and stop. Every step is resolved before the first signal is sent. |
| Backup | JSON export/import of remotes, custom buttons and macros with the system clipboard. Restore merges by ID (matching IDs are replaced, other existing items are kept). Versioned payload with friendly validation errors. |
| Visual redesign | Glass app bars/panels/sheets, ambient backdrop, `TvRemoteSlab` body shader, metallic D-pad and rocker, rewritten spring `RemoteButton`, Hero card-to-remote emblem, tilt reflections, LED blink, reduced-motion and flat low-power settings in a shared settings sheet. |

## Local code catalog

All bundled `.ir` files are copied verbatim from Flipper-IRDB at commit
`677dcea60a8bcfb4071062bbb6bf518768505628` (CC0 1.0 Universal). The Flipper
README caveat (commits before `2319685f2cbf0cd3f809609622cade14d24fb819` are not
covered) is recorded in the manifest and `THIRD_PARTY_NOTICES.md`. Files in the
pinned commit are after that cutoff.

| Category | Code sets | Brands |
| --- | ---: | --- |
| TV | 22 | Hisense, Insignia, LG, Panasonic, Philips, Samsung, Sharp, Sony, TCL, Toshiba, Vizio |
| Light / LED | 8 | AIRUEEK Sonic LED Lamp, AuraLED, EAMBRITE, Generic, Lethe, Sylvania, Tween lights, Tzumi |
| Fan | 6 | Atomberg, Bionaire, Bush, Dyson, Honeywell, Lasko |
| Set-top Box | 6 | Arcadyan, Eurolan, Formuler, Lenson, Thomson, Tilview |
| Projector | 6 | BenQ, Epson, NEC, Sony, ViewSonic, Vivitek |
| Speaker / Soundbar | 6 | Creative, Harman Kardon, JBL, LG, Samsung, Vizio |
| DVD | 6 | LG, Magnavox, Oppo, Panasonic, Sony, Toshiba |
| Air Conditioner | 2 profiles | Midea, Generic (Midea-compatible) |

- The curated 24-key layout is `LED_Lighting/Lethe/Lethe_RGB_LED_full.ir` and
  the 44-key layout is `LED_Lighting/Unknown/44_Button_Generic_LED.ir`. The
  44-key set uses the colour grid; the 24-key set uses a wrap layout. Missing
  actions are hidden on the screen.
- Every manifest entry records its Flipper source path and source URL; the
  catalog loader resolves mapped actions from the raw files at load time.
- `tool/build_extra_catalog.py` regenerates the 38 extra device `.ir` files,
  the two curated light entries and the AC profiles (network needed only when
  regenerating; the app is fully offline).

### Air-conditioner protocol

The provisional AC profile is the public **Midea 48-bit** protocol because no
AC brand/model was supplied. It is exposed under brands `Midea` and `Generic`
(Midea-compatible). The encoder is a clean-room implementation from publicly
documented frame fields and the `ir_Midea.h` protocol notes / issue #1342 in
IRremoteESP8266. No GPL source code was copied. The AC profiles are not Flipper
`.ir` files and are marked with their reference URL in the manifest.

Each command encodes the full state:

```text
B5 = 0xA1
B4 = mode | (fan << 3) | (sleep << 6) | (power << 7)
B3 = ((temperatureC - 17) & 0x1F) | 0x40
B2 = 0x7F (no timer) or 1 | ((timerHours * 2) << 1)
B1 = 0xFF
B0 = checksum
```

The payload frame is sent with its inverted copy. Swing and turbo changes
append Midea's documented toggle frames (`A2 01 FF FF FF 7C` and
`A2 09 FF FF FF 74`). Checksum verification is covered against real capture
bytes in `test/core/ir/encoders/midea_ac_encoder_test.dart`.

## Persistence

`lib/core/database/app_database.dart` opens `irvex.db` with two tables:

- `remotes` — id, name, category id, brand, model, code-set id, room, favorite
  flag, `custom_buttons_json`, `updated_at`. The three original sample remotes
  are inserted in `onCreate`.
- `macros` — id, name, `steps_json`, `updated_at`.

Repositories are `SqliteSavedRemotesRepository` and `SqliteMacroRepository`.
In-memory implementations remain for tests and previews. Host SQLite tests use
`sqflite_common_ffi`; on Windows the test opens the system `winsqlite3.dll`
because application-control policies can block hook-built DLLs.

## Screens and navigation

- **Home** — Add remote, Macros and Backup buttons; Favorites; room groups;
  dispatch by category to TV, AC, light, fan, set-top, projector, speaker, DVD
  or the custom remote screen.
- **Setup** — Category counts and brand lists come from the catalog. Custom
  category opens the blank-grid builder. Brand → **My brand isn't listed** has
  a working custom-remote path; the universal-code search is not included.
- **AC remote** — `lib/features/remotes/presentation/ac/ac_remote_screen.dart`.
  Shows the full state, validates emitter availability, sends on every control,
  and offers the Save sheet at the end of setup. The tested AC state carries
  into the remote.
- **Fixed devices** — `fixed_device_screens.dart` provides
  `FanRemoteScreen`, `LightRemoteScreen`, `SetTopBoxRemoteScreen`,
  `ProjectorRemoteScreen`, `SpeakerRemoteScreen`, and `DvdRemoteScreen`;
  all render `GenericFixedRemoteScreen` with data from
  `RemoteTemplateRegistry`.
- **Custom** — `custom_remote_screens.dart`: `CustomRemoteScreen`,
  `CustomButtonSheet`, `FlipperImportSheet`, `CustomRemoteEditorScreen`.
- **Macros** — `lib/features/macros/presentation/macros_screen.dart` and
  `lib/features/macros/application/macro_runner.dart`. Macros run saved
  fixed-action remotes and custom buttons; air conditioners are excluded
  because their commands always send full state.
- **Backup** — `lib/features/backup/backup_service.dart` and
  `presentation/backup_screen.dart`.

## Verification

Host verification (no phone required):

```powershell
flutter analyze
flutter test
flutter test test/features/remotes/phase456_test.dart
flutter build apk --debug
```

The full suite currently runs 173 tests: the Phase 1 bridge/controller/screen
tests, all Phase 2 encoder/importer vectors, catalog provenance and signal
validation, SQLite round-trips, controller tests, the shared button and TV
remote redesign tests, and Phase 4–6 widget tests covering:

- AC setup → full-state sends → save → reopen from Home.
- 44-key light setup, hidden unsupported controls, real colour signal send,
  and a 320 dp no-overflow check.
- Custom builder validation, Pronto/raw/Flipper-import buttons, rename/delete,
  signal send, save and reopen.
- Macro editor create/run/edit/delete and missing-emitter handling.
- Macro runner ordering, delays, pre-validation, cancellation and error
  wrapping; backup round-trip/validation and screen export/copy/paste/merge.

## Known limits and hardware checks

- **No physical Android device has been connected in this environment.** All
  real IR transmission still needs verification on the user's phone; tests use
  `FakeIrBridge` and verify encoded patterns only.
- **AC brand/model is still unknown.** Only the Midea profile is implemented.
  Other AC brands need their own protocol encoders and profiles.
- **AC state is not persisted** between remote openings; the remote always
  starts from its initial state. AC steps are not supported in macros yet.
- **Catalog is curated, not the whole of Flipper-IRDB.** Flipper protocols
  outside the Phase 2 support list (for example RCA, NEC42, Pioneer) are not
  imported. Some brands/code sets have fewer buttons, which exercises the
  hide-without-code rule rather than inventing codes.
- **No universal-code search** is offered; the “Try generic codes” sheet entry
  explains that and points to custom remotes.
- **Backup uses JSON text and the clipboard**, not file pickers or cloud sync.
- **Custom remotes** accept raw `0000` Pronto Hex, raw timings and pasted
  Flipper `.ir` text; external file picking is not wired up.
- Redesign motion extras (tilt, shader) are skipped or gracefully disabled in
  flat low-power mode and in environments without motion sensors. Reduced
  motion and flat mode are available from the tune icon on remote screens.
