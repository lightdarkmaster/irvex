# IRVEX design tokens — v1 (Home slice)

Scope of this pass: **design tokens + the Home screen only**. Other screens keep
their existing layouts and flows; they inherit the new theme, type family and
shared category emblem so nothing breaks, and will be polished screen by screen
after the Home direction is signed off. App icon and splash screen are queued
for the next pass.

Code: `lib/app/theme/design_tokens.dart`, `lib/app/theme/app_theme.dart`.

## Look

- **Canvas:** deep charcoal (`#0B0C0F`, deepest `#08090B`) with a very subtle
  backdrop: an Ember bloom top-right (17% alpha dark / 11% light) and a cool
  slate bloom low-left (18% dark / 12% light). No purple-blue gradient.
- **One main accent:** Ember `#FF7A45` (pressed `#E96531`, on-accent `#1A0D07`).
  Used for the primary action, active dock item, favorite star and small
  section markers only.
- **Category tints:** muted, used only for a 8 pt dot, card tint bloom (≤20%
  alpha) and icon glow. They never fill buttons or screens.

| Category | Tint |
| --- | --- |
| TV | `#D98A6B` terracotta |
| Air conditioner | `#7DAFC2` dusty glacier |
| Light / LED | `#D6B45E` muted amber |
| Fan | `#86B39B` sage |
| Set-top box | `#A69BBF` muted mauve |
| Projector | `#7F9FC4` slate blue |
| Speaker / soundbar | `#C991A6` dusty rose |
| DVD | `#C98474` rust |
| Other / custom | `#9AA1AC` stone |

### Light theme

Warm paper canvas `#F4F1EB` / `#EDE8DF`, surfaces `#FBF9F5` / `#FFFFFF`,
text `#17191D` / `#5F646D` / `#8A8E96`, borders `#E2DCD2` / `#CEC7BA`.
Same Ember accent. Dark remains the default.

## Glass rules

Glass is limited to **navigation bars, bottom sheets and device cards** (plus
the floating dock, which is navigation).

| Token | Dark | Light |
| --- | --- | --- |
| Fill | `#11141A` at 64% | white at 72% |
| Border | white at 10%, 0.9 px | white at 86%, 0.9 px |
| Top highlight | white at 5% | white at 30% |
| Blur | 24 px (one clipped `BackdropFilter`) | 24 px |
| Shadow | black 34%, blur 24, y 12 | black 8%, blur 24, y 12 |

Flat low-power mode replaces glass with an opaque charcoal/white surface and
removes blur, shadows and the backdrop blooms. Reduced-motion mode disables the
200 ms press scale.

## Type — Plus Jakarta Sans

One family, four sizes per screen. Weight, colour and tracking carry hierarchy.

| Token | Size / line | Weight | Use on Home |
| --- | --- | --- | --- |
| `display` | 32 / 36, −0.8 tracking | 800 | Large collapsing title “Remotes” (scales down to `title` when collapsed) |
| `title` | 20 / 26, −0.3 tracking | 700 | Section titles, large favorite card name, Add a remote label |
| `body` | 14 / 20 | 500 / 700 | Compact card names, empty-state copy, body text |
| `label` | 12 / 16 | 600 / 700 | Counts, room/meta lines, chips, dock labels, brand overline |

Source: Plus Jakarta Sans (Tokotype), SIL Open Font License 1.1, pinned
`18d1cd2f7ea10481919d2f05c1f7064b7307fc26`. Bundled weights: Regular 400,
Medium 500, SemiBold 600, Bold 700, ExtraBold 800 in `assets/fonts/`.

## Spacing — strict 8 pt grid

`s8 = 8`, `s16 = 16`, `s24 = 24`, `s32 = 32`, `s40 = 40`, `s48 = 48`,
`s64 = 64`.

- Screen horizontal padding: 16.
- Card padding: 16. Section header → content: 8. Between cards: 16.
  Between sections: 24. Add tile → first section: 24.
- Touch targets: 48 minimum. Dock height 64, bottom offset 16, content bottom
  inset 128.

## Radii & component sizes

- Radii: `sm = 12` (small marks), `md = 20` (buttons, chips, dock item),
  `lg = 28` (cards, Add tile, dock), `pill = 999`.
- Home sizes: collapsed toolbar 56, expanded nav 152, Add tile 88, large
  favorite card 168, compact room row 80, compact 2-column tile 128, hero 3D
  artwork 72, compact artwork 48 / 40, empty artwork 112.

## Motion — restrained 200–350 ms

| Token | Value |
| --- | --- |
| `fast` | 200 ms (press scale, favorite state, dock active pill) |
| `medium` | 280 ms (scroll-to-top) |
| `page` / `pageReverse` | 320 ms / 260 ms |
| `emphasized` curve | `Curves.easeOutCubic` |

Press feedback scales to 0.985 (icon buttons 0.94/0.90), disabled under reduced
motion. Collapsing title is scroll-driven (no looping animation).

## Home composition

- **Collapsing glass nav bar:** pinned; expanded shows brand overline
  “IRVEX”, count subtitle and 32 pt “Remotes”; scrolls into a 20 pt toolbar
  title. One title node travels between the two states.
- **Bento grid:** full-width Ember “Add a remote” tile; large 168 pt glass
  favorite cards (72 pt 3D artwork, room label, name, brand/model, tint bloom);
  each room shows a compact 80 pt glass row when it has one remote, or compact
  2-column 128 pt glass tiles when it has more. Favorites duplicate into their
  room, as before.
- **Floating glass dock:** Home (active), Macros, Backup, IR test. Keys
  `open-macros`, `open-backup`, `open-ir-test` preserved.
- **Empty state:** same Add tile, centered 112 pt 3D artwork, “No remotes yet”,
  one-line instruction.
- All flows and keys are unchanged (`add-remote-button`, `theme-mode-toggle`,
  `remote-card-*`, `favorite-button-*`, `home-empty-state`, unique Hero tags).

Previews: `docs/previews/home-dark.png`, `docs/previews/home-empty-dark.png`,
`docs/previews/home-light.png` (360 × 812 logical, Plus Jakarta Sans loaded).

## 3D icon set — Microsoft Fluent Emoji 3D

- Source: `microsoft/fluentui-emoji`, pinned commit
  `1ffb34c752ecf5d402f04cfb4b392c77f57c54bc`.
- License: MIT (`assets/icons/3d/LICENSE-Fluent-Emoji.txt`).
- Optimized local assets: 192 px WebP (quality 90, 5–13 KB each) in
  `assets/icons/3d/`. `tool/fetch_design_assets.md` records the mapping.
- 3dicons.co (CC0) was reviewed first but its open-source library has only
  generic icons and no TV, AC, fan, projector, DVD, speaker or set-top box
  glyphs, so it cannot cover the category set consistently.

| Slot | Fluent Emoji 3D source | Fit |
| --- | --- | --- |
| TV | `Television` | Exact concept |
| Light / LED | `Light bulb` | Exact concept |
| Projector | `Film projector` | Exact concept |
| Speaker / soundbar | `Speaker high volume` | Exact concept |
| DVD | `Dvd` | Exact concept |
| Air conditioner | `Snowflake` | **Exact AC emoji missing — symbolic same-set stand-in** |
| Fan | `Cyclone` | **Exact electric-fan emoji missing — symbolic same-set stand-in** |
| Set-top box | `Satellite antenna` | **Exact set-top-box emoji missing — symbolic same-set stand-in** |
| Other / custom | `Control knobs` | **Exact handheld-remote emoji missing — symbolic same-set stand-in** |
| Empty state | `Control knobs` | **Exact handheld-remote emoji missing — symbolic same-set stand-in** |

No icon from a different style (Material, emoji font, etc.) is mixed in. The
missing exact glyphs are flagged here for a decision: approve the same-set
symbolic picks, or supply custom 3D icons for those five slots.

## Line icons — Lucide

- Source: `lucide-icons/lucide`, pinned commit
  `2be8263e72a5ec3b8ca07b4b64ed5385a5a545b5`.
- License: ISC (`assets/icons/lucide/LICENSE-Lucide.txt`).
- Bundled for Home: `plus`, `arrow-up-right`, `sun`, `moon`, `star`,
  `star-filled` (Lucide star geometry with a fill variant for active
  favorites), `house`, `workflow`, `database-backup`, `radio-tower`.
- Rendered with `flutter_svg` and tinted with token colours. The same Lucide
  set will replace line icons on remote buttons in the screen-by-screen pass.

## Licence files

- `assets/fonts/OFL-PlusJakartaSans.txt`
- `assets/icons/3d/LICENSE-Fluent-Emoji.txt`
- `assets/icons/lucide/LICENSE-Lucide.txt`
- `assets/irdb/LICENSE-Flipper-IRDB.txt` (unchanged)
- Summary: `THIRD_PARTY_NOTICES.md`
