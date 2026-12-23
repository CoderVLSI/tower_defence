# Dharmakshetra (धर्मक्षेत्र)

A portrait 3D auto battler for Godot 4.5: heroes of the Mahabharata and Ramayana against the asura hosts.
Recruit, place on your half of the 6x8 field, combine three alike into a higher star, and hold for 15 rounds.
Deities are never units; they are honoured only through blessings and divine astras.

**Divine astras.** After rounds 1, 4, 7 and 10 choose one of three (eight in all: Brahmastra, Pashupatastra, Narayanastra,
Varunastra, Vayavyastra, Sammohanastra, Prajnastra, Garudastra). Tap an astra during battle to invoke it, once in each battle.
They grow stronger with each act, and the asuras gain 12% health for each one held.

**The endless march.** After Ravana falls the same heroes may march on. Five hosts come in turn, stronger every round, through all
three lands, until life runs out. The farthest round won is kept on the phone (`record.gd`) and shown on the title screen.

## Run
Open this folder in Godot 4.5 and press F5, or:

    godot --headless --path . --import     # first time only
    godot --path .

`-- --autoplay [--endless] [--rounds=N] [--seed=N]` plays by itself.

## Layout
- `scripts/core` data (`db.gd`: every number), battle simulation, run economy, sound
- `scripts/view` board, units, effects, drag and drop; `scripts/ui` interface; `scripts/main.gd` flow
- `art/` model sources in [Bob](https://github.com/Bndrwe/bob); `assets/models`, `assets/env` the exported GLBs
- `tests/`, `tools/`; `CONTRACT.md` describes the interfaces between the parts

Rebuild a model: `bob eval art/units/karna.pipe --out assets/models/karna.glb`, then look at it with
`tools/sheet.sh out.png assets/models/karna.glb`.

## Test
    godot --headless --path . -s tests/run_tests.gd
    godot --headless --path . -s tests/balance.gd                  # add `-- endless=1` to march on after each victory

Fonts: Yatra One and Mukta (SIL OFL, licences in `assets/fonts`). 

## Sound
- `assets/voice/hi` and `assets/voice/en`: narrator, hero and boss lines, made with ElevenLabs. Players choose Hindi, English or none.
  `cast_*` is heard on an ability, `pick_*` on recruiting (or when a boss enters), `astra_*` when a divine astra is invoked, `act*`, `boss_*`, `won` and `lost` are narration.
- `music_title`, the three `amb_act*` loops and most battle effects (the `.ogg` ones) are also from ElevenLabs.
- The other music and the small interface sounds are synthesised by `tools/make_audio.py`. Where both exist, `.ogg` wins over `.wav`.

## Android APK
Needs Godot's 4.5 export templates, a JDK and the Android build tools (paths in Godot's Editor Settings). Then:

    export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$PWD/android_debug/debug.keystore
    export GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
    godot --headless --path . --export-release Android build/dharmakshetra.apk

`android_debug/debug.keystore` is a public test key, kept here so new test builds install over old ones.
Never publish with it: make a private key for the Play Store and keep it out of the repository.
