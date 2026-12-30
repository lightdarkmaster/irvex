# Device remotes architecture

This document folds the expanded device-remote requirements into the phased
build. It is a design contract for Phases 3–6.

> **Implementation status:** Phases 3–6 are implemented. The final code uses
> `DeviceCategory`, `RemoteTemplateRegistry`, `RemoteButton`,
> `GenericFixedRemoteScreen` plus thin per-type wrappers, SQLite persistence,
> the Midea AC profile, custom remotes, macros and backup. See
> `docs/phase-4-6.md` for what shipped and `docs/phase-3-sample-flow.md` for
> the historical review build. The names below are the original design
> contract and differ slightly from the final file names.

## Device types

| Device type | Template | Primary controls |
| --- | --- | --- |
| TV | `tv` | Power, input/source, volume, mute, channel, number pad, D-pad, OK, back, home, menu |
| Air conditioner | `airConditioner` | Power, temperature up/down, mode (cool/dry/fan/auto), fan speed, swing, timer, sleep, turbo, plus an on-screen state summary |
| Light bulb / LED strip | `light` | On, off, brightness up/down, color buttons, white, effects (flash/strobe/fade/smooth); 24-key and 44-key layout variants |
| Electric fan | `fan` | Power, speed, oscillate, timer, wind mode |
| Set-top box | `setTopBox` | Power, guide, info, channel, number pad, D-pad, color keys, record |
| Projector | `projector` | Power on/off, source, menu, D-pad, keystone, zoom, freeze, blank screen |
| Speaker / soundbar | `speaker` | Power, volume, mute, input, bass, treble, play/pause, previous, next |
| DVD player | `dvdPlayer` | Power, eject, play, pause, stop, rewind, forward, menu |
| Custom | `custom` | Blank grid for any other IR device |

The light type is added to the original list. The 24-key and 44-key templates
will follow documented controller layouts; no button-to-code mapping will be
invented. Codes and their source will be recorded per code set so any button
without a verified code can be hidden or disabled.

## Layers

```text
lib/
  core/ir/                         Phase 1 bridge; Phase 2 encoders and importers
  core/database/                   Drift/SQLite database and migrations
  features/
    remotes/
      domain/
        device_type.dart           DeviceType ids, labels, icons
        ir_command.dart            Fixed signal or state-dependent command
        button_spec.dart           Action id, label, icon, repeat policy, missing-code policy
        remote_layout.dart         Data-only sections and grid placements
        remote_template.dart       DeviceType + layout + behavior + code-set requirements
        resolved_remote.dart       SavedRemote + code set -> per-button availability
      data/
        remote_templates/          tv.dart, air_conditioner.dart, light_24_key.dart, ...
        remote_repository.dart
      application/
        remote_controller.dart     Resolves actions, sends IR, repeats, handles haptics
        home_controller.dart       Saved remotes grouped by room
        setup_wizard_controller.dart
      presentation/
        shared/remote_button.dart  The one pressable button component
        shared/remote_canvas.dart  Renders data-defined layout sections
        home/home_screen.dart
        setup/setup_wizard_screen.dart
        tv/tv_remote_screen.dart
        air_conditioner/air_conditioner_remote_screen.dart
        light/light_remote_screen.dart
        fan/fan_remote_screen.dart
        set_top_box/set_top_box_remote_screen.dart
        projector/projector_remote_screen.dart
        speaker/speaker_remote_screen.dart
        dvd/dvd_remote_screen.dart
        custom/custom_remote_screen.dart
```

## Data-driven layouts

A layout is plain data: sections containing button placements, optionally in a
grid. A button placement names an action (`tv.power`, `ac.tempUp`,
`light.effectStrobe`) and may override label, icon, size, or style.

- **Screens are thin.** Each device type has its own screen widget for its
  type-specific chrome (for example the AC state panel or the light layout
  switcher), but buttons and placement come from its template data.
- **One button component.** `RemoteButton` owns press feedback, haptics,
  press-and-hold repeat, disabled styling, and accessibility labels.
- **Availability is computed, not hard-coded.** For each action the resolved
  remote checks the selected code set and, for AC, the current state. A button
  with no code is hidden by default. Where layout context helps users, the
  template can choose disabled-with-explanation instead.
- **State-dependent commands.** Fixed devices map an action to one IR signal.
  AC actions map the complete setting state to a brand encoder; the AC screen
  always sends the full state, not just the changed field, when the brand
  requires it.
- **Adding a type** means adding a `DeviceType`, template data, and (only if
  the chrome is different) a thin screen. The home, setup, storage, and button
  layers do not change.

## Home and setup flow

- Home shows saved remotes as cards grouped under room headings, with an
  **Add remote** button and an empty state when nothing is saved.
- Add remote: **device type → brand → test code sets one by one → "Did it
  respond?" → save**.
- Saving records type, brand, model/code-set id, layout variant (for lights),
  optional room, and favorite flag. The setup wizard never saves a code set
  that failed testing unless the user explicitly chooses to save it as
  untested; the default path saves the working code set.
- Home data comes from the local database; the whole flow is offline.

## Suggested local database tables

| Table | Purpose |
| --- | --- |
| `rooms` | Room name, sort order |
| `remotes` | Name, device type, room id, brand, model, code-set id, layout variant, favorite flag, custom layout JSON |
| `macros` | Name, room id, ordered steps |
| `macro_steps` | Remote/action, delay before or after |
| `settings` | App preferences |

Seeded code sets live in versioned asset JSON generated from a cited open IR
database. User imports are stored separately from seeded data so a database
update never overwrites custom buttons or user remotes.

## Phase mapping

| Phase | Scope affected by these requirements |
| --- | --- |
| 2 | Protocol encoders and tests; no UI changes |
| 3 | Remote layout/template engine, shared `RemoteButton`, database foundation, home grouped by room, add-remote wizard, TV screen, press-and-hold, haptics, missing-code hiding/disabling, favorites flag |
| 4 | Code database import, Flipper `.ir` and Pronto importers, remaining fixed-state templates: light 24/44-key, fan, set-top box, projector, speaker, DVD, custom blank grid |
| 5 | AC screen with on-screen state, brand-specific full-state encoding, availability rules for unsupported fields, timer/sleep/turbo |
| 6 | Custom remote builder (add/rename/arrange buttons on the shared layout model), macros with delays, favorites UI, JSON import/export |

## Decisions to confirm while building

- Which exact 24-key and 44-key light controller layouts to support, based on
  documented layouts from the chosen open code database.
- Which database(s) to use for each brand and their license terms; source and
  license text will be shipped with the seeded data.
- AC brand and model, which must come from the user before Phase 5.
