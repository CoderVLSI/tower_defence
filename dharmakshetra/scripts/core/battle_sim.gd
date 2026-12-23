class_name BattleSim
extends RefCounted
## Deterministic auto-battle simulation. No nodes, no engine time: same setup + seed = same events.
## Time is counted in whole ticks so results never depend on the frame rate.

const TICK := 0.05
const TIME_LIMIT := 40.0
const OVERTIME := 25.0            # after this all damage ramps up
const OVERTIME_RAMP := 0.20       # extra damage per second of overtime
const MOVE_TIME := 0.40           # seconds per orthogonal cell
const CAST_TIME := 0.50
const LEAP_WINDUP := 0.30
const LEAP_TIME := 0.40
const PROJECTILE_SPEED := 9.0     # cells per second
const MANA_PER_ATTACK := 10
const MANA_PER_HP_LOST := 50.0    # mana for losing 100% of max hp
const MANA_PER_HIT_CAP := 15
const SLOW_FACTOR := 0.6
const BURN_TICKS := 6             # one every 0.5 s = 3 s
const BURN_EVERY := 10            # ticks between burn damage
const REVIVE_HP := 0.30
const CRIT_MULT := 2.0
const BOSS_STUN := 0.5
const TRAIT_STUN := 0.6
const ASTRA_GATHER := 5.0         # seconds before the first divine astra may be invoked
const ASTRA_REST := 8.0           # and between two of them
const ASTRA_TIME := 0.8           # from invocation to impact
const REPATH := 3                 # ticks a blocked unit waits before looking again
const COLS := Db.BOARD_COLS
const ROWS := Db.BOARD_ROWS
const DIRS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
## Self-centred abilities whose shield also covers allies in the radius (see their description in Db).
const VOW_SHIELD: Array[String] = ["bhishma"]

var units: Dictionary = {}        # uid -> unit dictionary (public keys in CONTRACT.md, the rest is internal)
var finished := false
var winner := 1
var time := 0.0

var astras: Array = []            # divine astras the player holds
var spent: Dictionary = {}        # astra id -> true once invoked in this battle

var _astra_at := 0                # tick from which the next astra may be invoked
var _falling := {}                # the astra on its way: {id, at, cells}
var _sky := {}                    # stands in for the attacker when an astra strikes (uid 0)
var _rng := RandomNumberGenerator.new()
var _events: Array = []
var _acc := 0.0
var _now := 0                     # tick counter
var _occ := PackedInt32Array()    # cell index -> uid holding or reserving it (0 = free)
var _pending: Array = []          # projectiles in flight
var _next_uid := 1
var _revives := [0, 0]            # by team
var _duel := false                # two teams of heroes: the clock favours neither


# ---------------------------------------------------------------- setup

## `might`: effects that strengthen the asuras (the endless march).
## With foe_blessings (an Array) the foes are another player's heroes, strengthened by their own traits, items and blessings.
func setup(heroes: Array, foes: Array, blessings: Array, seed_: int, astras_: Array = [], act := 1, foe_blessings: Variant = null, might: Dictionary = {}) -> void:
	units.clear(); _events.clear(); _pending.clear()
	_rng.seed = seed_
	_acc = 0.0; _now = 0; time = 0.0; _next_uid = 1
	finished = false; winner = 1
	_occ.resize(COLS * ROWS); _occ.fill(0)
	_duel = foe_blessings is Array
	_revives = [0, 0]
	var team_fx := _team_fx(heroes, blessings)
	astras = astras_.filter(func(a: String) -> bool: return Db.ASTRAS.has(a))
	spent = {}
	_falling = {}
	_astra_at = _ticks(ASTRA_GATHER)
	_sky = {"uid": 0, "team": 0, "star": act, "spell": 1.0 + team_fx.get("spell", 0.0), "alive": false, "lifesteal": 0.0, "dealt": 0, "healed": 0}
	_spawn_heroes(heroes, 0, team_fx)
	if _duel: _spawn_heroes(foes, 1, _team_fx(foes, foe_blessings))
	else:
		var carried := heroes.filter(func(h: Dictionary) -> bool: return h.get("item", "") != "").size()
		var fx := {"hp": astras.size() * Db.ASTRA_FOE_HP + carried * Db.ITEM_FOE_HP}
		_add_fx(fx, might)
		for f: Dictionary in foes: _spawn(f["id"], 1, f["star"], f["cell"], f.get("key", -1), fx)
	if _count(0) == 0 or _count(1) == 0: _check_end()


## Blessings and those traits that strengthen the whole team.
static func _team_fx(heroes: Array, blessings: Array) -> Dictionary:
	var out := {}
	for b: String in blessings:
		if Db.BLESSINGS.has(b): _add_fx(out, Db.BLESSINGS[b]["effect"])
	var tiers := _trait_fx(heroes)
	for t: String in tiers:
		if Db.TRAITS[t]["all"]: _add_fx(out, tiers[t])
	return out


## trait -> effect of its active tier
static func _trait_fx(heroes: Array) -> Dictionary:
	var out := {}
	var counts := Db.trait_counts(heroes.map(func(h: Dictionary) -> String: return h["id"]))
	for t: String in counts:
		var tier := Db.trait_tier(t, counts[t])
		if tier >= 0: out[t] = Db.TRAITS[t]["tiers"][tier][1]
	return out


func _spawn_heroes(heroes: Array, team: int, team_fx: Dictionary) -> void:
	_revives[team] = int(team_fx.get("revive", 0))
	var tiers := _trait_fx(heroes)
	for h: Dictionary in heroes:
		var fx := team_fx.duplicate()
		for t: String in [Db.UNITS[h["id"]]["origin"], Db.UNITS[h["id"]]["cls"]]:
			if tiers.has(t) and not Db.TRAITS[t]["all"]: _add_fx(fx, tiers[t])
		var item: String = h.get("item", "")
		_add_fx(fx, Db.item_effect(item, h["id"]))
		var uid := _spawn(h["id"], team, h["star"], h["cell"], h.get("key", -1), fx)
		if uid > 0: units[uid]["item"] = item


static func _add_fx(into: Dictionary, fx: Dictionary) -> void:
	for k: String in fx: into[k] = into.get(k, 0) + fx[k]


func _spawn(id: String, team: int, star: int, cell: Vector2i, key: int, fx: Dictionary) -> int:
	if not _inside(cell) or _occ[_idx(cell)] != 0:
		cell = _free_near(cell)
		if cell.x < 0: return 0
	var d := Db.def(id)
	var mult: float = Db.STAR_MULT[clampi(star, 1, Db.MAX_STAR) - 1]
	var uid := _next_uid
	_next_uid += 1
	var max_hp := roundi(d["hp"] * mult * (1.0 + fx.get("hp", 0.0)))
	var max_mana: int = d["mana"]
	units[uid] = {
		"uid": uid, "key": key, "id": id, "team": team, "star": star, "cell": cell,
		"hp": max_hp, "max_hp": max_hp, "shield": 0,
		"mana": mini(max_mana, int(fx.get("mana_start", 0))), "max_mana": max_mana,
		"alive": true, "target": 0,
		# internal
		"atk": d["atk"] * mult * (1.0 + fx.get("atk", 0.0)),
		"aspd": d["aspd"] * (1.0 + fx.get("aspd", 0.0)),
		"range": int(d["range"]),
		"armor": float(d["armor"] + fx.get("armor", 0)), "ward": float(d["ward"] + fx.get("ward", 0)),
		"crit": float(fx.get("crit", 0.0)), "lifesteal": float(fx.get("lifesteal", 0.0)),
		"spell": 1.0 + fx.get("spell", 0.0), "stun_on_hit": float(fx.get("stun_on_hit", 0.0)),
		"boss": bool(d.get("boss", false)), "ab": d["ability"],
		"shot": "astra" if d.get("cls", "") == "astradhari" or id == "mayavi" else "phys",
		"act": "", "act_end": 0, "act_target": 0, "act_cells": [], "act_to": cell, "from": cell,
		"ready": 0, "think": 0, "stun_until": 0, "slow_until": 0, "burns": [],
		"dealt": 0, "healed": 0, "taken": 0, "item": "", "rise": float(fx.get("rise", 0.0)),
	}
	_occ[_idx(cell)] = uid
	var sh: float = fx.get("start_shield", 0.0)
	if sh > 0.0: _give_shield(units[uid], max_hp * sh)
	return uid


# ---------------------------------------------------------------- stepping

func step(dt: float) -> Array:
	_acc += dt
	while not finished and _acc >= TICK - 0.000001:
		_acc -= TICK
		_tick()
	var out := _events
	_events = []
	return out


func _tick() -> void:
	_now += 1
	time = _now * TICK
	if not _pending.is_empty(): _fly()
	if not _falling.is_empty() and _now >= _falling["at"]: _land_astra()
	for uid: int in units.keys():
		var u: Dictionary = units[uid]
		if u["alive"] and not (u["burns"] as Array).is_empty(): _burn(u)
		if u["alive"]: _update(u)
	_check_end()


func _check_end() -> void:
	if finished: return
	var h := _count(0)
	var f := _count(1)
	if h > 0 and f > 0 and time < TIME_LIMIT - 0.0001: return
	finished = true
	winner = 0 if f == 0 and h > 0 else 1
	if _duel and h > 0 and f > 0: winner = 0 if _vigour(0) >= _vigour(1) else 1
	_events.append({"t": "end", "winner": winner})


## Health left, as a share of the whole team's.
func _vigour(team: int) -> float:
	var hp := 0.0
	var full := 1.0
	for u: Dictionary in units.values():
		if u["team"] != team: continue
		hp += u["hp"]
		full += u["max_hp"]
	return hp / full


func _count(team: int) -> int:
	var n := 0
	for u: Dictionary in units.values():
		if u["alive"] and u["team"] == team: n += 1
	return n


func _update(u: Dictionary) -> void:
	var act: String = u["act"]
	if act != "":
		if _now < u["act_end"]: return
		u["act"] = ""
		match act:
			"move": _arrive(u)
			"attack": _release_attack(u)
			"cast": _resolve_cast(u)
			"leap_windup":
				u["act"] = "leap"
				u["from"] = u["cell"]
				u["cell"] = u["act_to"]
				u["act_end"] = _now + _ticks(LEAP_TIME)
				_events.append({"t": "leap", "uid": u["uid"], "from": u["from"], "to": u["cell"], "dur": LEAP_TIME})
				return
			"leap":
				_arrive(u)
				_area_hit(u)
	if not u["alive"] or _now < u["stun_until"] or _now < u["think"]: return
	if u["mana"] >= u["max_mana"] and _try_cast(u): return
	var tgt: Dictionary = units.get(u["target"], {})
	if tgt.is_empty() or not tgt["alive"]:
		u["target"] = 0
		tgt = {}
	if not tgt.is_empty() and _cheb(u["cell"], tgt["cell"]) <= u["range"]:
		if _now >= u["ready"]: _start_attack(u, tgt)
		return
	_advance(u, tgt)


# ---------------------------------------------------------------- movement

## One BFS over free cells from u. Finds the closest cell from which the wanted target (or, failing
## that, any enemy) can be attacked, and takes one step along the way.
func _advance(u: Dictionary, tgt: Dictionary) -> void:
	var foes: Array = _enemies(u)
	if foes.is_empty(): return
	var start: Vector2i = u["cell"]
	var rng_: int = u["range"]
	if tgt.is_empty():
		var near := _nearest_in_range(u, foes)
		if near != 0:
			u["target"] = near
			if _now >= u["ready"]: _start_attack(u, units[near])
			return
	var prev := PackedInt32Array()
	prev.resize(COLS * ROWS); prev.fill(-1)
	var first := _idx(start)
	prev[first] = first
	var queue: Array[Vector2i] = [start]
	var fwd := 1 if u["team"] == 0 else -1
	var goal := -1                # reaches the wanted target
	var alt := -1                 # reaches any enemy
	var alt_uid := 0
	var closest := first          # fallback: just get nearer
	var closest_d := 1e9
	for f: Dictionary in foes: closest_d = minf(closest_d, start.distance_squared_to(f["cell"]))
	var head := 0
	while head < queue.size() and goal < 0:
		var c := queue[head]
		head += 1
		if head > 1:
			if not tgt.is_empty() and _cheb(c, tgt["cell"]) <= rng_:
				goal = _idx(c)
				break
			if alt < 0:
				var best := 1e9
				for f: Dictionary in foes:
					var d: float = c.distance_squared_to(f["cell"])
					if _cheb(c, f["cell"]) <= rng_ and d < best:
						best = d; alt = _idx(c); alt_uid = f["uid"]
					if d < closest_d:
						closest_d = d; closest = _idx(c)
				if alt >= 0 and tgt.is_empty(): break
		for dir in DIRS:
			var n := Vector2i(c.x + dir.x, c.y + dir.y * fwd)
			if not _inside(n): continue
			var ni := _idx(n)
			if prev[ni] >= 0 or _occ[ni] != 0: continue
			prev[ni] = _idx(c)
			queue.append(n)
	if goal < 0:
		if alt >= 0:
			goal = alt
			u["target"] = alt_uid
		else:
			# Target cannot be reached at all: fight whoever is already in range, else close the gap.
			var near := _nearest_in_range(u, foes)
			u["target"] = near
			if near != 0:
				if _now >= u["ready"]: _start_attack(u, units[near])
				return
			goal = closest
	if goal == first:
		u["think"] = _now + REPATH
		return
	while prev[goal] != first: goal = prev[goal]
	_move(u, Vector2i(goal % COLS, goal / COLS))


func _move(u: Dictionary, to: Vector2i) -> void:
	var from: Vector2i = u["cell"]
	var secs := MOVE_TIME * (1.4 if from.x != to.x and from.y != to.y else 1.0)
	if _now < u["slow_until"]: secs /= SLOW_FACTOR
	var n := _ticks(secs)
	_occ[_idx(to)] = u["uid"]
	u["from"] = from
	u["cell"] = to
	u["act"] = "move"
	u["act_end"] = _now + n
	_events.append({"t": "move", "uid": u["uid"], "from": from, "to": to, "dur": n * TICK})


func _arrive(u: Dictionary) -> void:
	var fi := _idx(u["from"])
	if u["from"] != u["cell"] and _occ[fi] == u["uid"]: _occ[fi] = 0
	u["from"] = u["cell"]


# ---------------------------------------------------------------- basic attacks

func _start_attack(u: Dictionary, tgt: Dictionary) -> void:
	var speed: float = u["aspd"] * (SLOW_FACTOR if _now < u["slow_until"] else 1.0)
	var period := _ticks(1.0 / speed)
	var wind := clampi(roundi(period * 0.35), 3, 9)
	u["act"] = "attack"
	u["act_target"] = tgt["uid"]
	u["act_end"] = _now + wind
	u["ready"] = _now + period
	_events.append({"t": "attack", "uid": u["uid"], "target": tgt["uid"], "dur": wind * TICK, "ranged": u["range"] > 1})


func _release_attack(u: Dictionary) -> void:
	var tgt: Dictionary = units[u["act_target"]]
	if not tgt["alive"] or _cheb(u["cell"], tgt["cell"]) > u["range"] + 1:
		u["ready"] = _now         # swing found nothing: choose again at once
		return
	u["mana"] = mini(u["max_mana"], u["mana"] + MANA_PER_ATTACK)
	var crit: bool = u["crit"] > 0.0 and _rng.randf() < u["crit"]
	var dmg: float = u["atk"] * (CRIT_MULT if crit else 1.0)
	if u["range"] > 1: _shoot(u, tgt, dmg, "phys", u["shot"], crit, {})
	else: _basic_hit(u, tgt, dmg, crit)


func _basic_hit(u: Dictionary, tgt: Dictionary, dmg: float, crit: bool) -> void:
	_damage(u, tgt, dmg, "phys", crit)
	if tgt["alive"] and u["stun_on_hit"] > 0.0 and _rng.randf() < u["stun_on_hit"]: _stun(tgt, TRAIT_STUN)


func _shoot(u: Dictionary, tgt: Dictionary, dmg: float, kind: String, look: String, crit: bool, ab: Dictionary) -> void:
	var d := Vector2(u["cell"]).distance_to(Vector2(tgt["cell"]))
	var n := _ticks(d / PROJECTILE_SPEED)
	_events.append({"t": "projectile", "uid": u["uid"], "target": tgt["uid"], "dur": n * TICK, "kind": look})
	_pending.append({"at": _now + n, "src": u["uid"], "tgt": tgt["uid"], "dmg": dmg, "kind": kind, "crit": crit, "ab": ab})


func _fly() -> void:
	var still: Array = []
	var landed: Array = []
	for p: Dictionary in _pending:
		if p["at"] <= _now: landed.append(p)
		else: still.append(p)
	_pending = still
	for p: Dictionary in landed:
		var tgt: Dictionary = units[p["tgt"]]
		if not tgt["alive"]: continue
		var src: Dictionary = units[p["src"]]
		if (p["ab"] as Dictionary).is_empty(): _basic_hit(src, tgt, p["dmg"], p["crit"])
		else: _ability_hit(src, tgt, p["ab"])


# ---------------------------------------------------------------- abilities

func _try_cast(u: Dictionary) -> bool:
	var ab: Dictionary = u["ab"]
	var shape: String = ab["shape"]
	var here: Vector2i = u["cell"]
	var foes := _enemies(u)
	if foes.is_empty(): return false
	var cells: Array[Vector2i] = []
	var tgt := 0
	match shape:
		"strike", "aoe", "line", "volley":
			var cur: Dictionary = units.get(u["target"], {})
			if not cur.is_empty() and cur["alive"] and _cheb(here, cur["cell"]) <= u["range"]: tgt = cur["uid"]
			else: tgt = _nearest_in_range(u, foes)
			if tgt == 0: return false
			var at: Vector2i = units[tgt]["cell"]
			match shape:
				"strike": cells = [at]
				"aoe": cells = circle(at, ab["radius"])
				"line": cells = line(here, at, int(ab["length"]))
				"volley":
					for f: Dictionary in _nearest(u, foes, int(ab["count"])): cells.append(f["cell"])
		"self_aoe":
			cells = circle(here, ab["radius"])
			for f: Dictionary in foes:
				if cells.has(f["cell"]): tgt = f["uid"]; break
			if tgt == 0: return false
		"allies":
			cells = circle(here, ab["radius"])
			var hurt := false
			for a: Dictionary in units.values():
				if a["alive"] and a["team"] == u["team"] and a["hp"] < a["max_hp"] and cells.has(a["cell"]): hurt = true; break
			if not hurt: return false
			tgt = u["uid"]
		"summon":
			tgt = u["uid"]
			cells = [here]
		"leap":
			var far := -1.0
			for f: Dictionary in foes:
				var d: float = here.distance_squared_to(f["cell"])
				if d > far: far = d; tgt = f["uid"]
			var land := _landing(u, units[tgt]["cell"])
			_occ[_idx(land)] = u["uid"]
			u["act_to"] = land
			cells = circle(land, ab["radius"])
			var tc: Vector2i = units[tgt]["cell"]
			if _cheb(land, tc) <= 1 and not cells.has(tc): cells.append(tc)
			u["target"] = tgt
	u["mana"] = 0
	u["act_target"] = tgt
	u["act_cells"] = cells
	u["act"] = "leap_windup" if shape == "leap" else "cast"
	var secs := LEAP_WINDUP if shape == "leap" else CAST_TIME
	u["act_end"] = _now + _ticks(secs)
	_events.append({"t": "cast", "uid": u["uid"], "target": tgt, "shape": shape, "cells": cells.duplicate(), "dur": secs})
	return true


func _resolve_cast(u: Dictionary) -> void:
	var ab: Dictionary = u["ab"]
	match ab["shape"]:
		"aoe", "self_aoe", "line": _area_hit(u)
		"strike":
			_self_boons(u, ab)
			var t: Dictionary = units[u["act_target"]]
			if not t["alive"]:
				var near := _nearest(u, _enemies(u), 1)
				if near.is_empty(): return
				t = near[0]
			if u["range"] > 1: _shoot(u, t, 0.0, ab["kind"], ab["kind"], false, ab)
			else: _ability_hit(u, t, ab)
		"volley":
			_self_boons(u, ab)
			for f: Dictionary in _nearest(u, _enemies(u), int(ab["count"])):
				_shoot(u, f, 0.0, ab["kind"], ab["kind"], false, ab)
		"allies":
			var area := circle(u["cell"], ab["radius"])
			for a: Dictionary in units.values():
				if a["alive"] and a["team"] == u["team"] and area.has(a["cell"]): _boon(u, a, ab)
		"summon":
			for i in int(ab["count"]):
				var c := _free_near(u["cell"])
				if c.x < 0: break
				var uid := _spawn(ab["summon"], u["team"], u["star"], c, -1, {})
				_events.append({"t": "summon", "uid": uid})


func _area_hit(u: Dictionary) -> void:
	var ab: Dictionary = u["ab"]
	_self_boons(u, ab)
	var cells: Array = u["act_cells"]
	for f: Dictionary in _enemies(u):
		if f["alive"] and cells.has(f["cell"]): _ability_hit(u, f, ab)


func _ability_hit(u: Dictionary, tgt: Dictionary, ab: Dictionary) -> void:
	var astra: float = u["spell"] if ab["kind"] == "astra" else 1.0
	var p: float = _by_star(ab["power"], u["star"]) * astra
	if p > 0.0: _damage(u, tgt, p, ab["kind"], false)
	if not tgt["alive"]: return
	if ab.get("drain", false): tgt["mana"] = tgt["mana"] / 2 if tgt["boss"] and u["uid"] != 0 else 0      # only a divine astra empties a lord
	if ab.has("stun"): _stun(tgt, ab["stun"])
	if ab.has("slow"):
		var n := _ticks(ab["slow"])
		tgt["slow_until"] = maxi(tgt["slow_until"], _now + n)
		_events.append({"t": "status", "target": tgt["uid"], "status": "slow", "dur": n * TICK})
	if ab.has("burn"):
		# One burn per caster: casting again refreshes it, other casters stack.
		var burns: Array = tgt["burns"]
		for b: Dictionary in burns:
			if b["src"] == u["uid"]: burns.erase(b); break
		burns.append({"src": u["uid"], "left": BURN_TICKS, "next": _now + BURN_EVERY, "dmg": ab["burn"] * astra / BURN_TICKS})
		_events.append({"t": "status", "target": tgt["uid"], "status": "burn", "dur": BURN_TICKS * BURN_EVERY * TICK})


func _self_boons(u: Dictionary, ab: Dictionary) -> void:
	if not ab.has("heal") and not ab.has("shield"): return
	_boon(u, u, ab)
	if VOW_SHIELD.has(u["id"]):
		var area := circle(u["cell"], ab["radius"])
		for a: Dictionary in units.values():
			if a["alive"] and a["team"] == u["team"] and a["uid"] != u["uid"] and area.has(a["cell"]): _boon(u, a, ab)


func _boon(u: Dictionary, a: Dictionary, ab: Dictionary) -> void:
	var astra: float = u["spell"] if ab["kind"] == "astra" else 1.0
	if ab.has("heal"): u["healed"] += _heal(a, _by_star(ab["heal"], u["star"]) * astra)
	if ab.has("shield"): u["healed"] += _give_shield(a, _by_star(ab["shield"], u["star"]) * astra)


static func _by_star(v: Variant, star: int) -> float:
	return float(v[clampi(star, 1, Db.MAX_STAR) - 1]) if v is Array else float(v)


# ---------------------------------------------------------------- divine astras

## 0..1: how far the power for the next astra has gathered.
func astra_charge() -> float:
	var span := _ticks(ASTRA_GATHER if spent.is_empty() else ASTRA_REST)
	return clampf(1.0 - float(_astra_at - _now) / span, 0.0, 1.0)


func can_invoke(id: String) -> bool:
	return not finished and astras.has(id) and not spent.has(id) and _now >= _astra_at


## Called between two steps. Same calls after the same steps = same battle.
func invoke(id: String) -> bool:
	if not can_invoke(id): return false
	spent[id] = true
	_astra_at = _now + _ticks(ASTRA_REST)
	_falling = {"id": id, "at": _now + _ticks(ASTRA_TIME), "cells": _aim(Db.ASTRAS[id])}
	_events.append({"t": "astra", "id": id, "cells": (_falling["cells"] as Array).duplicate(), "dur": ASTRA_TIME})
	return true


func _living(team: int) -> Array:
	return units.values().filter(func(u: Dictionary) -> bool: return u["alive"] and u["team"] == team)


## Cells on which the astra will fall.
func _aim(a: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var foes := _living(1)
	match a["aim"]:
		"mightiest":
			var top := {}
			for f: Dictionary in foes:
				if top.is_empty() or f["hp"] + f["shield"] > top["hp"] + top["shield"]: top = f
			if not top.is_empty(): out.append(top["cell"])
		"cluster":
			var best := -1
			for f: Dictionary in foes:
				var area := circle(f["cell"], a["radius"])
				var n := 0
				for o: Dictionary in foes:
					if area.has(o["cell"]): n += mini(o["hp"] + o["shield"], 3000)
				if n > best:
					best = n
					out = area
		"foes": for f: Dictionary in foes: out.append(f["cell"])
		"heroes": for h: Dictionary in _living(0): out.append(h["cell"])
	return out


func _land_astra() -> void:
	var id: String = _falling["id"]
	var a: Dictionary = Db.ASTRAS[id]
	var cells: Array = _falling["cells"]
	_falling = {}
	var foes := _living(1)
	if a["aim"] in ["mightiest", "cluster"]:
		# Those it was meant for may have moved or fallen: it finds the host again.
		if not foes.any(func(f: Dictionary) -> bool: return cells.has(f["cell"])): cells = _aim(a)
		foes = foes.filter(func(f: Dictionary) -> bool: return cells.has(f["cell"]))
	elif a["aim"] == "foes": cells = _aim(a)
	_events.append({"t": "astra_land", "id": id, "cells": cells.duplicate()})
	if a["aim"] != "heroes":
		for f: Dictionary in foes:
			var extra: float = f["hp"] * a.get("health", 0.0) * (0.5 if f["boss"] else 1.0)
			if extra >= 1.0: _damage(_sky, f, extra * _sky["spell"], a["kind"], false)
			if f["alive"]: _ability_hit(_sky, f, a)
	for f: Dictionary in _living(1):
		if a.has("bane") and (a["bane"] as Dictionary).has(f["id"]):
			_damage(_sky, f, _by_star(a["bane"][f["id"]], _sky["star"]) * _sky["spell"], a["kind"], false)
	for h: Dictionary in _living(0):
		if a.get("cleanse", false):
			h["burns"] = []
			h["slow_until"] = 0
			h["stun_until"] = 0
			_events.append({"t": "cleanse", "target": h["uid"]})
		if a.has("mend"): _heal(h, h["max_hp"] * a["mend"] * _sky["spell"])
		if a.has("guard"): _give_shield(h, h["max_hp"] * a["guard"] * _sky["spell"])


# ---------------------------------------------------------------- effects

func _damage(src: Dictionary, tgt: Dictionary, raw: float, kind: String, crit: bool) -> void:
	var guard: float = tgt["armor"] if kind == "phys" else tgt["ward"]
	var ramp := 1.0 + maxf(0.0, time - OVERTIME) * OVERTIME_RAMP
	var amount := maxi(1, roundi(raw * ramp * 100.0 / (100.0 + maxf(0.0, guard))))
	_events.append({"t": "hit", "uid": src["uid"], "target": tgt["uid"], "amount": amount, "kind": kind, "crit": crit})
	var soaked := mini(amount, tgt["shield"])
	tgt["shield"] -= soaked
	var lost := mini(amount - soaked, tgt["hp"])
	tgt["hp"] -= lost
	src["dealt"] += soaked + lost
	tgt["taken"] += soaked + lost
	var gain := mini(MANA_PER_HIT_CAP, roundi(MANA_PER_HP_LOST * (soaked + lost) / tgt["max_hp"]))
	tgt["mana"] = mini(tgt["max_mana"], tgt["mana"] + gain)
	if src["lifesteal"] > 0.0 and src["alive"]: _heal(src, (soaked + lost) * src["lifesteal"])
	if tgt["hp"] <= 0: _fall(tgt)


func _fall(u: Dictionary) -> void:
	var back: float = u["rise"]
	u["rise"] = 0.0
	if back <= 0.0 and _revives[u["team"]] > 0:
		_revives[u["team"]] -= 1
		back = REVIVE_HP
	if back > 0.0:
		u["hp"] = maxi(1, roundi(u["max_hp"] * back))
		u["burns"] = []
		u["stun_until"] = 0
		u["slow_until"] = 0
		_events.append({"t": "revive", "uid": u["uid"]})
		return
	u["alive"] = false
	u["hp"] = 0
	u["shield"] = 0
	u["act"] = ""
	u["target"] = 0
	u["burns"] = []
	for i in _occ.size():
		if _occ[i] == u["uid"]: _occ[i] = 0
	_events.append({"t": "defeat", "uid": u["uid"]})


func _heal(a: Dictionary, amount: float) -> int:
	var n := mini(roundi(amount), a["max_hp"] - a["hp"])
	if n <= 0: return 0
	a["hp"] += n
	_events.append({"t": "heal", "target": a["uid"], "amount": n})
	return n


func _give_shield(a: Dictionary, amount: float) -> int:
	var n := roundi(amount)
	if n <= 0: return 0
	a["shield"] += n
	_events.append({"t": "shield", "target": a["uid"], "amount": n})
	return n


func _stun(tgt: Dictionary, secs: float) -> void:
	var n := _ticks(secs * (BOSS_STUN if tgt["boss"] else 1.0))
	tgt["stun_until"] = maxi(tgt["stun_until"], _now + n)
	if tgt["act"] == "attack": tgt["act"] = ""          # a stun breaks the swing; casts and moves carry through
	_events.append({"t": "status", "target": tgt["uid"], "status": "stun", "dur": n * TICK})


func _burn(u: Dictionary) -> void:
	for b: Dictionary in (u["burns"] as Array).duplicate():
		if not u["alive"]: return
		if _now < b["next"]: continue
		b["next"] += BURN_EVERY
		b["left"] -= 1
		if b["left"] <= 0: (u["burns"] as Array).erase(b)
		_damage(units.get(b["src"], _sky), u, b["dmg"], "burn", false)


# ---------------------------------------------------------------- geometry and queries

static func _idx(c: Vector2i) -> int:
	return c.y * COLS + c.x


static func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < COLS and c.y < ROWS


static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


static func _ticks(secs: float) -> int:
	return maxi(1, roundi(secs / TICK))


## Board cells whose centre is within `radius` of `c` (straight-line distance).
static func circle(c: Vector2i, radius: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := ceili(radius)
	for y in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var p := Vector2i(x, y)
			if _inside(p) and p.distance_squared_to(c) <= radius * radius + 0.001: out.append(p)
	return out


## Up to `length` board cells starting next to `from`, running through `to`.
static func line(from: Vector2i, to: Vector2i, length: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var d := Vector2(to - from)
	var n := maxf(absf(d.x), absf(d.y))
	if n <= 0.0: return out
	for i in range(1, length + 1):
		var c := from + Vector2i((d * (i / n)).round())
		if not _inside(c): break
		out.append(c)
	return out


func _enemies(u: Dictionary) -> Array:
	var out: Array = []
	for o: Dictionary in units.values():
		if o["alive"] and o["team"] != u["team"]: out.append(o)
	return out


func _nearest_in_range(u: Dictionary, foes: Array) -> int:
	var best := 1 << 30
	var uid := 0
	for f: Dictionary in foes:
		if _cheb(u["cell"], f["cell"]) > u["range"]: continue
		var d: int = (u["cell"] as Vector2i).distance_squared_to(f["cell"])
		if d < best: best = d; uid = f["uid"]
	return uid


func _nearest(u: Dictionary, foes: Array, count: int) -> Array:
	var here: Vector2i = u["cell"]
	var list := foes.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da := here.distance_squared_to(a["cell"])
		var db := here.distance_squared_to(b["cell"])
		return da < db if da != db else a["uid"] < b["uid"])
	return list.slice(0, count)


## Free cell closest to `at`; (-1,-1) when the board is full.
func _free_near(at: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := 1 << 30
	for i in _occ.size():
		if _occ[i] != 0: continue
		var c := Vector2i(i % COLS, i / COLS)
		var d := c.distance_squared_to(at)
		if d < bd: bd = d; best = c
	return best


## Where a leap at `at` comes down: the free cell closest to it, or the unit's own cell if that is no worse.
func _landing(u: Dictionary, at: Vector2i) -> Vector2i:
	var here: Vector2i = u["cell"]
	var c := _free_near(at)
	return here if c.x < 0 or here.distance_squared_to(at) <= c.distance_squared_to(at) else c
