class_name RunState
extends Node
## One run: shop, roster, economy, rounds, blessings and saving. Knows nothing about the view or the UI.

signal changed
signal shop_changed
signal roster_changed
signal phase_changed(phase: int)
signal merged(piece: Dictionary)
signal blessing_offered(ids: Array)
signal astra_offered(ids: Array)
signal item_offered(ids: Array)
signal message(text: String)
signal run_over(won: bool)

enum Phase { PREP, BATTLE, RESULT, BLESSING, OVER, ASTRA, ITEM }

const SAVE_VERSION := 1
const NO_CELL := Vector2i(-1, -1)
const BASE_INCOME := {1: 3, 2: 4}         # after rounds 1 and 2; later rounds pay 5
const INCOME := 5
const MAX_INTEREST := 5
const CHOICES := 3                        # blessings or astras on offer

var phase: int = Phase.PREP
var round_no := 1
var gold := 0
var life := 0
var level := 1
var xp := 0
var shop: Array = []
var shop_locked := false
var blessings: Array = []
var astras: Array = []                    # divine astras held, in the order they were given
var items: Array = []                     # items in the satchel; those carried stand in piece["item"]
var duel := false                         # a battle against a friend's team, outside any campaign
var pieces: Dictionary = {}
var streak := 0
var last_result: Dictionary = {}
var offered: Array = []                   # blessing ids on offer while phase is BLESSING, astra ids while it is ASTRA
var free_rerolls := 0                     # left this round
var pool: Dictionary = {}                 # hero id -> copies neither owned nor in the shop
var save_path := "user://run.json"

var _rng := RandomNumberGenerator.new()
var _next_key := 1


func new_run(seed_: int = 0) -> void:
	if seed_ == 0: _rng.randomize()
	else: _rng.seed = seed_
	round_no = 1
	gold = Db.START_GOLD
	life = Db.START_LIFE
	level = 1
	xp = 0
	streak = 0
	shop_locked = false
	blessings = []
	astras = []
	items = []
	duel = false
	offered = []
	pieces = {}
	last_result = {}
	free_rerolls = 0
	_next_key = 1
	pool = {}
	for id: String in Db.UNITS: pool[id] = Db.POOL_COPIES[Db.UNITS[id]["cost"]]
	shop = []
	# The first shop always holds a front-liner and at least three different heroes.
	for attempt in 50:
		_roll_shop()
		var kinds := {}
		var front := false
		for id: String in shop:
			kinds[id] = true
			front = front or (id != "" and Db.UNITS[id]["range"] == 1)
		if front and kinds.size() >= 3: break
	phase = Phase.PREP
	_emit_all()


# ---------------------------------------------------------------- shop

func buy(slot: int) -> bool:
	if phase != Phase.PREP or slot < 0 or slot >= shop.size() or shop[slot] == "": return false
	var id: String = shop[slot]
	var cost: int = Db.UNITS[id]["cost"]
	if gold < cost: return _deny("Not enough gold")
	var free := _free_slot()
	if free < 0 and _same(id, 1).size() < 2: return _deny("The bench is full")
	gold -= cost
	shop[slot] = ""
	var key := _next_key
	_next_key += 1
	# With a full bench the new copy only exists for the instant before it merges (slot BENCH_SLOTS).
	pieces[key] = {"key": key, "id": id, "star": 1, "cell": NO_CELL, "slot": free if free >= 0 else Db.BENCH_SLOTS, "item": ""}
	var made := _merge(id)
	shop_changed.emit()
	roster_changed.emit()
	changed.emit()
	for p: Dictionary in made: merged.emit(p)
	return true


func sell(key: int) -> bool:
	if phase != Phase.PREP or not pieces.has(key): return false
	var p: Dictionary = pieces[key]
	gold += Db.sell_value(p["id"], p["star"])
	pool[p["id"]] += _copies(p["star"])
	if p.get("item", "") != "": items.append(p["item"])
	pieces.erase(key)
	roster_changed.emit()
	changed.emit()
	return true


func reroll() -> bool:
	if phase != Phase.PREP: return false
	if free_rerolls > 0: free_rerolls -= 1
	elif gold < Db.REROLL_COST: return _deny("Not enough gold")
	else: gold -= Db.REROLL_COST
	shop_locked = false
	_roll_shop()
	shop_changed.emit()
	changed.emit()
	return true


func toggle_lock() -> void:
	if phase != Phase.PREP: return
	shop_locked = not shop_locked
	shop_changed.emit()
	changed.emit()


func buy_xp() -> bool:
	if phase != Phase.PREP: return false
	if level >= Db.MAX_LEVEL: return _deny("Highest level reached")
	if gold < Db.XP_COST: return _deny("Not enough gold")
	gold -= Db.XP_COST
	_gain_xp(Db.XP_GAIN)
	changed.emit()
	return true


func _gain_xp(n: int) -> void:
	if level >= Db.MAX_LEVEL: return
	xp += n
	while level < Db.MAX_LEVEL and xp >= Db.XP_TO_LEVEL[level]:
		xp -= Db.XP_TO_LEVEL[level]
		level += 1
	if level >= Db.MAX_LEVEL: xp = 0


## Puts the old offers back into the pool and draws new ones. With `keep`, only empty slots are filled.
func _roll_shop(keep := false) -> void:
	var next: Array = shop.duplicate() if keep else []
	next.resize(Db.SHOP_SLOTS)
	for i in Db.SHOP_SLOTS:
		if next[i] == null: next[i] = ""
	if not keep:
		for id: String in shop:
			if id != "": pool[id] += 1
	for i in Db.SHOP_SLOTS:
		if next[i] != "": continue
		next[i] = _draw()
		if next[i] != "": pool[next[i]] -= 1
	shop = next


func _draw() -> String:
	var odds: Array = Db.SHOP_ODDS[level]
	var stock := [0, 0, 0, 0, 0]
	for id: String in Db.UNITS: stock[Db.UNITS[id]["cost"] - 1] += pool[id]
	var total := 0
	for c in 5:
		if stock[c] > 0: total += odds[c]
	if total == 0: return ""
	var roll := _rng.randi_range(1, total)
	var cost := 0
	for c in 5:
		if stock[c] <= 0: continue
		roll -= odds[c]
		if roll <= 0:
			cost = c + 1
			break
	# Within a tier every remaining copy is equally likely.
	roll = _rng.randi_range(1, stock[cost - 1])
	for id: String in Db.UNITS:
		if Db.UNITS[id]["cost"] != cost: continue
		roll -= pool[id]
		if roll <= 0: return id
	return ""


# ---------------------------------------------------------------- roster

static func _copies(star: int) -> int:
	return int(pow(3, star - 1))


func _same(id: String, star: int) -> Array:
	return pieces.values().filter(func(p: Dictionary) -> bool: return p["id"] == id and p["star"] == star)


func _free_slot() -> int:
	var used := {}
	for p: Dictionary in pieces.values(): used[p["slot"]] = true
	for i in Db.BENCH_SLOTS:
		if not used.has(i): return i
	return -1


## Merges every trio of `id`, chaining upward. The upgraded piece stays on the board if any copy stood there.
func _merge(id: String) -> Array:
	var made: Array = []
	for star in range(1, Db.MAX_STAR):
		var trio := _same(id, star)
		while trio.size() >= 3:
			trio.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var ab: bool = a["slot"] < 0
				var bb: bool = b["slot"] < 0
				if ab != bb: return ab
				return a["slot"] < b["slot"] if a["slot"] != b["slot"] else a["key"] < b["key"])
			var keep: Dictionary = trio[0]
			for other: Dictionary in [trio[1], trio[2]]:
				var it: String = other.get("item", "")
				if it != "" and keep.get("item", "") == "": keep["item"] = it
				elif it != "": items.append(it)
				pieces.erase(other["key"])
			keep["star"] = star + 1
			made.append(keep)
			trio = _same(id, star)
	return made


func move_piece(key: int, to_cell: Vector2i, to_slot: int) -> bool:
	if phase != Phase.PREP or not pieces.has(key): return false
	var p: Dictionary = pieces[key]
	var to_board := to_cell != NO_CELL
	if to_board == (to_slot != -1): return false
	if to_board:
		if to_cell.x < 0 or to_cell.x >= Db.BOARD_COLS or to_cell.y < 0 or to_cell.y >= Db.PLAYER_ROWS: return false
	elif to_slot < 0 or to_slot >= Db.BENCH_SLOTS: return false
	if p["cell"] == to_cell and p["slot"] == to_slot: return false
	var other: Dictionary = {}
	for o: Dictionary in pieces.values():
		if o["key"] != key and o["cell"] == to_cell and o["slot"] == to_slot: other = o
	if to_board and p["slot"] >= 0 and other.is_empty() and board_pieces().size() >= team_size():
		return _deny("Only %d heroes may take the field" % team_size())
	if not other.is_empty():
		other["cell"] = p["cell"]
		other["slot"] = p["slot"]
	p["cell"] = to_cell
	p["slot"] = to_slot
	roster_changed.emit()
	changed.emit()
	return true


## Hands an item from the satchel, or from whoever carries it, to a hero. What that hero carried goes to the satchel.
func give_item(item: String, key: int) -> bool:
	if phase != Phase.PREP or not pieces.has(key) or not held_items().has(item): return false
	if pieces[key].get("item", "") == item: return false
	_lay_down(item)
	items.erase(item)
	var old: String = pieces[key].get("item", "")
	if old != "": items.append(old)
	pieces[key]["item"] = item
	changed.emit()
	return true


func stow_item(item: String) -> void:
	if phase != Phase.PREP: return
	_lay_down(item)
	changed.emit()


func _lay_down(item: String) -> void:
	for p: Dictionary in pieces.values():
		if p.get("item", "") == item:
			p["item"] = ""
			items.append(item)


## Every item of this run, carried ones first.
func held_items() -> Array:
	return pieces.values().map(func(p: Dictionary) -> String: return p.get("item", "")).filter(func(i: String) -> bool: return i != "") + items


func carrier(item: String) -> Dictionary:
	for p: Dictionary in pieces.values():
		if p.get("item", "") == item: return p
	return {}


## Added health of the asura host, as a share.
func foe_vigour() -> float:
	var n := board_pieces().filter(func(p: Dictionary) -> bool: return p.get("item", "") != "").size()
	return astras.size() * Db.ASTRA_FOE_HP + n * Db.ITEM_FOE_HP


func team_size() -> int:
	return mini(level + _effect("team_size"), Db.BOARD_COLS * Db.PLAYER_ROWS)


func board_pieces() -> Array:
	return pieces.values().filter(func(p: Dictionary) -> bool: return p["slot"] < 0)


## tier: index into Db.TRAITS[id].tiers, or -1 while inactive. next: heroes needed for the next tier, 0 at the top.
func active_traits() -> Array:
	var counts := Db.trait_counts(board_pieces().map(func(p: Dictionary) -> String: return p["id"]))
	var out: Array = []
	for t: String in counts:
		var tier := Db.trait_tier(t, counts[t])
		var tiers: Array = Db.TRAITS[t]["tiers"]
		out.append({"id": t, "count": counts[t], "tier": tier, "next": tiers[tier + 1][0] if tier + 1 < tiers.size() else 0})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["tier"] != b["tier"]: return a["tier"] > b["tier"]
		if a["count"] != b["count"]: return a["count"] > b["count"]
		return a["id"] < b["id"])
	return out


func _effect(k: String) -> int:
	var n := 0
	for b: String in blessings: n += int(Db.BLESSINGS[b]["effect"].get(k, 0))
	return n


# ---------------------------------------------------------------- rounds

func start_battle() -> BattleSim:
	if phase != Phase.PREP: return null
	var heroes := board_pieces()
	if heroes.is_empty():
		_deny("Place a hero on the field first")
		return null
	heroes = heroes.map(func(p: Dictionary) -> Dictionary:
		return {"id": p["id"], "star": p["star"], "cell": p["cell"], "key": p["key"], "item": p.get("item", "")})
	var foes: Array = Db.wave(round_no).map(func(w: Array) -> Dictionary:
		return {"id": w[0], "star": w[1], "cell": Vector2i(w[2], w[3]), "key": -1})
	var sim := BattleSim.new()
	sim.setup(heroes, foes, blessings, _rng.randi(), astras, Db.act_number(round_no), null, Db.foe_might(round_no))
	_set_phase(Phase.BATTLE)
	return sim


## Sets this run aside for one battle against a friend's team (both as read by TeamCode). The same two codes always
## give the same battle. Never saved: the campaign on disk stays as it was.
func start_duel(mine: Dictionary, theirs: Dictionary) -> BattleSim:
	duel = true
	round_no = 6                          # fought on the field of Kurus
	blessings = mine["blessings"].duplicate()
	astras = []
	items = []
	shop = ["", "", "", "", ""]
	pieces = {}
	for p: Dictionary in mine["pieces"]:
		var k := pieces.size() + 1
		pieces[k] = {"key": k, "id": p["id"], "star": p["star"], "cell": p["cell"], "slot": -1, "item": p["item"]}
	var foes: Array = theirs["pieces"].map(func(p: Dictionary) -> Dictionary:
		var c: Vector2i = p["cell"]
		return {"id": p["id"], "star": p["star"], "cell": Vector2i(Db.BOARD_COLS - 1 - c.x, Db.BOARD_ROWS - 1 - c.y), "key": -1, "item": p["item"]})
	var sim := BattleSim.new()
	sim.setup(pieces.values(), foes, blessings, ("%s>%s" % [mine["code"], theirs["code"]]).hash(), [], 2, theirs["blessings"])
	_set_phase(Phase.BATTLE)
	return sim


func end_duel() -> void:
	if duel and phase == Phase.BATTLE: _set_phase(Phase.RESULT)


func finish_battle(sim: BattleSim) -> void:
	if phase != Phase.BATTLE or duel: return
	var won := sim.winner == 0
	var damage := 0
	if won: streak = streak + 1 if streak > 0 else 1
	else:
		streak = streak - 1 if streak < 0 else -1
		damage = 5 + round_no
		for u: Dictionary in sim.units.values():
			if u["alive"] and u["team"] == 1: damage += (5 if u["boss"] else 1) + u["star"]
		life = maxi(0, life - damage)
	var g := {"base": BASE_INCOME.get(round_no, INCOME), "interest": mini(MAX_INTEREST, gold / 10),
		"streak": streak_gold(streak), "blessing": _effect("gold_per_round")}
	g["total"] = g["base"] + g["interest"] + g["streak"] + g["blessing"]
	gold += g["total"]
	last_result = {"won": won, "damage": damage, "gold": g}
	_set_phase(Phase.RESULT)


static func streak_gold(s: int) -> int:
	var n := absi(s)
	return 3 if n >= 6 else 2 if n >= 4 else 1 if n >= 2 else 0


func next_round() -> void:
	if phase != Phase.RESULT or duel: return
	var won: bool = last_result["won"]
	if life <= 0 or (won and round_no == Db.MAX_ROUND):
		if FileAccess.file_exists(save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
		_set_phase(Phase.OVER)
		run_over.emit(life > 0)
		return
	if Db.has_blessing(round_no):
		offered = _three_of(Db.BLESSINGS.keys(), blessings)
		if not offered.is_empty():
			_set_phase(Phase.BLESSING)
			blessing_offered.emit(offered.duplicate())
			return
	if Db.ASTRA_ROUNDS.has(round_no):
		offered = _three_of(Db.ASTRAS.keys(), astras)
		if not offered.is_empty():
			_set_phase(Phase.ASTRA)
			astra_offered.emit(offered.duplicate())
			return
	if Db.has_item(round_no):
		offered = _three_of(Db.ITEMS.keys(), held_items())
		if not offered.is_empty():
			_set_phase(Phase.ITEM)
			item_offered.emit(offered.duplicate())
			return
	_begin_prep()


## Up to three ids that are not owned yet, in random order.
func _three_of(ids: Array, owned: Array) -> Array:
	var out := ids.filter(func(b: String) -> bool: return not owned.has(b))
	for i in range(out.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: String = out[i]
		out[i] = out[j]
		out[j] = t
	return out.slice(0, CHOICES)


func choose_astra(id: String) -> void:
	if phase != Phase.ASTRA or not offered.has(id): return
	astras.append(id)
	offered = []
	_begin_prep()


func choose_item(id: String) -> void:
	if phase != Phase.ITEM or not offered.has(id): return
	items.append(id)
	offered = []
	_begin_prep()


func choose_blessing(id: String) -> void:
	if phase != Phase.BLESSING or not offered.has(id): return
	blessings.append(id)
	offered = []
	var fx: Dictionary = Db.BLESSINGS[id]["effect"]
	gold += int(fx.get("gold_now", 0))
	life += int(fx.get("life_now", 0))
	_gain_xp(int(fx.get("xp_now", 0)))
	_begin_prep()


## After the victory over Ravana the same heroes may march on, against a host that grows without end.
func march_on() -> bool:
	if phase != Phase.OVER or round_no != Db.MAX_ROUND or life <= 0: return false
	life = maxi(life, Db.ENDLESS_LIFE)
	_begin_prep(true)
	return true


func is_endless() -> bool:
	return round_no > Db.MAX_ROUND


func _begin_prep(onward := false) -> void:
	if onward or round_no != Db.MAX_ROUND: round_no += 1      # a lost final round is fought again
	_gain_xp(Db.XP_PER_ROUND)
	free_rerolls = _effect("free_rerolls")
	_roll_shop(shop_locked)
	shop_locked = false
	phase = Phase.PREP
	_emit_all()


func _set_phase(p: int) -> void:
	phase = p
	phase_changed.emit(phase)
	changed.emit()


func _emit_all() -> void:
	shop_changed.emit()
	roster_changed.emit()
	phase_changed.emit(phase)
	changed.emit()


func _deny(text: String) -> bool:
	message.emit(text)
	return false


# ---------------------------------------------------------------- saving

func save_run() -> void:
	if phase != Phase.PREP: return
	var list: Array = []
	for p: Dictionary in pieces.values():
		list.append({"key": p["key"], "id": p["id"], "star": p["star"], "col": p["cell"].x, "row": p["cell"].y, "slot": p["slot"], "item": p.get("item", "")})
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		_deny("The run could not be saved")
		return
	# 64-bit rng numbers are stored as text: JSON numbers are doubles.
	f.store_string(JSON.stringify({"version": SAVE_VERSION, "round": round_no, "gold": gold, "life": life, "level": level,
		"xp": xp, "shop": shop, "locked": shop_locked, "blessings": blessings, "astras": astras, "items": items, "pieces": list, "streak": streak,
		"free_rerolls": free_rerolls, "rng_seed": str(_rng.seed), "rng_state": str(_rng.state)}))
	f.close()


func has_save() -> bool:
	return not _read_save().is_empty()


func load_run() -> bool:
	var s := _read_save()
	if s.is_empty(): return false
	round_no = s["round"]
	gold = s["gold"]
	life = s["life"]
	level = s["level"]
	xp = s["xp"]
	streak = s["streak"]
	free_rerolls = s["free_rerolls"]
	shop = s["shop"]
	shop_locked = s["locked"]
	blessings = s["blessings"]
	astras = s["astras"]
	items = s["items"]
	duel = false
	pieces = s["pieces"]
	pool = s["pool"]
	_next_key = s["next_key"]
	_rng.seed = s["rng_seed"]
	_rng.state = s["rng_state"]
	offered = []
	last_result = {}
	phase = Phase.PREP
	_emit_all()
	return true


## Reads and fully checks the save. Returns {} unless every field is usable, so a bad file changes nothing.
func _read_save() -> Dictionary:
	if not FileAccess.file_exists(save_path): return {}
	var bytes := FileAccess.get_file_as_bytes(save_path)
	if bytes.is_empty() or bytes.has(0): return {}
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary: return {}
	var d: Dictionary = json.data
	var out := {}
	if _int(d, "version", 0, 1 << 30) != SAVE_VERSION: return {}
	for f: Array in [["round", 1, 1000000], ["gold", 0, 1000000], ["life", 1, 1000000], ["level", 1, Db.MAX_LEVEL],
			["xp", 0, 1000000], ["streak", -10000, 10000], ["free_rerolls", 0, 1000]]:
		var v := _int(d, f[0], f[1], f[2])
		if v == BAD: return {}
		out[f[0]] = v
	if out["level"] < Db.MAX_LEVEL and out["xp"] >= Db.XP_TO_LEVEL[out["level"]]: return {}
	if not d.get("locked") is bool: return {}
	out["locked"] = d["locked"]
	for k: String in ["rng_seed", "rng_state"]:
		if not d.get(k) is String or not (d[k] as String).is_valid_int(): return {}
		out[k] = (d[k] as String).to_int()
	var left := {}
	for id: String in Db.UNITS: left[id] = Db.POOL_COPIES[Db.UNITS[id]["cost"]]
	if not d.get("shop") is Array or (d["shop"] as Array).size() != Db.SHOP_SLOTS: return {}
	for id: Variant in d["shop"]:
		if not id is String or (id != "" and not Db.UNITS.has(id)): return {}
		if id != "": left[id] -= 1
	out["shop"] = d["shop"]
	if not d.get("blessings") is Array: return {}
	var bonus := 0
	var seen := {}
	for b: Variant in d["blessings"]:
		if not b is String or not Db.BLESSINGS.has(b) or seen.has(b): return {}
		seen[b] = true
		bonus += int(Db.BLESSINGS[b]["effect"].get("team_size", 0))
	out["blessings"] = d["blessings"]
	# Saves from before the divine astras have no such list.
	var held: Variant = d.get("astras", [])
	if not held is Array: return {}
	for a: Variant in held:
		if not a is String or not Db.ASTRAS.has(a) or (held as Array).count(a) > 1: return {}
	out["astras"] = held
	var bag: Variant = d.get("items", [])
	if not bag is Array: return {}
	var known := {}
	for i: Variant in bag:
		if not i is String or not Db.ITEMS.has(i) or known.has(i): return {}
		known[i] = true
	out["items"] = bag
	if not d.get("pieces") is Array: return {}
	var ps := {}
	var places := {}
	var top := 0
	var on_board := 0
	for r: Variant in d["pieces"]:
		if not r is Dictionary or not r.get("id") is String or not Db.UNITS.has(r["id"]): return {}
		var key := _int(r, "key", 1, 1 << 40)
		var star := _int(r, "star", 1, Db.MAX_STAR)
		var col := _int(r, "col", -1, Db.BOARD_COLS - 1)
		var row := _int(r, "row", -1, Db.PLAYER_ROWS - 1)
		var slot := _int(r, "slot", -1, Db.BENCH_SLOTS - 1)
		if key == BAD or star == BAD or col == BAD or row == BAD or slot == BAD or ps.has(key): return {}
		if (col < 0) != (row < 0) or (col < 0) == (slot < 0): return {}
		var place := [col, row, slot]
		if places.has(place): return {}
		places[place] = true
		if slot < 0: on_board += 1
		left[r["id"]] -= _copies(star)
		var item: Variant = r.get("item", "")
		if not item is String or (item != "" and (not Db.ITEMS.has(item) or known.has(item))): return {}
		known[item] = true
		ps[key] = {"key": key, "id": r["id"], "star": star, "cell": Vector2i(col, row), "slot": slot, "item": item}
		top = maxi(top, key)
	if on_board > mini(out["level"] + bonus, Db.BOARD_COLS * Db.PLAYER_ROWS): return {}
	for id: String in left:
		if left[id] < 0: return {}
	out["pieces"] = ps
	out["pool"] = left
	out["next_key"] = top + 1
	return out


const BAD := -(1 << 60)

## Whole number from parsed JSON (which yields floats) within [lo, hi], else BAD.
static func _int(d: Dictionary, k: String, lo: int, hi: int) -> int:
	var v: Variant = d.get(k)
	if not (v is float or v is int): return BAD
	if v is float and (not is_finite(v) or absf(v) > 1e15 or v != floorf(v)): return BAD
	var n := int(v)
	return n if n >= lo and n <= hi else BAD
