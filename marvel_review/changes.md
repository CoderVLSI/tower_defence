# changes.md: why the Marvel Auto Battler looks weaker, and how to fix it

Reviewed: `Devarakonda-Siddhardha/marvel-autobattler`, commit `d02ecbe` (v1.1.0), at phone size (720x1280).
Compared with: Dharmakshetra 1.5. Nothing in the Marvel repo was changed.
The work to restore the names was not pushed yet, so it is not in this review. See section 3.

## Short answer

**The models are not the main problem. The way the game shows them is.**
Gemini put dark, shiny, small-headed heroes on a dark floor in dim blue light, and then covered them with bright rings.
Up close the heroes look decent. On a phone they become dark blobs.

![Marvel prep, Dharmakshetra prep, Marvel battle, Dharmakshetra battle](compare.jpg)
*Left to right: Marvel prep, Dharmakshetra prep, Marvel battle, Dharmakshetra battle.*

| Measured | Marvel | Dharmakshetra |
|---|---|---|
| Hero height on a 720 px wide phone | 56 to 115 px | 81 to 129 px |
| Head size, share of body height (estimate from pictures) | about 12% | about 25%, over 50% with the crown |
| Part of the body that is nearly black (average) | 38% | 21% |
| Metal shine (0 to 1, average) | 0.34 | 0.11 |
| Edge smoothing (MSAA) | off | on |
| Own shaders for heroes, bars, rings, effects | 0 | 6 |
| Own font | none | 2 |

Neither game uses picture textures on its heroes, so missing textures are **not** the reason.

## 1. The mistakes Gemini made

### A. Dark heroes on a dark floor (biggest mistake)
- Default floor colours are `#21344D` and `#1A2A3F`, almost black-blue. All 4 arena themes are dark.
- Several heroes are mostly near-black: `venom` 96%, `black_panther` 80%, `thanos`, `titan_colossus` and `shadow_reaper` 76%, `psion_blade` 71%.
- Shiny metal reflects the sky, and this sky is dark purple. So metal parts turn darker still.
- **Dharmakshetra:** warm, mid-bright floor; mostly matte heroes in skin, gold and one strong colour; a soft light edge around each hero.

### B. Realistic body shape at phone size
- A head is about 12% of the body. On a 74 px hero that is about 9 px, so no face can be seen.
- **Dharmakshetra:** big heads, big crowns, big weapons. You know who it is from the outline alone.

### C. Every hero is the same body
- All 24 models call the same `build_base_body()` in `tools/blender/hero_builder.py`, and 20 of 24 use only two head types (11 `helmet`, 9 `cowl`).
- Same chest, same belly plates, same legs, same pose. Only colours and add-ons differ, so the team looks like one toy repainted.
- All share one set of animations. The style setting mostly changes how strong the movement is.

### D. The rings are louder than the heroes
- Each hero gets a glowing cyan or red ring, and 2 and 3 star heroes get a second glowing gold ring.
- They are the brightest things on the board, so the eye goes to the floor.

### E. Light with no plan
- Blue ambient light, blue rim light, a cyan lamp and a purple lamp all mix. Red, green and gold lose their colour.
- The shadow settings are left at default, with no shadow distance set for this small board.
- **Dharmakshetra:** one warm sun, one weak cool fill light, fog in the colour of the scene.

### F. Empty world
- A flat road, a flat blue deck and a sky picture. There is no story in the scene, and a big empty blue band sits under the bench.
- The board frame comes out olive green, which matches nothing else.
- **Dharmakshetra:** tents, elephants, chariots and torches, with a different place for each act.

### G. Unreadable text
- Hero names above the heads are about 3 px tall on a 720 px phone. Damage numbers and stars are tiny too.
- 13 of the 35 text sizes in `hud.gd` are 12 or smaller. The word SHOP is drawn on top of its own icon.

### H. Weak camera
- In battle the camera frames the whole board, not the fighters.
- The bench stays on screen, cut in half at the edge, and takes attention from the fight.
- There is no close-up for special powers.

### I. Movement done twice
- On attack, the model plays its attack animation **and** the code also pushes and tilts the whole body.
- On death, the model plays its death animation **and** the code spins it 200 degrees, tips it over and shrinks it, all in under 0.7 seconds. The real animation is never seen.

### J. Effects are only plain shapes
- `vfx_manager.gd` has 1,512 lines but no particle systems and no shaders. It uses plain see-through balls, rings and tubes.
- Large flat circles cover half the board, tint the floor and hide the heroes.

### The mistake behind the mistakes
The commits say "visually verified", but nobody seems to have asked "can I tell who is who on a phone?". Gemini kept **adding** (more heroes, more effects, a deck builder) and did not fix the basic picture first.

## 2. What to change, in order

### Step 1: settings only (small work, big gain) - tested
I tried this on a private copy. **No model was edited.**

![Before and after](quick_fix_test.jpg)
*Before, after (prep). Before, after (battle).*

| File | Change |
|---|---|
| `project.godot` | under `[rendering]` add `anti_aliasing/quality/msaa_3d=1` |
| `scenes/battle_arena.tscn` | ambient light near white `(0.8, 0.84, 0.95)`, energy 0.8; key light energy 1.2; both `AccentGlow` lamps to 0 |
| same, `KeyLight` | `directional_shadow_mode = 0`, `directional_shadow_max_distance = 45`, `shadow_opacity = 0.7` |
| `battle_arena.gd` | the theme must not overwrite the ambient colour with blue |
| `game_data.gd` | player tiles `#6E5C47` / `#5F4F3D`, enemy tiles `#564D66` / `#4A4259`, bench `#5A4B3A` |
| `unit_visual.gd` | hero scale 1.45 / 1.58 / 1.75; hide the gold second ring; hide the name label; star text 36 to 84 |
| `unit_visual.gd` | on load: metal x 0.3, roughness at least 0.5, lift near-black colours, small rim light |

The game's own test still passes with these changes (53 checks, 0 failed, same as before). I checked still pictures on a computer, not a real phone.

What the test did not solve: very dark heroes turn a bit grey, because the colour is lifted by code. Better to fix those colours in the models (step 3). The other three themes need new tile colours too. Bigger heroes can overlap in crowded fights.

### Step 2: camera, bench and movement
1. In battle, hide the bench and follow the living fighters.
2. Remove the double movement: keep the animation, delete the code push, tilt and death spin.
3. Show the death animation fully, then fade out.
4. Damage numbers about 2 to 3 times bigger, with a dark outline.
5. One slow close-up when a special power fires, not more than one every few seconds.

### Step 3: the heroes
1. Head at least 25% of the height, bigger hands and weapons, shorter legs.
2. Make 4 or 5 different bodies: small and fast, normal, huge, robed, floating.
3. One main colour, one second colour and one accent for each hero. No large black areas; use dark blue, plum or brown.
4. **Black shape test:** fill each hero with black and shrink it to 80 px. If you can't name it, change the outline.
5. A different idle pose and attack for each body type.

These notes are for original designs, like the ones v1.1.0 already started. They are not a guide to copying Marvel costumes.

### Step 4: world and effects
1. Fill the area behind the board with real props, and give each group of rounds its own place.
2. Replace the flat circles with short particle bursts, thin ground rings and one bright flash. Nothing see-through should cover more than 2 or 3 tiles for long.
3. Add one title font and one clear text font. Smallest text 16 or more.

## 3. Restoring the Marvel names: be careful

**Do not use `git revert` or go back to an old commit.** The rename and the good work are mixed together. Going back would lose the new heroes, the deck builder, the arena themes and the better animations.

Change **only the text the player sees**:

| Where | What |
|---|---|
| `scripts/core/game_data.gd` | the `"name"` of units and traits, wave titles, deck preset names, and descriptions that mention the new names |
| `scripts/core/voice_lines.gd` | lines written for the new characters (for example "Mossback here.") |
| `scripts/ui/main_menu.gd` | the help text (trait names), the title and the arena label |
| `project.godot`, `export_presets.cfg` | game title, only if you want the old title too |

**Do not touch the ids.** `iron_man`, `thanos`, `"Avengers"` and so on never changed inside the code. Models, icons and saved decks depend on them.

Watch out for:
- **8 heroes have no old name.** They were new in v1.1.0: `solar_archer`, `frost_sentinel`, `blink_runner`, `pyro_nova`, `star_knight`, `psion_blade`, `shadow_reaper`, `titan_colossus`. Keep their names.
- **Names and looks will not match.** v1.1.0 redesigned the models and portraits as new characters. With the old names back, the player reads one name and sees somebody else.
- **App id.** It is now `com.skyforge.tactics`. If it changes again, phones treat it as a different app and saved decks do not come along.
- **Why it was probably changed.** `docs/original_roster.md` says the plan was to replace licensed characters. Marvel names belong to Marvel, so a public release or a store upload can be taken down.

**My suggestion:** keep original names and original looks for anything public. Keep all visible names in one file, so changing them never touches the game code again.

## 4. Other problems found (not visual)

- **No save during a run.** Only decks and settings are saved. Close the app in round 10 and the run is gone.
- **No voices.** The lines are only speech bubbles; there are no voice files in the repo.
- **Heavy repo.** The APK, Linux and Windows builds (about 120 MB) are stored in git, and my partial copy of the history is already 575 MB. Use GitHub Releases for builds.
- **No README.**
- **Huge files.** `deck_builder_ui.gd` 1,735 lines, `hud.gd` 1,442, `battle_arena.gd` 1,405. That makes it easy for an AI to break one thing while fixing another.

## 5. What is already good

- All heroes have 5 animations (idle, walk, attack, cast, death).
- The rules are solid: shop, levels, interest, merging, traits, 12 rounds.
- The deck builder is a nice idea that Dharmakshetra does not have.
- The shop portraits look good. The board should look as good as they do.

## 6. Text to paste into Gemini

> Read changes.md. Do step 1 only. Do not add heroes, effects or screens. Do not change ids or game rules, and do not revert commits.
> Take screenshots at 720x1280 before and after, in prep and in battle, and put them side by side.
> Then check: can every hero be recognised at that size, and is the hero brighter than the floor and the ring? If not, adjust and take new pictures.
> Run tests/verify_runner.tscn. Then stop and show me the pictures before step 2.
