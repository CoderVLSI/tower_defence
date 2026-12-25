# changes.md: round 2

Judged from the "Step 1 Comparison" picture. The new code itself was not reviewed.

## Step 1: done, keep it

Heroes now stand out from the floor, the gold second rings are gone and the colours look true. **Do not redo the light, floor or hero size.**

Small leftovers, fix them first:
1. The other three arena themes are still dark. Give them mid-bright floors too, always less bright than the heroes.
2. Very dark heroes look grey and washed out. Lift them less in code; the real fix is in step 3.
3. The board frame is a loud yellow. Use a calmer, darker brown.
4. The word SHOP is drawn on top of its icon. Show one or the other.

## Step 2: battle view and movement (do this now)

### 2.1 Hide the bench in battle
File: `scripts/arena/battle_arena.gd`
- Hide `_bench_pads` and the bench heroes in `_player_visuals` when battle starts. Show them again in prep.
- **Trap (I hit this):** hiding them only in `_on_phase_changed` is not enough. `_on_combat_started` runs `vis.visible = on_bench`, which shows them again. Hide them at the end of that function too (tested, works). Also check `_refresh_player_prep_visuals`, which can run during battle when the player buys a hero (not tested).

### 2.2 Camera follows the fighters
File: `scripts/arena/battle_arena.gd`, `_compute_desired_camera()`
- Now it frames the whole board and moves only a little toward the middle of the group.
- Instead, find the smallest box around all **living** units and fit the camera to it.
- Leave at least 2.4 units free at each side and 3.0 behind the back row, for bodies, bars and stars.
- Never closer than 60% of the present distance, never farther than now. Keep the smooth movement.
- **Trap (I hit this):** with 1.3 at the sides, the heroes on the left were cut off. With 2.4 all 11 were fully visible 2 seconds into the battle (later moments not tested).

### 2.3 One movement at a time
File: `scripts/arena/unit_visual.gd`
- `play_attack_lunge()`: play the `attack` clip and turn to the target. If the model has that clip, do not also push, tilt or lift the body.
- `play_ko_fade()`: if the model has a `death` clip, play it to the end, wait 0.25 s, then sink or fade the body in 0.4 s. No spin, no shrinking.
- Keep the old code only for models without clips.

### 2.4 Readable damage numbers
File: `scripts/arena/vfx_manager.gd`, `spawn_floating_text()`
- Text size 34 to about 88, critical hits 46 to about 120, outline 10 to about 26.
- **Trap (I hit this):** power names such as "MACH BARRAGE" use the same function. At the big size they run off the screen. Keep names at about 40 and make only numbers big.
- Numbers over the same hero landed on top of each other. Spread them out.
- Use light colours (white, yellow, light green). Dark red numbers vanish on dark heroes.
- If several hits land on one hero at once, add them into one number.

### 2.5 Calmer effects
File: `scripts/arena/vfx_manager.gd`
- The big flat red and yellow circles still cover the board and tint the heroes. Make them thin rings, at most 2 or 3 tiles wide, gone in half a second.

### Step 2 is finished when
- [ ] No bench hero is visible in battle, also after buying one during battle
- [ ] No fighter, bar or star is cut off at any edge, with 11 units and with 2 units
- [ ] The whole death animation can be seen
- [ ] Damage numbers can be read at 720x1280, do not overlap, and no power name is cut off
- [ ] After battle, the bench and the prep camera are back to normal
- [ ] `tests/verify_runner.tscn` still passes (53 checks)

## Step 3: the heroes (after step 2 is approved)

**Three finished example heroes and all prompts are in `GEMINI_PROMPTS.md`. Where the two files differ, follow that one.**

All 24 are built from the same body in `tools/blender/hero_builder.py`. That is why they look like one toy repainted.
Use **original designs with their own names, shapes and colours**, not copies of film or comic costumes.

1. Make 5 base bodies: small and fast, normal, huge, robed, floating.
2. Head at least 25% of the height (now about 12%), bigger hands and weapons, shorter legs.
3. Per hero: one main colour, one second colour, one accent. Replace near-black with dark blue, plum or brown in the model itself.
4. Black shape test: fill the hero with black at 80 px high. If two heroes look the same, change one.
5. A different idle pose and attack for each body.
6. Start with **3 heroes only** and show them on the board before making the rest.
7. Make the shop portraits again from the new models.

## Step 4: world (last)

1. Fill the flat road and the empty blue band under the bench with real props.
2. Give rounds 1-4, 5-8 and 9-12 their own place and light.
3. Short particle bursts for hits and powers.
4. One title font and one text font. Smallest text 16.
5. One slow close-up when a special power fires, with a few seconds between two of them.

## Rules for every step

- One step at a time. Stop and show pictures before the next one.
- Do not change ids or game rules. Do not revert commits. Add no new heroes or screens.
- Test with a full team of 11 units, not only with 2 or 3.
- Commit each step on its own, so one bad step can be undone alone.

## Text to paste into Gemini

> Read changes.md. Step 1 is approved, keep it. Do the four small leftovers and then step 2 only.
> Read all the traps before you write code.
> Take screenshots at 720x1280: prep, battle after 2 seconds, battle after 8 seconds, a hero dying, and prep of the next round. Show before and after side by side.
> Go through the "Step 2 is finished when" list and say yes or no for each line, with the picture that proves it.
> Then stop. Do not start step 3.
