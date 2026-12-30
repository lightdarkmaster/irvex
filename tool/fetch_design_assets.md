# Design asset provenance

These sources are pinned for reproducibility. The app is offline; files are
committed locally and only need re-downloading when the set changes.

## Plus Jakarta Sans

- Repository: https://github.com/tokotype/PlusJakartaSans
- Commit: `18d1cd2f7ea10481919d2f05c1f7064b7307fc26`
- License: SIL Open Font License 1.1 (`assets/fonts/OFL-PlusJakartaSans.txt`)
- Files: `fonts/ttf/PlusJakartaSans-{Regular,Medium,SemiBold,Bold,ExtraBold}.ttf`

## Microsoft Fluent Emoji 3D

- Repository: https://github.com/microsoft/fluentui-emoji
- Commit: `1ffb34c752ecf5d402f04cfb4b392c77f57c54bc`
- License: MIT (`assets/icons/3d/LICENSE-Fluent-Emoji.txt`)

| Local asset | Source file under `assets/` |
| --- | --- |
| `tv.webp` | `Television/3D/television_3d.png` |
| `air_conditioner.webp` | `Snowflake/3D/snowflake_3d.png` (symbolic; exact AC emoji missing) |
| `light.webp` | `Light bulb/3D/light_bulb_3d.png` |
| `fan.webp` | `Cyclone/3D/cyclone_3d.png` (symbolic; exact electric-fan emoji missing) |
| `set_top_box.webp` | `Satellite antenna/3D/satellite_antenna_3d.png` (symbolic; exact set-top-box emoji missing) |
| `projector.webp` | `Film projector/3D/film_projector_3d.png` |
| `speaker.webp` | `Speaker high volume/3D/speaker_high_volume_3d.png` |
| `dvd.webp` | `Dvd/3D/dvd_3d.png` |
| `custom.webp` | `Control knobs/3D/control_knobs_3d.png` (symbolic; exact remote emoji missing) |
| `empty_remote.webp` | `Control knobs/3D/control_knobs_3d.png` (symbolic) |

Optimization: resized from the 256 px source PNG to 192 px square and encoded
as WebP quality 90, method 6 with Pillow. Each file is 5–13 KB.

## Lucide

- Repository: https://github.com/lucide-icons/lucide
- Commit: `2be8263e72a5ec3b8ca07b4b64ed5385a5a545b5`
- License: ISC (`assets/icons/lucide/LICENSE-Lucide.txt`)
- Files from `icons/`: `plus.svg`, `arrow-up-right.svg`, `sun.svg`,
  `moon.svg`, `star.svg`, `house.svg`, `workflow.svg`,
  `database-backup.svg`, `radio-tower.svg`.
- `star-filled.svg` is `star.svg` with `fill="currentColor"` for the active
  favorite state; geometry is unchanged.
