# Dharmakshetra (धर्मक्षेत्र)

A portrait 3D auto battler for Godot 4.5: heroes of the Mahabharata and Ramayana against the asura hosts.
Recruit, place on your half of the 6x8 field, combine three alike into a higher star, and hold for 15 rounds.
Deities are never units; they are honoured only as blessings.

## Run
Open this folder in Godot 4.5 and press F5, or:

    godot --headless --path . --import     # first time only
    godot --path .

`-- --autoplay [--rounds=N] [--seed=N]` plays by itself.

## Layout
- `scripts/core` data (`db.gd`: every number), battle simulation, run economy, sound
- `scripts/view` board, units, effects, drag and drop; `scripts/ui` interface; `scripts/main.gd` flow
- `art/` model sources in [Bob](https://github.com/Bndrwe/bob); `assets/models`, `assets/env` the exported GLBs
- `tests/`, `tools/`; `CONTRACT.md` describes the interfaces between the parts

Rebuild a model: `bob eval art/units/karna.pipe --out assets/models/karna.glb`, then look at it with
`tools/sheet.sh out.png assets/models/karna.glb`.

## Test
    godot --headless --path . -s tests/run_tests.gd
    godot --headless --path . -s tests/balance.gd

Fonts: Yatra One and Mukta (SIL OFL, licences in `assets/fonts`). Audio is synthesised by `tools/make_audio.py`.
