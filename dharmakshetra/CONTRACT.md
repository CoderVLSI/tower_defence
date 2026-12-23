# Dharmakshetra: build contract
Portrait (1080x1920) 3D auto battler. Godot 4.5, GDScript with static types, gl_compatibility renderer, mobile-friendly.
Models are written in Bob (`bob spec`, `bob spec rig`), source in `art/`, GLBs in `assets/`.

**Tone.** Respectful epic: heroes of the Mahabharata and Ramayana against asuras. Deities are never units, never sold,
never damaged, never drawn as caricature; they appear only through Blessings and divine Astras (symbols/emblems, not figures). Fallen heroes
"withdraw in light"; no blood. Never put sacred symbols (Om, deity emblems) on the ground, feet or on enemies.

**Ownership.** Edit only files you own. Do not run git. Do not change Db keys or the signatures below; tell the lead instead.

## Coordinates
Cell `Vector2i(col,row)`, col 0..5, row 0..7; row 0 nearest the camera (player rows 0..3).
World: `BoardView.cell_to_world(cell) = Vector3(col - 2.5, 0, 3.5 - row)`; 1 cell = 1 m; board top surface y=0. Enemies face +z (toward camera), heroes face -z.
Bench slot i: `Vector3(i - 3.0, 0, 5.0)` (surface y=0). GLBs face +z at rest, feet at y=0, about 1.1 m tall.

## Models (`assets/models/<id>.glb`)
Clips exactly: idle, walk, attack, cast, victory, defeat (reference `art/units/nakula.pipe`). Always instance through
`ModelLoader.load_model(path)` (may return null: fall back to a coloured capsule). View scales by Db `scale` for enemies.

## Sim: `scripts/core/battle_sim.gd` (`class_name BattleSim extends RefCounted`), deterministic, no nodes
- `func setup(heroes: Array, foes: Array, blessings: Array, seed_: int, astras: Array = [], act := 1, foe_blessings: Variant = null, might: Dictionary = {}) -> void`; heroes/foes = `[{id:String, star:int, cell:Vector2i, key:int, item?:String}]` (`key` is passed through; -1 for foes). `might` = effects that strengthen the asuras (endless march, `Db.foe_might(r)`). With `foe_blessings` (an Array) the foes are a friend's heroes with their own traits, items and blessings, and when time runs out the team with the larger share of health wins
- `var units: Dictionary` uid:int -> `{uid,key,id,team(0 hero,1 foe),star,cell,hp,max_hp,shield,mana,max_mana,alive,target}`
- `func step(dt: float) -> Array` advances (internally fixed 0.05 s ticks) and returns the events since the last call, in order
- `var finished: bool`, `var winner: int` (0/1), `var time: float`; hard stop 40 s: foes win
- Events (Dictionary, key `t`):
  `move {uid,from,to,dur}` `attack {uid,target,dur,ranged}` (windup; view plays the clip) `projectile {uid,target,dur,kind}` (hit follows after dur)
  `hit {uid,target,amount,kind,crit}` (kind phys|astra|burn) `cast {uid,target,shape,cells:Array[Vector2i],dur}` `leap {uid,from,to,dur}`
  `heal {target,amount}` `shield {target,amount}` `status {target,status:"stun"|"slow"|"burn",dur}` `summon {uid}` `revive {uid}` `defeat {uid}` `end {winner}`
  `astra {id,cells,dur}` (invoked; falls after dur) `astra_land {id,cells}` (its hits, with uid 0, follow) `cleanse {target}` (burn, slow and stun end)
- Divine astras (`Db.ASTRAS`): `invoke(id)->bool` between two steps, `can_invoke(id)`, `astra_charge()` 0..1, `astras`, `spent`. Each once per battle, the first after `ASTRA_GATHER` s, then `ASTRA_REST` s apart. Every astra held gives foes `Db.ASTRA_FOE_HP` more health

## Run: `scripts/core/run_state.gd` (`class_name RunState extends Node`)
Signals: `changed` (anything the HUD shows), `shop_changed`, `roster_changed` (board/bench), `phase_changed(phase:int)`, `merged(piece:Dictionary)`, `blessing_offered(ids:Array)`, `astra_offered(ids:Array)`, `message(text:String)`, `item_offered(ids:Array)`, `run_over(won:bool)`
`enum Phase {PREP, BATTLE, RESULT, BLESSING, OVER, ASTRA, ITEM}`
Vars: `phase, round_no, gold, life, level, xp, shop:Array` (id or ""), `shop_locked:bool`, `blessings:Array`, `astras:Array`, `pieces:Dictionary` key:int -> `{key,id,star,cell:Vector2i}` or bench `{key,id,star,slot:int}` (board pieces have slot=-1; bench pieces cell=Vector2i(-1,-1)), `streak:int`, `last_result:Dictionary {won,damage,gold:{base,interest,streak,blessing,total}}`
Funcs: `new_run(seed_:int=0)`, `buy(slot:int)->bool` (first free bench slot; auto-merges 3 of a kind), `sell(key)->bool`, `reroll()->bool`, `buy_xp()->bool`, `toggle_lock()`,
`move_piece(key, to_cell:Vector2i, to_slot:int)->bool` (one of them valid, the other (-1,-1)/-1; swaps when occupied; enforces rows 0..3 and team size), `team_size()->int`, `board_pieces()->Array`, `active_traits()->Array [{id,count,tier,next}]` sorted active first,
`start_battle()->BattleSim` (PREP only, needs 1+ board piece; else null), `finish_battle(sim)` (-> RESULT), `next_round()` (RESULT -> BLESSING, ASTRA, ITEM, PREP or OVER), `march_on()->bool` (OVER after winning round 15 -> PREP of round 16; `is_endless()` from then on, foes from `Db.wave(r)`), `choose_blessing(id)`, `choose_astra(id)`, `choose_item(id)` (-> PREP), `give_item(item, key)`, `stow_item(item)`, `held_items()`, `start_duel(mine, theirs)`/`end_duel()` (never saved), `save_run()/load_run()->bool/has_save()->bool` (user://run.json, PREP only)

## View: `scripts/view/` (3D)
`BoardView extends Node3D` (`board_view.gd`): `func bind(run: RunState)`, `func play_battle(sim: BattleSim)` (drives sim.step each frame; emits `battle_done(sim)` after ~1.5 s of victory/defeat), `var speed: float` (1/2), `signal battle_done(sim)`, `signal piece_tapped(piece: Dictionary)`, `signal piece_drag(piece: Dictionary, active: bool)`, `func set_act(round_no:int)`, `signal sell_dropped(key:int)`; `var sell_rect: Rect2` (screen-space rect where dropping a dragged piece sells it, set by UI), `func screen_blocked(pos: Vector2)->bool` via `var ui_blocker: Callable`.
Owns camera, lights, environment, unit views, health bars, VFX, damage numbers, drag and drop.
Emits `signal sfx(name: String)` for sounds.

## UI: `scripts/ui/` (Control)
`Hud extends CanvasLayer` (`hud.gd`): `func bind(run: RunState, board: BoardView)`, signals `start_pressed`, `continue_pressed`, `blessing_chosen(id)`, `astra_chosen(id)`, `astra_invoked(id)` (main then calls `sim.invoke` and `hud.announce(id)`), `restart_pressed`, `march_pressed`, `speed_toggled(speed)`, `sfx(name)`. Built in code. `func show_title(has_save: bool)` with signals `new_run_pressed`, `load_run_pressed`.
Layout: top 240 px = round/act, life, traits row; bottom 560 px = gold/level/XP, shop cards, buttons. The board and bench must stay visible between y=240 and y=1360.
Fonts in `assets/fonts` (OFL).

## Environment: `assets/env/`
`board.glb` (6x8 cell platform, top at y=0, centred on origin, thin border; bench ledge centred at z=5.0, 7.4 x 1.1), and per act a backdrop that surrounds it (nothing taller than 0.3 m inside x -4.2..4.2, z -4.6..6.2): `act1.glb` Dandaka forest, `act2.glb` Kurukshetra (tents, banners, chariots), `act3.glb` Lanka shore (golden city, sea, bridge stones). Baked lights/cameras get stripped by ModelLoader.

## Audio: `assets/audio/<name>.wav|ogg`
sfx: tap buy sell reroll level_up merge drag drop deny battle_start swing hit_blade hit_mace arrow astra fire stun heal shield defeat victory lose blessing coin astra_call astra_<id>. voice: `play("vo_<line>")`, `narrate([lines], delay)`, `language` ("hi", "en", ""). ambience: `ambience("amb_act1")`. music: music_title (menu), music_prep, music_battle, music_boss (loops), jingle none.
`Sfx` (`scripts/core/sfx.gd`, `class_name Sfx extends Node`): `func play(name:String)`, `func music(name:String)`, `var muted:bool`; missing files are ignored silently.

## Checks
`tools/sheet.sh OUT.png a.glb ...` contact sheet in about 1 s: LOOK at it. Never `bob eval --render` a script with clips() without `--frames 1` (it path-traces every frame).
Each single command should finish in under a minute. Put scratch output outside the project. The machine has 4 cores and several agents share it.

## Treasures, stories, friend battles, close-ups (1.4)
- `Db.ITEMS`: offered 1 of 3 after `ITEM_ROUNDS`; one per hero (`piece["item"]`), the rest in `run.items`. In the hands of its `bearer` every effect is `BEARER_BONUS` times as strong. Each one carried into battle adds `ITEM_FOE_HP` to the asuras' health.
- `Story.SCENES` (`story.gd`): shots with Hindi and English text, cast and camera path; `main._tell(scene)` plays them before acts 1, 2, 3 and after the victory, never when a save is opened or in autoplay. Voice files `story_<scene>_<n>`. Deities are named in narration only, never shown.
- `TeamCode` (`team_code.gd`): `encode(pieces, blessings, round)` -> "DK1-...", `decode(text)` finds a code inside a pasted message, {} if none holds. Codes store places in `Db.UNITS`, `Db.ITEMS` and `Db.BLESSINGS`: ONLY EVER APPEND to those tables, or raise the "DK1" version. The same two codes always give the same battle, as long as both players have the same game version.
- `BoardView.power(id)`: the camera cuts to a hero (cost 3 and up, or three stars) or a lord on their first special power of a battle; `close_ups` turns it off (menu, saved in the settings).
