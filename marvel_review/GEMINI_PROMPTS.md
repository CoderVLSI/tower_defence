# Prompts for Gemini

Paste **one** prompt at a time, in order. Each ends with STOP. Look at the pictures, then paste the next.

The files Gemini needs are in the repo `CoderVLSI/tower_defence`, branch `claude/festive-brahmagupta-amnpq0`, folder `marvel_review`:

| File | What it is |
|---|---|
| `heroes/toy_builder.py` | Tools for making toy-style heroes in Blender 4.0 (shapes, soft shadows, rig, clips) |
| `heroes/heroes.py` | The 3 finished heroes, as examples to learn from |
| `heroes/*.glb` | The 3 finished models |
| `heroes/heroes.jpg`, `heroes/in_battle.jpg` | How they should look |
| `changes.md` | The full review |

All new heroes are **original**: own name, own shape, own colours. They take over the *job* of an old hero (range, power, cost). They do not copy how any film or comic character looks.

---

## Prompt 1: save, small leftovers, battle view

> Commit and push step 1 now as its own commit.
> Then read `changes.md`. Do the four small leftovers and step 2. Read all the traps before you write code.
> Do not touch hero models, ids or game rules.
> Take pictures at 720x1280: prep, battle after 2 seconds, battle after 8 seconds, a hero dying, prep of the next round, and battle right after buying a hero.
> Go through "Step 2 is finished when" and say yes or no for each line, with the picture that proves it.
> Run `tests/verify_runner.tscn`; all 53 checks must pass. Commit, push, STOP.

## Prompt 2: put in the 3 finished heroes

> Copy `toy_builder.py` and `heroes.py` to `tools/blender/toy/`, and the three `.glb` files to `assets/models/`.
> In `scripts/core/game_data.gd` change `model_path`, `name`, `color_primary` and `color_accent` of these heroes. Keep ids, numbers, traits and power type.
>
> | id | model | name | primary | accent |
> |---|---|---|---|---|
> | `blink_runner` | `spark_courier.glb` | Zip, the Spark Courier | #1fae7a | #ff8a1f |
> | `titan_colossus` | `castle_titan.glb` | Old Keep, the Castle Titan | #9db4d6 | #d8412f |
> | `frost_sentinel` | `frost_sage.glb` | Rime, the Frost Sage | #2f8fe0 | #f4b63f |
>
> Rewrite the voice lines of these three so they fit the new characters. Do not reuse lines from films or comics.
> Clips are `idle_loop`, `walk_loop`, `attack`, `cast`, `death`. The code already knows these names.
> Do not change the materials in code. Any code that brightens dark heroes must skip materials with `vertex_color_use_as_albedo`.
> The titan's bars sit 0.35 higher than others. Check they float just above his roof.
> Show prep and battle at 720x1280 next to `in_battle.jpg`. Run the 53 checks. Commit, push, STOP.

## Prompt 3: learn the style with 2 new heroes

> Read `toy_builder.py` and `heroes.py` completely. Build **only** `shellback` and `kite_keeper` from the hero list below, in a new file `tools/blender/toy/heroes_2.py`, using the same `Hero` class.
> Follow every rule in "Rules for a hero".
> For each hero show: front, 3/4, side and back; all 5 clips; the black shape at 80 px beside the 3 finished heroes; and the hero in a real battle at 720x1280.
> Go through the rules and say yes or no for each. Fix every no before you show me. Commit, push, STOP.

## Prompt 4: the other heroes, in groups of 5

Paste this 4 times. Change the names each time.

> Build these 5 heroes in the same way: **[names]**. Same rules, same pictures.
> Also show one picture with the black shapes of ALL new heroes so far. If two look alike, change the newer one.
> Connect them in `game_data.gd` (`model_path`, `name`, the two colours) and rewrite their voice lines. Run the 53 checks. Commit, push, STOP.

- Group A: `knot`, `bramble`, `dawn_fletcher`, `drumroll`, `kettle`
- Group B: `paper_crane`, `lamplighter`, `big_dumpling`, `moth_librarian`, `bell_ringer`
- Group C: `whale_knight`, `poppy_queen`, `snapchest`, `mask_fox`, `cuckoo_clock`
- Group D: `whirl_crab`, `jar_toad`, `candle_ghost`, `moon_ox`, `windup_beetle`

## Prompt 5: portraits, names and leftovers

> Make every shop portrait again from the new models: head and shoulders, turned 25 degrees, soft light from the upper left, plain background in the hero's second colour. No glow rays.
> Rename the traits to: Avengers = Wayfarers, X-Men = Wildkin, Cabal = Nightfolk. Keep Tech, Mystic, Cosmic, Vanguard, Striker, Arcanist. Change only the shown text, not the logic. If the trait word is also used as a key in code, change it everywhere in one commit and run the checks.
> Give each power a new name and one-line text that fits the new hero. Keep the numbers.
> Search the whole project for old names in text, voice lines, menus, screenshots and export files, and list every one you find. Show the list, the shop and the deck builder. Commit, push, STOP.

## Prompt 6: world and effects

> Do step 4 of `changes.md`, one point at a time, one commit each, with a before and after picture for each:
> 1. **Around the board:** replace the flat road and the empty blue band. Build props with `toy_builder.py` in the same chunky style. Keep props darker and calmer than the heroes. Nothing may stand between the camera and the board.
> 2. **Three places:** rounds 1-4 market street by day, 5-8 rooftop garden at sunset, 9-12 floating islands at night. Each has its own floor, sky, key light and ambient light. The floor must always be calmer than the heroes, also at night.
> 3. **Effects:** a hit is a burst of 8 to 12 small particles, gone in 0.3 s. A power has a short warning, a burst and a fade, in the hero's accent colour, at most 3 tiles wide. No flat discs over the board.
> 4. **Text:** one title font, one text font, smallest size 16 at 720x1280.
> 5. **Close-up:** when a power fires, the camera moves 25% closer to that hero for 0.6 s and time runs at 40%. At least 6 s between two of them. Add an off switch in settings.
>
> After each point run the 53 checks. STOP after all five.

## Prompt 7: test on a phone

> Build the Android APK. On a real phone, or by asking me to do it, check: frames per second with 11 units in battle, heat after 10 minutes, all text readable, all buttons easy to hit, sound and vibration.
> If it runs below 50 frames per second, first reduce particles, then shadows, and heroes last.
> Write down what you measured. Say clearly what you did not test. STOP.

---

# Rules for a hero

**Shape**
1. The body is made for this hero alone. Never start from a copy of another hero.
2. Head with hair or hat: at least 30% of the height. Exception: giants, about 25%.
3. Hands, feet and weapon are clearly too big. Legs are short.
4. One big shape is remembered first (swept hair, a castle, a snowy hat). Say in one sentence what it is.
5. The board camera looks from **above and behind**. Your own heroes are mostly seen from the back, so the top and back need something good too.
6. No hat or hair may cover the eyes from a camera 45 degrees above. Tilt hats back.
7. Height 1.8 to 2.3 (giants up to 2.5). Width under 1.85, weapons included.

**Colour**

8. One main colour (about 60%), one second colour (30%), one accent (10%). Skin, wood and white do not count.
9. No near-black and no grey bodies. The darkest allowed is a clear navy, plum or brown.
10. Glow only on 1 to 3 small spots.
11. Colours go through the builder. It stores them as sRGB because the game's Compatibility renderer needs that. **If colours look far too strong, this step was lost.** In Blender the model looks pale; judge it only in Godot.

**Movement**

12. Clips with exactly these names: `idle_loop`, `walk_loop`, `attack`, `cast`, `death`. The first and last frame of a loop are the same.
13. Attack 0.6 to 0.8 s: wind up slowly, strike fast, hold a moment, return. Hit at about half the time.
14. Each hero moves in its own way. No two share an attack. `death` ends lying still, not under the floor.
15. Something soft follows late (scarf, hair, hat tip, beard).

**Weight**

16. At most 10,500 triangles and 2 materials.

# Hero list

"Job" is the old hero whose place it takes. Keep that hero's id and numbers.

| New hero | Job (id) | What we see | Colours: main, second, accent | Attack and power |
|---|---|---|---|---|
| `knot` | `spider_man` | A stocky sailor girl with a rope coil as big as her body on her back, wide trousers, a braid like an anchor chain | coral, cream, navy | Swings a knotted rope end. Power: lasso ties the target |
| `bramble` | `wolverine` | A round hedge creature made of leaves with a hedgehog snout, twig ears, giant garden shears | leaf green, brown, pink berries | Two snips. Power: spins, then grows new leaves (heals) |
| `dawn_fletcher` | `solar_archer` | A tall proud rooster archer, tail feathers like a fan, a bow shaped like a rising sun | white, sunrise orange, teal | Shoots from the hip. Power: crows, three arrows fly |
| `drumroll` | `black_panther` | A boy whose body is hidden behind a huge barrel drum, two thick sticks, a feather cap | plum, gold, cream | Hits with both sticks. Power: one drum beat, a ring goes out |
| `shellback` | `captain_america` | A turtle knight walking upright; the shell is a house roof with a chimney; a tall wooden door as a shield | olive, terracotta, yellow | Pushes with the door. Power: plants the door, pulls in the head |
| `kite_keeper` | `storm` | A small child in a big raincoat, holding a diamond kite larger than themself that flies above | yellow raincoat, sky blue kite, red | The kite dives. Power: lightning runs down the string to the foes |
| `kettle` | `pyro_nova` | A walking round copper stove with a pipe hat, oven-door mouth with fire inside, tiny legs | copper, cream, flame orange | Spits a coal. Power: the lid jumps off, fire comes out |
| `paper_crane` | `psion_blade` | A dancer folded from paper, sharp flat faces, wings as sleeves, two fans | white, magenta, gold | Fan cut. Power: folds flat, opens up behind the target |
| `lamplighter` | `iron_man` | A lighthouse keeper with a lighthouse lamp as a head, long striped coat, long match pole | red and white stripes, brass, light yellow | Small flash. Power: the head turns and sends a wide beam |
| `big_dumpling` | `hulk` | A giant round bear baker, apron, flour cloud, a rolling pin like a tree trunk | honey brown, white, strawberry | Swings the pin. Power: belly flop, everyone near is stunned |
| `moth_librarian` | `doctor_strange` | A soft moth with huge patterned wings as a coat, round glasses, three books floating around | sand, violet, mint | Throws a page. Power: the books open, light goes to hurt friends |
| `bell_ringer` | `thor` | A broad monk carrying a bronze bell bigger than himself on a pole across the shoulders | saffron, bronze, turquoise | Swings the bell. Power: strikes it; sound rings jump between foes |
| `whale_knight` | `star_knight` | A knight with a whale head as helmet and hood, tail as a cape, a lance like a narwhal tusk | deep sea blue, white belly, peach | Lance push. Power: a water spout falls on friends as healing |
| `poppy_queen` | `scarlet_witch` | A queen whose skirt is one huge upside-down poppy, thin arms, a crown of seeds, bees around | poppy red, green, black dots on cream | Sends a bee. Power: the skirt opens, petals fill the area |
| `snapchest` | `venom` | A living treasure chest on short legs, the lid is the mouth, tongue out, gold teeth | dark teal wood, gold, red tongue | Bites. Power: jumps on the target and chews (heals) |
| `mask_fox` | `loki` | A slim fox in a wide straw hat with three masks on strings, big tail | rust orange, ivory, jade | Throws a mask. Power: changes masks, leaves a paper double |
| `cuckoo_clock` | `ultron` | A walking wooden clock house, face as the clock, birds in little doors, pine cone weights as feet | walnut, moss, robin blue | A bird shoots out. Power: three doors open, three birds |
| `whirl_crab` | `magneto` | A hermit crab with a tall spiral shell, one claw much bigger | peach, violet shell, aqua | Pinches. Power: the shell spins, foes are pulled together |
| `jar_toad` | `doctor_doom` | A fat toad sitting in a big glass jar on brass wheels, goggles, bubbling pipes | lime, brass, pink potion | Squirts potion. Power: shakes the jar, a thick jet, then closes the lid (shield) |
| `candle_ghost` | `shadow_reaper` | A tall half-melted candle with a wax face, dripping wax as arms, one flame | lavender wax, cream, cold blue flame | Wax whip. Power: the flames of two foes fly to it (heals) |
| `moon_ox` | `thanos` | A giant ox standing upright; the horns make a crescent moon; night-sky blanket with stars | indigo, silver, pale gold | Head bump. Power: stamps; a wave crosses the whole board |
| `windup_beetle` | `minion_drone` | A small tin beetle with a wind-up key on its back | tomato red, tin, yellow | Pops a cork. Power: the key spins, a bigger cork |

# How to run the builder

```
blender -b -P heroes.py -- OUTPUT_FOLDER            (all heroes)
blender -b -P heroes.py -- OUTPUT_FOLDER courier    (one hero)
```

It prints triangles, height and width for each hero. Then open the project once in Godot (or run `godot --headless --path . --import`) so the new files load.

# Tested and not tested

Tested in a copy of the game: the 3 heroes load, stand and attack in a full battle of 11 units; attack and death play through the game's own `UnitVisual`; all 53 checks pass. This copy already had step 1 and a trial of step 2.
Not tested: a real phone, the later part of a battle, 3-star size next to neighbours, voices, portraits. The 22 heroes in the list are ideas on paper, not built yet.
