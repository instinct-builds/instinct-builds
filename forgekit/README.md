# FORGEKIT (working title)

A native macOS app for designing tabletop miniatures and exporting them for
3D printing. Build a figure from a catalog of original procedural parts
(heads, hair, headgear, torsos, legwear, held items, cloaks, quivers, packs,
wings and bases), pose it, color it, then export STL, OBJ, GLB or compressed
3MF. You can also import your own STL, OBJ, GLB or 3MF models and place them
alongside the figure as extra parts.

Everything is generated in code: no downloaded assets, no network access.

## Status

Pre-release (0.4.0). The part library is original and deliberately simple:
the geometry is clean, manifold and printable, but the art is crude compared
with commercial miniature editors. It is not a clone of any existing site.

## Requirements

- macOS 14 or later
- Universal binary (Apple silicon and Intel)

## Build and run

```sh
swift build -c release --product forgekit
open "$(swift build -c release --product forgekit --show-bin-path)/forgekit"
```

Package a DMG:

```sh
scripts/make_forgekit_dmg.sh   # writes FORGEKIT-<version>.dmg
```

Run the tests and the headless proof renders:

```sh
swift test
swift run forgekit-render out
cat out/forgekit-proofs.txt
```

## Using the app

- **Parts**: pick a catalog part per slot; each shows a rendered thumbnail.
- **Gallery**: a contact sheet of preset builds.
- **Posing**: choose a pose and body proportions; the figure stays grounded
  on its base.
- **Import**: add STL, OBJ, GLB or 3MF files as extra parts, then move,
  rotate and scale them in the viewport.
- **Export**: STL, OBJ, GLB or compressed 3MF at your target scale
  (28/32/75 mm and custom heights).

## CI

`.github/workflows/forgekit-build.yml` runs on macOS: unit tests, headless
proof renders (manifold closure, outward volume, pose grounding), a DMG
build with verification, and real UI screenshots of the app window and the
native open/save/import panels. Artifacts include the DMG, its SHA-256 and
the screenshots.
