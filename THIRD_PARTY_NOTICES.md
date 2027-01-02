# Third-party notices

## Flipper-IRDB (bundled device code sets)

- Project: Flipper-IRDB
- Repository: https://github.com/Lucaslhm/Flipper-IRDB
- Pinned commit: `677dcea60a8bcfb4071062bbb6bf518768505628`
- Licence: CC0 1.0 Universal (`assets/irdb/LICENSE-Flipper-IRDB.txt`)
- Files used: 1,263 `.ir` files copied verbatim from the pinned commit — the
  original 60 curated remotes under `assets/irdb/tv/` and `assets/irdb/devices/`
  plus 1,203 additional remotes under `assets/irdb/catalog/` covering TVs, air
  conditioners, fans, lights, set-top boxes, projectors, speakers and DVD /
  Blu-ray players. `assets/irdb/sample_catalog.json` records each source path,
  source URL, source database and logical button mapping. The two Midea AC
  profiles in the manifest are protocol encoders, not Flipper files.

Flipper-IRDB's `LICENSE` is CC0 1.0 Universal. Its README also states:

> By submitting you agree to license your work under the CC0-1.0 license.
> Commits prior to 2319685 are not covered.

Every file bundled here comes from the pinned commit above, which is after
that cutoff. CC0 1.0 places the work in the public domain / waives copyright
and related rights to the fullest extent permitted by law; attribution is not
legally required, but provenance is retained here and in the manifest.

Flipper-IRDB is an independent community project and does not endorse IRVEX.

## probonopd/irdb (additional bundled device code sets)

- Project: irdb
- Repository: https://github.com/probonopd/irdb
- Pinned commit: `3d8325f2e32d3a392220c02ebc1ada29fb03b3e6`
- Licence: irdb license (`assets/irdb/LICENSE-irdb.txt`) — a custom licence,
  not CC0/MIT
- Files used: 191 code sets derived from CSV files under `codes/` at the pinned
  commit. The importer (`tool/import_open_irdb.py`) converts only protocols
  with an exact, documented field mapping into Flipper-compatible `.ir` assets
  under `assets/irdb/catalog/`; every manifest entry records its source CSV
  path, source URL, source database and licence.

Required notice (included in the manifest and report):

> Contains/accesses irdb by Simon Peter and contributors, used under permission.
> For licensing details and for information on how to contribute to the
> database, see https://github.com/probonopd/irdb

The irdb licence also requires that, before shipping a product that includes or
accesses the database:

1. the irdb project is informed about the product by opening an issue at
   https://github.com/probonopd/irdb/issues;
2. the notice above is included in the product (see `docs/brand-coverage.md`
   and `assets/irdb/sample_catalog.json`);
3. up to three fully licensed copies/units of the product are made available to
   the irdb team, represented by Simon Peter, at no charge on request.

The app copies `assets/irdb/LICENSE-irdb.txt` and the source notice alongside
the catalog data. Compliance with the issue-notification and copy-availability
requirements is an obligation of the product distributor.

## Design assets (redesign v1)

### Plus Jakarta Sans

- Source: https://github.com/tokotype/PlusJakartaSans
- Pinned commit: `18d1cd2f7ea10481919d2f05c1f7064b7307fc26`
- License: SIL Open Font License 1.1 (`assets/fonts/OFL-PlusJakartaSans.txt`)
- Files used: Regular, Medium, SemiBold, Bold and ExtraBold TTFs bundled in
  `assets/fonts/`.

### Microsoft Fluent Emoji 3D

- Source: https://github.com/microsoft/fluentui-emoji
- Pinned commit: `1ffb34c752ecf5d402f04cfb4b392c77f57c54bc`
- License: MIT (`assets/icons/3d/LICENSE-Fluent-Emoji.txt`)
- Copyright (c) Microsoft Corporation.
- Files used: selected 3D renders resized and converted to WebP in
  `assets/icons/3d/`. The exact source files and the slots where no exact
  emoji exists (air conditioner, electric fan, set-top box, handheld remote)
  are listed in `tool/fetch_design_assets.md` and `docs/design-tokens.md`.

### Lucide

- Source: https://github.com/lucide-icons/lucide
- Pinned commit: `2be8263e72a5ec3b8ca07b4b64ed5385a5a545b5`
- License: ISC (`assets/icons/lucide/LICENSE-Lucide.txt`)
- Files used: selected SVG line icons in `assets/icons/lucide/` plus a filled
  variant of `star.svg` for active favorites. Rendered with `flutter_svg`
  (MIT).

## Protocol references

The protocol encoders were implemented from public timing descriptions and
reference material listed in `docs/ir-engine.md` and `docs/phase-4-6.md`. Those
references are documentation; no source code from the protocol libraries was
copied into IRVEX. In particular, the Midea 48-bit AC encoder is a clean-room
implementation from the documented frame fields (`ir_Midea.h` notes and issue
#1342 in IRremoteESP8266, which is GPL-3.0); no GPL source was copied.
