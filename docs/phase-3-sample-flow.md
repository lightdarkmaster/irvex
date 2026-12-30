# Phase 3 sample flow — review build (historical)

> **Historical document.** The Phase 3 review build was followed by Phases
> 4–6: SQLite persistence, multi-device catalog, AC, custom remotes, macros,
> backup and the visual redesign are implemented. See
> [`phase-4-6.md`](phase-4-6.md) for the current app. The screen descriptions
> and sample TV catalog below remain useful as background for the original
> flow and the TV sample set.

This build was for approval of the Home → Category → Brand → Test → TV Remote
flow before the full database, persistence and other device types were added.

## What is clickable now

| Screen | What works |
| --- | --- |
| **Home** | Large **Add remote** button; saved remote cards grouped by room; a **Favorites** section; star toggles; tap a card to open its TV remote immediately; sun/moon theme toggle; sensors icon opens the Phase 1 hardware test. |
| **Choose category** | Grid of all 9 categories with one accent colour each and live counts from the local code database. Only TV has sample codes; other categories lead to a friendly empty state and never show fake brands. |
| **Choose brand** | Search bar, **Popular** row, A–Z list and **My brand isn't listed** sheet. Every brand is derived from code sets, so no brand appears without codes. Search misses show a clear no-results state with Clear search. |
| **Test** | One large Power button, "Code set X of Y" progress, Big Yes / No · Try next buttons after sending. Yes moves to one confirmation button (Volume + where available); No advances to the next code set; running out shows a friendly exhausted state with Start over. |
| **TV Remote** | Data-defined TV layout: Power, Source, Mute, Volume, Channel, D-pad + OK, Back, Home and More. More opens a bottom sheet with Menu and the number pad. Controls without a code for the selected code set are hidden, with a note listing what is missing. |
| **Save sheet** | Offered automatically after a successful test (step 4 of 4), and available again from the Save remote bar. Name, preset/custom room, favorite toggle. Saving returns Home and shows the card. Saved cards can be reopened; edit name/room and favorite from the remote app bar. |

### Design/UX details

- Dark-first Material 3 theme; light theme via the Home app-bar toggle.
- Category accent colours: TV `#FF7A45`, Air Conditioner `#38BDF8`,
  Light/LED `#FACC15`, Fan `#34D399`, Set-top Box `#A78BFA`, Projector
  `#60A5FA`, Speaker `#F472B6`, DVD `#F87171`, Other `#94A3B8`.
- Shared `RemoteButton` for every remote control: 48 dp minimum target, haptic
  feedback, press-down scale/colour animation, press-and-hold repeat for
  Volume, Channel and D-pad, busy spinner, and screen-reader labels/hints.
- Remote buttons stay within thumb reach in a centred pad; less-used Menu and
  number pad live in a bottom sheet.
- The remote header shows an animated **IR sending** pill while a signal is in
  flight. Send failures show an inline error and a SnackBar.
- Friendly loading, error-with-Retry, empty, no-results and no-IR-emitter
  states are implemented.
- Back from Brand keeps the category; Back from Test keeps the brand and
  code-set index. The step indicator is shown on steps 1–4.

## Sample code database

- 11 TV brands, 22 code sets, 450 mapped actions total (from
  `assets/irdb/sample_catalog.json`).
- Source: Flipper-IRDB, pinned at commit
  `677dcea60a8bcfb4071062bbb6bf518768505628`.
- Licence: CC0 1.0 Universal. See `THIRD_PARTY_NOTICES.md` and
  `assets/irdb/LICENSE-Flipper-IRDB.txt`.
- Raw `.ir` files are bundled verbatim and parsed at load time by the Phase 2
  `FlipperIrImporter`; the manifest maps Flipper button names to app action
  IDs. No IR code is invented or generated for the catalog.
- Brand list (derived from the code sets): Hisense, Insignia, LG, Panasonic,
  Philips, Samsung, Sharp, Sony, TCL, Toshiba, Vizio.
- Popular row: Samsung, LG, Sony, Panasonic, Philips, Hisense.

| Brand | Code sets (source remote models) |
| --- | --- |
| Samsung | BN59-01301A, AA59-00741A |
| LG | 24LJ4840, AKB74915305 |
| Sony | RM-YD028, RMF-TX500U |
| Panasonic | N2QAYB001109, TX-42AS650E |
| Philips | 50PUT6103/79, 48OLED806 |
| Hisense | 32A4HAU, 55U6K |
| TCL | 50S423, Roku TV |
| Toshiba | CT-32F2, CT-90325 |
| Sharp | Aquos 32BG3E, LC-42LB261U (raw-timing capture) |
| Vizio | V705-G1, XRT136 |
| Insignia | NS-40D510NA17, Insignia TV |

Some sets intentionally have fewer buttons (for example TCL 50S423 has no
channel, source, menu or digits; Sharp LC-42LB261U has only Power, Mute,
Volume and Channel). Those are real properties of the source remotes and
exercise the hide-without-code rule.

To regenerate the assets from the pinned commit (needs network; the app itself
is fully offline):

```powershell
python tool/build_sample_catalog.py
flutter pub get
```

## Known limits in this approval build

- **Session-only saved remotes:** `InMemorySavedRemotesRepository` starts with
  three sample cards (Living Room TV, Bedroom TV, Kitchen TV). Remotes you save
  or favorite persist while the app process is alive, but reset on a cold
  restart. SQLite persistence is planned for Phase 4 alongside the full code
  database import; the repository boundary is already in place.
- **Sample data covers TV only.** Air Conditioner, Light/LED, Fan, Set-top
  Box, Projector, Speaker, DVD and Other are present in the category grid and
  show a friendly empty state until Phase 4.
- **"Try generic codes"** and **"Build a custom remote"** in the not-listed
  sheet are visible and explain their phase; they show a SnackBar rather than
  opening a builder that does not exist yet.
- Phase 3 uses a curated sample rather than the full Flipper-IRDB. Flipper
  protocols outside Phase 2 support (RCA, NEC42, Pioneer) are not included in
  the sample. TCL's full-featured remotes in Flipper-IRDB use RCA, so the
  bundled TCL sets are the NECext Roku-style remotes with fewer buttons.
- No AC brand/model has been supplied yet, so Phase 5 is not started.

## Approval checklist

1. Home hierarchy, card density, Favorites duplication, and the large Add
   remote button.
2. Category grid labels/accent colours and the empty state for categories not
   in this sample.
3. Brand screen layout (Popular row, A–Z, search, not-listed sheet).
4. Test screen wording, Yes/No behaviour, and keeping selections on Back.
5. TV remote layout, More sheet, haptics, press animation, IR sending pill.
6. Save sheet fields and the Home result after saving.

Reply with approval or changes. After approval, Phase 4 will add SQLite
persistence, the full cited code database import, and the remaining fixed-state
device layouts.
