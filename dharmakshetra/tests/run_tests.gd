extends SceneTree
## godot --headless --path . -s tests/run_tests.gd      (exit code 1 on failure)
## ... -- 1/3 runs every third test only, so that three processes can share the work.

## Counts engine and script errors: a test that aborts half-way must fail the run.
class ErrorCounter extends Logger:
	var n := 0
	func _log_error(_f: String, _file: String, _line: int, _code: String, _why: String, _editor: bool, type: int, _bt: Array[ScriptBacktrace]) -> void:
		if type != ERROR_TYPE_WARNING: n += 1

var errors := ErrorCounter.new()
var checks := 0
var fails := 0
var current := ""


func _initialize() -> void:
	OS.add_logger(errors)
	await process_frame                         # sound needs a running tree
	var part := OS.get_cmdline_user_args()[0].split("/") if not OS.get_cmdline_user_args().is_empty() else PackedStringArray(["1", "1"])
	var at := 0
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"):
			at += 1
			if at % int(part[1]) != int(part[0]) % int(part[1]): continue
			current = n
			var before := errors.n
			call(n)
			ok(errors.n == before, "ran without script errors")
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		if fails <= 40: print("FAIL %s: %s" % [current, what])


func near(a: float, b: float, what: String, tol := 1.01) -> void:
	ok(absf(a - b) <= tol, "%s (got %s, want %s)" % [what, a, b])


# ---------------------------------------------------------------- helpers

static func H(id: String, x: int, y: int, star := 1) -> Dictionary:
	return {"id": id, "star": star, "cell": Vector2i(x, y), "key": x + y * 10 + 1}


static func F(id: String, x: int, y: int, star := 1) -> Dictionary:
	return {"id": id, "star": star, "cell": Vector2i(x, y), "key": -1}


func make(heroes: Array, foes: Array, bl: Array = [], seed_ := 7) -> BattleSim:
	var s := BattleSim.new()
	s.setup(heroes, foes, bl, seed_)
	return s


func unit(s: BattleSim, id: String, nth := 0) -> Dictionary:
	for u: Dictionary in s.units.values():
		if u["id"] == id:
			if nth == 0: return u
			nth -= 1
	return {}


## Turns a unit into a passive punching bag.
func dummy(u: Dictionary, hp := 100000) -> void:
	u["max_hp"] = hp
	u["hp"] = hp
	u["atk"] = 0.0
	u["think"] = 1 << 30
	u["armor"] = 0.0
	u["ward"] = 0.0
	u["ready"] = 1 << 30
	u["max_mana"] = 1 << 30


func run_for(s: BattleSim, secs: float) -> Array:
	var ev: Array = []
	for i in roundi(secs / 0.05): ev.append_array(s.step(0.05))
	return ev


func pick(ev: Array, t: String) -> Array:
	return ev.filter(func(e: Dictionary) -> bool: return e["t"] == t)


## Caster `id` with full mana against dummies at `cells`; returns [sim, events of the first cast's hits].
func cast(id: String, at: Vector2i, cells: Array, star := 1, secs := 1.6) -> Array:
	var foes: Array = cells.map(func(c: Vector2i) -> Dictionary: return F("danava", c.x, c.y))
	var s := make([H(id, at.x, at.y, star)], foes)
	for u: Dictionary in s.units.values():
		if u["team"] == 1: dummy(u)
	var c := unit(s, id)
	c["mana"] = c["max_mana"]
	c["ready"] = 1 << 30          # no basic attacks
	return [s, run_for(s, secs), c]


func hit_uids(ev: Array, kinds := ["phys", "astra"]) -> Array:
	var out: Array = []
	for e: Dictionary in pick(ev, "hit"):
		if kinds.has(e["kind"]) and not out.has(e["target"]): out.append(e["target"])
	out.sort()
	return out


func random_team(r: RandomNumberGenerator, n: int, heroes: bool) -> Array:
	var ids: Array = Db.UNITS.keys() if heroes else Db.ENEMIES.keys()
	var cells: Array = []
	for y in range(0 if heroes else 4, 4 if heroes else 8):
		for x in 6: cells.append(Vector2i(x, y))
	var out: Array = []
	for i in n:
		var c: Vector2i = cells.pop_at(r.randi_range(0, cells.size() - 1))
		out.append({"id": ids[r.randi_range(0, ids.size() - 1)], "star": r.randi_range(1, 3), "cell": c, "key": i if heroes else -1})
	return out


# ---------------------------------------------------------------- simulation

func test_deterministic_and_frame_rate_independent() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 12:
		var a := random_team(r, 7, true)
		var b := random_team(r, 7, false)
		var logs: Array = []
		for dt: float in [0.05, 0.05, 1.0 / 60.0, 0.33]:
			var s := make(a, b, ["shiva", "kartikeya"], 99 + i)
			var ev: Array = []
			while not s.finished: ev.append_array(s.step(dt))
			logs.append(JSON.stringify(ev))
		ok(logs[0] == logs[1] and logs[0] == logs[2] and logs[0] == logs[3], "same log, battle %d" % i)


func test_invariants_in_random_battles() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for i in 60:
		var s := make(random_team(r, r.randi_range(1, 12), true), random_team(r, r.randi_range(1, 12), false), ["shiva"] if i % 2 else [], i)
		var fallen := {}
		var ends := 0
		var bad := ""
		while not s.finished:
			for e: Dictionary in s.step(0.05):
				match e["t"]:
					"defeat":
						if fallen.has(e["uid"]): bad = "fell twice"
						fallen[e["uid"]] = true
					"attack", "cast", "move", "leap":
						if fallen.has(e["uid"]): bad = "fallen unit acts: " + e["t"]
						if e["dur"] <= 0.0: bad = "dur"
					"hit":
						if e["amount"] < 1: bad = "amount"
						if not s.units.has(e["uid"]): bad = "hit without source"
					"end": ends += 1
			var cells := {}
			for u: Dictionary in s.units.values():
				if u["hp"] < 0 or u["hp"] > u["max_hp"] or u["mana"] > u["max_mana"] or u["shield"] < 0: bad = "stats out of range"
				if not u["alive"]:
					if u["hp"] != 0: bad = "fallen with hp"
					continue
				if cells.has(u["cell"]): bad = "two units in one cell"
				cells[u["cell"]] = true
				if s._occ[BattleSim._idx(u["cell"])] != u["uid"]: bad = "occupancy"
			for o in s._occ:
				if o != 0 and not s.units[o]["alive"]: bad = "ghost reservation"
		ok(bad == "", "battle %d: %s" % [i, bad])
		ok(ends == 1 and s.time <= 40.01, "one end event within the limit")
		ok(s.step(1.0).is_empty(), "silent after the end")
		var alive: Array = [0, 0]
		for u: Dictionary in s.units.values(): alive[u["team"]] += int(u["alive"])
		ok(s.winner == (0 if alive[1] == 0 and alive[0] > 0 else 1), "winner matches survivors")


func test_time_limit_goes_to_foes() -> void:
	var s := make([H("nakula", 0, 0)], [F("danava", 5, 7)])
	for u: Dictionary in s.units.values(): dummy(u)
	var ev := run_for(s, 41.0)
	ok(s.finished and s.winner == 1 and absf(s.time - 40.0) < 0.01, "stops at 40 s")
	ok(ev[-1] == {"t": "end", "winner": 1}, "end is last")


func test_target_kept_and_paths_around_walls() -> void:
	# A wall of dummies with one gap: the melee hero must walk round to its target.
	var foes: Array = [F("danava", 0, 7)]
	var s := make([H("nakula", 0, 0)], foes)
	var allies: Array = []
	for x in 5: allies.append(H("bhima", x, 3))
	s = make([H("nakula", 0, 0)] + allies, foes)
	for u: Dictionary in s.units.values():
		if u["id"] != "nakula": dummy(u)
	run_for(s, 10.0)
	var n := unit(s, "nakula")
	ok(BattleSim._cheb(n["cell"], Vector2i(0, 7)) <= 1, "reached the target through the gap")
	s = make([H("nakula", 2, 3)], [F("danava", 2, 4), F("danava", 3, 4)])
	for i in 2: dummy(unit(s, "danava", i))
	var first := {}
	for e: Dictionary in pick(run_for(s, 8.0), "attack"): first[e["target"]] = true
	ok(first.size() == 1, "keeps its target")


func test_death_mid_windup_cancels() -> void:
	var s := make([H("bhima", 2, 3)], [F("danava", 2, 4)])
	var b := unit(s, "bhima")
	dummy(unit(s, "danava"))
	var ev: Array = []
	while pick(ev, "attack").is_empty(): ev = s.step(0.05)
	b["hp"] = 1
	s._damage(unit(s, "danava"), b, 50.0, "phys", false)
	ev = run_for(s, 0.5)
	ok(pick(ev, "hit").filter(func(e: Dictionary) -> bool: return e["uid"] == b["uid"]).is_empty(), "no hit after falling")


func test_armor_crit_mana() -> void:
	var s := make([H("nakula", 2, 3)], [F("danava", 2, 4)])
	var d := unit(s, "danava")
	var n := unit(s, "nakula")
	dummy(d)
	d["armor"] = 100.0
	var hits := pick(run_for(s, 0.8), "hit")
	near(hits[0]["amount"], 26.0, "armor 100 halves")
	ok(n["mana"] == 10, "10 mana per attack")
	n["crit"] = 1.0
	hits = pick(run_for(s, 1.3), "hit")
	ok(hits[0]["crit"], "crit flag")
	near(hits[0]["amount"], 52.0, "crit doubles")
	var before: int = n["mana"]
	n["max_hp"] = 1000; n["hp"] = 1000; n["ward"] = 100.0
	s._damage(d, n, 200.0, "astra", false)
	ok(n["hp"] == 900, "ward 100 halves astra")
	ok(n["mana"] == before + 5, "mana from damage taken")
	n["shield"] = 60
	s._damage(d, n, 200.0, "astra", false)
	ok(n["shield"] == 0 and n["hp"] == 860, "shield soaks first")


func test_ranged_projectile_order() -> void:
	var s := make([H("eklavya", 2, 3)], [F("danava", 2, 6)])
	dummy(unit(s, "danava"))
	var ev := run_for(s, 1.2)
	var order: Array = ev.map(func(e: Dictionary) -> String: return e["t"])
	ok(order.slice(0, 3) == ["attack", "projectile", "hit"], "attack, projectile, hit: %s" % [order])
	ok(ev[0]["ranged"], "ranged flag")


func test_shape_strike() -> void:
	var r := cast("karna", Vector2i(2, 3), [Vector2i(2, 5), Vector2i(3, 5)])
	ok(hit_uids(r[1]).size() == 1, "one target")
	near(pick(r[1], "hit")[0]["amount"], Db.UNITS["karna"]["ability"]["power"][0], "power")
	ok(pick(r[1], "status")[0]["status"] == "stun", "stuns")
	ok(pick(r[1], "cast")[0]["shape"] == "strike" and pick(r[1], "projectile").size() == 1, "events")


func test_shape_aoe() -> void:
	var r := cast("nila", Vector2i(2, 2), [Vector2i(2, 4), Vector2i(2, 5), Vector2i(3, 5), Vector2i(1, 4)])
	ok(hit_uids(r[1]).size() == 3, "radius 1.2 reaches orthogonal neighbours only")
	var burn: Array = pick(run_for(r[0], 4.0), "hit") + pick(r[1], "hit")
	var total := 0
	for e: Dictionary in burn:
		if e["kind"] == "burn" and e["target"] == unit(r[0], "danava")["uid"]: total += e["amount"]
	near(total, Db.UNITS["nila"]["ability"]["burn"], "burn total", 4.0)
	r = cast("agastya", Vector2i(2, 2), [Vector2i(2, 4), Vector2i(4, 5), Vector2i(4, 6)])
	ok(hit_uids(r[1]).size() == 2, "radius 2.6")
	ok(pick(r[1], "status").all(func(e: Dictionary) -> bool: return e["status"] == "slow"), "slow")


func test_shape_self_aoe() -> void:
	var r := cast("angada", Vector2i(2, 3), [Vector2i(2, 4), Vector2i(3, 4), Vector2i(2, 5)])
	ok(hit_uids(r[1]).size() == 2, "adjacent only")
	ok(pick(r[1], "shield")[0]["amount"] == Db.UNITS["angada"]["ability"]["shield"][0], "shield")
	ok(pick(r[1], "status").size() == 2, "stuns both")
	# Bhishma's vow covers allies too.
	var s := make([H("bhishma", 2, 3), H("nila", 2, 2), H("nila", 5, 0)], [F("danava", 2, 4)])
	dummy(unit(s, "danava"))
	var b := unit(s, "bhishma")
	b["mana"] = b["max_mana"]
	run_for(s, 0.7)
	ok(b["shield"] > 0 and unit(s, "nila")["shield"] > 0 and unit(s, "nila", 1)["shield"] == 0, "vow shields allies in reach")


func test_shape_line() -> void:
	var r := cast("drona", Vector2i(2, 2), [Vector2i(2, 4), Vector2i(2, 6), Vector2i(2, 7), Vector2i(3, 4)])
	ok(hit_uids(r[1]).size() == 3, "whole column")
	ok(BattleSim.line(Vector2i(0, 0), Vector2i(2, 2), 7) == [Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3), Vector2i(4, 4), Vector2i(5, 5)], "diagonal, clipped")
	ok(BattleSim.line(Vector2i(0, 0), Vector2i(0, 1), 3).size() == 3, "length")


func test_shape_volley() -> void:
	var cells: Array = [Vector2i(0, 7), Vector2i(5, 7), Vector2i(2, 4), Vector2i(2, 5), Vector2i(3, 4)]
	var r := cast("eklavya", Vector2i(2, 3), cells)
	ok(hit_uids(r[1]).size() == 3, "3 of 5")
	ok(not hit_uids(r[1]).has(unit(r[0], "danava")["uid"]), "nearest only")
	r = cast("arjuna", Vector2i(2, 3), cells)
	ok(hit_uids(r[1]).size() == 5, "Arjuna: 5")


func test_shape_leap() -> void:
	var ring: Array = [Vector2i(2, 4), Vector2i(5, 7), Vector2i(4, 7), Vector2i(4, 6)]
	var r := cast("abhimanyu", Vector2i(2, 3), ring)
	var leaps := pick(r[1], "leap")
	ok(leaps.size() == 1, "leaps")
	ok(leaps[0]["to"] == Vector2i(5, 6), "lands on the free cell beside the farthest foe: %s" % leaps[0]["to"])
	ok(hit_uids(r[1]).size() == 3, "hits around the landing")
	ok(r[2]["cell"] == Vector2i(5, 6) and r[0]._occ.count(r[2]["uid"]) == 1, "old cell released")


func test_shape_allies() -> void:
	var s := make([H("jambavan", 2, 2), H("nila", 2, 1), H("bhima", 5, 0)], [F("danava", 0, 7)])
	dummy(unit(s, "danava"))
	for id: String in ["nila", "bhima", "jambavan"]: unit(s, id)["hp"] = 100; unit(s, id)["think"] = 1 << 30
	var j := unit(s, "jambavan")
	j["think"] = 0
	j["mana"] = j["max_mana"]
	var ev := run_for(s, 0.7)
	var h: int = Db.UNITS["jambavan"]["ability"]["heal"][0]
	ok(unit(s, "nila")["hp"] == 100 + h and j["hp"] == 100 + h, "heals self and near ally")
	ok(unit(s, "bhima")["hp"] == 100, "far ally untouched")
	ok(unit(s, "nila")["shield"] > 0 and pick(ev, "heal").size() == 2, "shield and events")


func test_shape_summon() -> void:
	var s := make([H("bhima", 0, 0)], [F("mayavi", 3, 7, 2)])
	var m := unit(s, "mayavi")
	m["ab"] = {"shape": "summon", "summon": "pishacha", "count": 2, "power": 0, "kind": "astra"}
	m["mana"] = m["max_mana"]
	var ev := run_for(s, 0.7)
	ok(pick(ev, "summon").size() == 2 and s.units.size() == 4, "two arrive")
	ok(unit(s, "pishacha")["star"] == 2 and unit(s, "pishacha")["team"] == 1, "caster's star and team")


func test_stun_slow_boss() -> void:
	var s := make([H("nakula", 2, 3)], [F("danava", 2, 4), F("ravana", 3, 4)])
	s._stun(unit(s, "danava"), 1.0)
	s._stun(unit(s, "ravana"), 1.0)
	var st := pick(s.step(0.0), "status")
	near(st[0]["dur"], 1.0, "full stun", 0.01)
	near(st[1]["dur"], 0.5, "half on bosses", 0.01)
	var acts := pick(run_for(s, 0.9), "attack").filter(func(e: Dictionary) -> bool: return e["uid"] == unit(s, "danava")["uid"])
	ok(acts.is_empty(), "stunned unit does not act")
	var n: Array = []
	for slow: bool in [false, true]:
		s = make([H("nakula", 2, 3)], [F("danava", 2, 4)])
		dummy(unit(s, "danava"))
		if slow: unit(s, "nakula")["slow_until"] = 1 << 30
		unit(s, "nakula")["max_mana"] = 1 << 30
		n.append(pick(run_for(s, 12.0), "attack").size())
	ok(n[1] < n[0] * 0.7, "slow reduces attack rate %s" % [n])


# ---------------------------------------------------------------- traits and blessings

## A lone unit's stats compared with the same unit in a team where the trait tier is active.
func stat(team: Array, id: String, k: String, bl: Array = []) -> float:
	var hs: Array = []
	for i in team.size(): hs.append(H(team[i], i % 6, i / 6))
	return float(unit(make(hs, [F("danava", 0, 7)], bl), id)[k])


func test_traits() -> void:
	var by := {}
	for id: String in Db.UNITS:
		for t: String in [Db.UNITS[id]["origin"], Db.UNITS[id]["cls"]]: by.get_or_add(t, []).append(id)
	var keys := {"atk": "atk", "hp": "max_hp", "aspd": "aspd", "armor": "armor", "ward": "ward", "lifesteal": "lifesteal",
		"crit": "crit", "spell": "spell", "mana_start": "mana", "start_shield": "shield", "stun_on_hit": "stun_on_hit"}
	for t: String in Db.TRAITS:
		var tr: Dictionary = Db.TRAITS[t]
		for i in tr["tiers"].size():
			var need: int = tr["tiers"][i][0]
			ok(by[t].size() >= need, "%s tier %d can be reached" % [t, i])
			var team: Array = by[t].slice(0, need)
			var id: String = team[0]
			# Expected totals from every trait the team happens to activate.
			var counts := Db.trait_counts(team)
			var want := {}
			for o: String in counts:
				var tier := Db.trait_tier(o, counts[o])
				if tier < 0 or not (Db.TRAITS[o]["all"] or Db.UNITS[id]["origin"] == o or Db.UNITS[id]["cls"] == o): continue
				var fx: Dictionary = Db.TRAITS[o]["tiers"][tier][1]
				for k: String in fx: want[k] = want.get(k, 0.0) + fx[k]
			for k: String in tr["tiers"][i][1]:
				ok(keys.has(k), "known effect " + k)
				var base := stat([id], id, keys[k])
				var got := stat(team, id, keys[k])
				var w: float = want[k]
				match k:
					"atk", "hp", "aspd": near(got, base * (1.0 + w), "%s %s" % [t, k])
					"start_shield": near(got, stat(team, id, "max_hp") * w, "%s %s" % [t, k])
					"spell": near(got, 1.0 + w, "%s %s" % [t, k], 0.001)
					_: near(got, base + w, "%s %s" % [t, k], 0.001)
	ok(stat(["nakula", "nakula"], "nakula", "shield") == 0.0, "duplicates count once")
	ok(stat(["nakula", "bhima", "nila"], "nila", "atk") > stat(["nila"], "nila", "atk"), "team-wide trait reaches others")
	ok(stat(["angada", "jambavan", "nakula"], "nakula", "aspd") == stat(["nakula"], "nakula", "aspd"), "own-members trait does not")


func test_trait_effects_in_battle() -> void:
	# lifesteal
	var s := make([H("eklavya", 2, 3), H("jatayu", 0, 0)], [F("danava", 2, 5)])
	dummy(unit(s, "danava"))
	unit(s, "eklavya")["hp"] = 100
	ok(pick(run_for(s, 2.0), "heal").size() > 0 and unit(s, "eklavya")["hp"] > 100, "lifesteal heals")
	# crit rate and stun on hit
	s = make([H("arjuna", 2, 3), H("eklavya", 3, 3)], [F("danava", 2, 5)])
	dummy(unit(s, "danava"), 100000000)
	unit(s, "arjuna")["max_mana"] = 1 << 30
	unit(s, "eklavya")["max_mana"] = 1 << 30
	var hits := pick(run_for(s, 39.0), "hit")
	var crits := hits.filter(func(e: Dictionary) -> bool: return e["crit"]).size()
	var want: float = Db.TRAITS["dhanurdhara"]["tiers"][0][1]["crit"]
	near(float(crits) / hits.size(), want, "crit rate", 0.15)
	s = make([H("angada", 2, 3), H("bhima", 3, 3)], [F("danava", 2, 4)])
	unit(s, "angada")["stun_on_hit"] = 1.0
	dummy(unit(s, "danava"))
	ok(pick(run_for(s, 1.0), "status").size() > 0, "stun on hit")
	# spell power scales astra only
	var r := cast("nila", Vector2i(2, 2), [Vector2i(2, 4)])
	r[2]["spell"] = 2.0
	r[2]["mana"] = r[2]["max_mana"]
	var p: int = Db.UNITS["nila"]["ability"]["power"][0]
	near(pick(run_for(r[0], 1.0), "hit").filter(func(e: Dictionary) -> bool: return e["kind"] == "astra")[0]["amount"], p * 2, "spell on astra")
	r = cast("eklavya", Vector2i(2, 2), [Vector2i(2, 4)])
	r[2]["spell"] = 2.0
	r[2]["mana"] = r[2]["max_mana"]
	near(pick(run_for(r[0], 1.4), "hit")[0]["amount"], Db.UNITS["eklavya"]["ability"]["power"][0], "not on phys")


func test_new_heroes() -> void:
	var r := cast("shikhandi", Vector2i(2, 3), [Vector2i(2, 5), Vector2i(3, 5)])
	ok(hit_uids(r[1]).size() == 1, "Shikhandi strikes one")
	var s: BattleSim = make([H("shikhandi", 2, 3)], [F("danava", 2, 5), F("kumbhakarna", 3, 6)])
	var a := unit(s, "shikhandi")
	for id: String in ["danava", "kumbhakarna"]:
		unit(s, id)["mana"] = 60; unit(s, id)["hp"] = 90000; unit(s, id)["max_hp"] = 90000
		s._ability_hit(a, unit(s, id), a["ab"])
	ok(unit(s, "danava")["mana"] == 0, "a foe's mana is emptied")
	ok(absi(unit(s, "kumbhakarna")["mana"] - 30) <= 1, "a lord keeps half")
	r = cast("sugriva", Vector2i(2, 3), [Vector2i(2, 4), Vector2i(2, 5), Vector2i(2, 6), Vector2i(4, 5)])
	ok(hit_uids(r[1]).size() == 3 and pick(r[1], "status").size() == 3, "Sugriva's tree strikes the line and stuns")
	r = cast("ghatotkacha", Vector2i(2, 3), [Vector2i(2, 4), Vector2i(5, 7), Vector2i(4, 7), Vector2i(4, 6)])
	ok(pick(r[1], "leap").size() == 1 and hit_uids(r[1]).size() == 3, "Ghatotkacha falls on the back line")


func test_endless() -> void:
	for n in range(1, 400):
		if n <= 15: ok(Db.foe_might(n).is_empty() and Db.wave(n) == Db.WAVES[n], "campaign unchanged")
		elif n < 40:
			var cells := {}
			for w: Array in Db.wave(n):
				cells[Vector2i(w[2], w[3])] = true
				ok(Db.ENEMIES.has(w[0]) and w[1] in [1, 2, 3] and w[2] in range(6) and w[3] in range(4, 8), "wave %d" % n)
			ok(cells.size() == Db.wave(n).size(), "no two on one cell in %d" % n)
			ok(Db.foe_might(n)["hp"] > Db.foe_might(n - 1).get("hp", 0.0), "grows")
		if Db.scene_number(n) < 1 or Db.scene_number(n) > 3 or Db.act_number(n) != (3 if n > 10 else Db.scene_number(n)): ok(false, "act of %d" % n)
	ok(Db.scene_number(16) == 1 and Db.scene_number(21) == 2 and Db.scene_number(30) == 3 and Db.scene_number(31) == 1, "scenery turns")
	var plain := make([H("nakula", 2, 3)], [F("danava", 2, 4)])
	var s := BattleSim.new()
	s.setup([H("nakula", 2, 3)], [F("danava", 2, 4)], [], 1, [], 3, null, {"hp": 1.0, "atk": 0.5})
	near(unit(s, "danava")["max_hp"], unit(plain, "danava")["max_hp"] * 2.0, "might raises health")
	near(unit(s, "danava")["atk"], unit(plain, "danava")["atk"] * 1.5, "and attack")
	near(unit(s, "nakula")["max_hp"], unit(plain, "nakula")["max_hp"], "but not of heroes")
	var r := new_run(12)
	field_one(r)
	ok(not r.march_on(), "not before the victory")
	r.round_no = 15; r.life = 7
	force(r, true); r.next_round()
	ok(r.phase == RunState.Phase.OVER and not FileAccess.file_exists(r.save_path), "the campaign is won")
	ok(r.march_on() and r.round_no == 16 and r.phase == RunState.Phase.PREP and r.life == Db.ENDLESS_LIFE and r.is_endless(), "and goes on")
	ok(not r.march_on(), "only once")
	r.save_run()
	var q := new_run(3)
	ok(q.load_run() and q.round_no == 16 and q.is_endless(), "an endless run is saved")
	q.free()
	var gifts := {}
	while r.round_no < 60:
		var at := r.round_no
		force(r, true); r.next_round()
		if r.phase == RunState.Phase.BLESSING: gifts[at] = "b"; r.choose_blessing(r.offered[0])
		elif r.phase == RunState.Phase.ITEM: gifts[at] = "i"; r.choose_item(r.offered[0])
		if r.phase != RunState.Phase.PREP or r.round_no != at + 1: ok(false, "round %d goes on" % at); break
	ok(gifts.get(17) == "i" and gifts.get(20) == "b" and r.blessings.size() <= Db.BLESSINGS.size(), "gifts on the way %s" % [gifts])
	var code := TeamCode.encode(r.board_pieces(), r.blessings, 15)
	ok(TeamCode.decode(code).get("blessings", []).size() == r.blessings.size(), "its team can be sent to a friend")
	var over: Array = []
	r.run_over.connect(func(w: bool) -> void: over.append(w))
	r.life = 1
	force(r, false); r.next_round()
	ok(over == [false] and r.phase == RunState.Phase.OVER and not r.march_on(), "a fall ends it")
	r.free()


func test_blessings() -> void:
	var one := ["nakula"]
	var fx := func(b: String, k: String) -> float: return Db.BLESSINGS[b]["effect"][k]
	near(stat(one, "nakula", "max_hp", ["hanuman"]), stat(one, "nakula", "max_hp") * (1.0 + fx.call("hanuman", "hp")), "hanuman hp")
	near(stat(one, "nakula", "atk", ["hanuman"]), stat(one, "nakula", "atk") * (1.0 + fx.call("hanuman", "atk")), "hanuman atk")
	near(stat(one, "nakula", "atk", ["durga"]), stat(one, "nakula", "atk") * (1.0 + fx.call("durga", "atk")), "durga")
	near(stat(one, "nakula", "spell", ["saraswati"]), 1.0 + fx.call("saraswati", "spell"), "saraswati", 0.001)
	near(stat(one, "nakula", "shield", ["vishnu"]), stat(one, "nakula", "max_hp") * fx.call("vishnu", "start_shield"), "vishnu")
	near(stat(one, "nakula", "mana", ["surya"]), fx.call("surya", "mana_start"), "surya", 0.001)
	near(stat(one, "nakula", "aspd", ["vayu"]), stat(one, "nakula", "aspd") * (1.0 + fx.call("vayu", "aspd")), "vayu", 0.001)
	near(stat(one, "nakula", "crit", ["kartikeya"]), fx.call("kartikeya", "crit"), "kartikeya", 0.001)
	var s := make([H("nakula", 2, 3), H("nila", 2, 2)], [F("danava", 2, 4)], ["shiva"])
	var n := unit(s, "nakula")
	s._damage(unit(s, "danava"), n, 1e6, "phys", false)
	var ev := s.step(0.0)
	ok(n["alive"] and n["hp"] == roundi(n["max_hp"] * 0.3) and pick(ev, "revive").size() == 1 and pick(ev, "defeat").is_empty(), "shiva: first hero rises")
	s._damage(unit(s, "danava"), n, 1e6, "phys", false)
	ok(not n["alive"], "only once")
	var known := ["atk", "hp", "aspd", "armor", "ward", "lifesteal", "crit", "spell", "mana_start", "start_shield", "stun_on_hit",
		"gold_now", "gold_per_round", "xp_now", "life_now", "free_rerolls", "revive", "team_size"]
	for b: String in Db.BLESSINGS:
		for k: String in Db.BLESSINGS[b]["effect"]: ok(known.has(k), "%s effect %s" % [b, k])


# ---------------------------------------------------------------- divine astras

## A nagasura, two danavas and Kumbhakarna as dummies against two heroes who do nothing.
func sky(id: String, act := 1, bl: Array = []) -> BattleSim:
	var s := BattleSim.new()
	s.setup([H("nakula", 1, 0), H("bhima", 4, 0)], [F("danava", 2, 6), F("danava", 3, 6), F("nagasura", 0, 7), F("kumbhakarna", 5, 7)], bl, 7, [id], act)
	for u: Dictionary in s.units.values(): dummy(u, 20000 if u["id"] == "kumbhakarna" else 10000)
	run_for(s, BattleSim.ASTRA_GATHER)
	return s


func struck(ev: Array, u: Dictionary) -> int:
	var n := 0
	for e: Dictionary in pick(ev, "hit"):
		if e["target"] == u["uid"] and e["kind"] == "astra": n += e["amount"]
	return n


func test_astra_timing() -> void:
	var s := BattleSim.new()
	s.setup([H("nakula", 1, 0)], [F("danava", 2, 7)], [], 7, ["brahmastra", "varunastra", "prajnastra", "nobody"], 1)
	for u: Dictionary in s.units.values(): dummy(u)
	ok(s.astras.size() == 3, "unknown astras are dropped")
	ok(not s.invoke("brahmastra") and s.astra_charge() < 0.05, "power must gather first")
	run_for(s, BattleSim.ASTRA_GATHER)
	ok(s.astra_charge() == 1.0 and not s.invoke("garudastra"), "only astras you hold")
	ok(s.invoke("brahmastra") and not s.invoke("varunastra"), "one at a time")
	var ev := run_for(s, 0.7)
	ok(pick(ev, "astra").size() == 1 and pick(ev, "hit").is_empty(), "announced before it lands")
	ev = run_for(s, 0.2)
	ok(pick(ev, "astra_land").size() == 1 and pick(ev, "hit").size() == 1, "then it lands")
	run_for(s, BattleSim.ASTRA_REST)
	ok(not s.invoke("brahmastra") and s.invoke("varunastra"), "once per battle each")


func test_foes_answer_astras() -> void:
	var hp := func(n: int) -> int:
		var s := BattleSim.new()
		s.setup([H("nakula", 1, 0)], [F("danava", 2, 7)], [], 7, Db.ASTRAS.keys().slice(0, n), 1)
		return unit(s, "danava")["max_hp"]
	near(hp.call(2), hp.call(0) * (1.0 + 2 * Db.ASTRA_FOE_HP), "foes grow hardier with each astra")
	var s := BattleSim.new()
	s.setup([H("nakula", 1, 0)], [F("danava", 2, 7)], [], 7, ["brahmastra"], 1)
	ok(unit(s, "nakula")["max_hp"] == unit(make([H("nakula", 1, 0)], [F("danava", 2, 7)]), "nakula")["max_hp"], "heroes do not")


func test_astra_effects() -> void:
	var hurt := func(id: String, act := 1, bl: Array = []) -> Array:
		var s := sky(id, act, bl)
		for u: Dictionary in s.units.values():
			u["mana"] = 40
			if u["team"] == 0:
				u["hp"] = 4000
				u["slow_until"] = 1 << 29
				u["burns"] = [{"src": 3, "left": 1 << 20, "next": 1 << 29, "dmg": 1.0}]
		ok(s.invoke(id), "invoke " + id)
		return [s, run_for(s, 0.9)]
	var p := func(id: String, act := 0) -> float: return Db.ASTRAS[id]["power"][act]
	var a: Array = hurt.call("brahmastra")
	near(struck(a[1], unit(a[0], "kumbhakarna")), p.call("brahmastra"), "brahmastra finds the mightiest")
	ok(struck(a[1], unit(a[0], "danava")) == 0, "and no one else")
	ok((unit(a[0], "kumbhakarna")["burns"] as Array).size() == 1, "and burns")
	near(-unit(a[0], "kumbhakarna")["hp"] + 20000, p.call("brahmastra"), "health lost")
	ok(run_for(a[0], 1.0).any(func(e: Dictionary) -> bool: return e["t"] == "hit" and e["kind"] == "burn"), "sky fire keeps burning")
	a = hurt.call("brahmastra", 3)
	near(struck(a[1], unit(a[0], "kumbhakarna")), p.call("brahmastra", 2), "grows with the acts")
	a = hurt.call("brahmastra", 1, ["saraswati"])
	near(struck(a[1], unit(a[0], "kumbhakarna")), p.call("brahmastra") * 1.15, "astra power strengthens it")
	a = hurt.call("pashupatastra")
	ok(struck(a[1], unit(a[0], "danava")) > 0 and struck(a[1], unit(a[0], "danava", 1)) > 0, "pashupatastra takes the pair")
	ok(struck(a[1], unit(a[0], "nagasura")) == 0, "not the one far away")
	a = hurt.call("narayanastra")
	near(struck(a[1], unit(a[0], "danava")), p.call("narayanastra") + 10000 * Db.ASTRAS["narayanastra"]["health"], "narayanastra: a share of health on top")
	near(struck(a[1], unit(a[0], "kumbhakarna")), p.call("narayanastra") + 10000 * Db.ASTRAS["narayanastra"]["health"], "half that share on a boss")
	a = hurt.call("varunastra")
	ok(unit(a[0], "danava")["slow_until"] > a[0]._now and unit(a[0], "nakula")["slow_until"] == 0 and (unit(a[0], "nakula")["burns"] as Array).is_empty(), "varunastra slows foes, frees heroes")
	a = hurt.call("vayavyastra")
	ok(unit(a[0], "nagasura")["mana"] == 0 and unit(a[0], "nagasura")["stun_until"] > a[0]._now and unit(a[0], "bhima")["mana"] == 40, "vayavyastra scatters mana")
	a = hurt.call("sammohanastra")
	ok(pick(a[1], "hit").is_empty() and pick(a[1], "status").size() == 4, "sammohanastra: sleep without a wound")
	a = hurt.call("prajnastra")
	near(unit(a[0], "nakula")["hp"], 4000 + 10000 * Db.ASTRAS["prajnastra"]["mend"], "prajnastra mends")
	ok(pick(a[1], "hit").is_empty() and (unit(a[0], "bhima")["burns"] as Array).is_empty(), "and wounds no one")
	a = hurt.call("garudastra")
	near(unit(a[0], "bhima")["shield"], 10000 * Db.ASTRAS["garudastra"]["guard"], "garudastra shields")
	near(struck(a[1], unit(a[0], "nagasura")), Db.ASTRAS["garudastra"]["bane"]["nagasura"][0], "and strikes serpents")
	ok(struck(a[1], unit(a[0], "danava")) == 0, "only serpents")


func test_astras_in_random_battles() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for n in 60:
		var logs: Array = []
		var heroes := random_team(r, r.randi_range(1, 8), true)
		var foes: Array = Db.WAVES[r.randi_range(1, 15)].map(func(w: Array) -> Dictionary: return F(w[0], w[2], w[3], w[1]))
		for step: float in [0.05, 0.5]:
			var s := BattleSim.new()
			s.setup(heroes, foes, [], n, Db.ASTRAS.keys(), 1 + n % 3)
			var ev: Array = []
			while not s.finished:
				ev.append_array(s.step(step))
				if absf(fmod(s.time + 0.001, 0.5)) < 0.01:
					for id: String in Db.ASTRAS: s.invoke(id)
			for u: Dictionary in s.units.values():
				if u["hp"] < 0 or u["hp"] > u["max_hp"] or u["alive"] != (u["hp"] > 0): ok(false, "health of %s: %s" % [u["id"], u["hp"]])
			logs.append(JSON.stringify(ev).hash())
		ok(logs[0] == logs[1], "same battle at any frame rate, %d" % n)


func test_db_consistent() -> void:
	for r in range(1, Db.MAX_ROUND + 1):
		var seen := {}
		for w: Array in Db.WAVES[r]:
			ok(Db.ENEMIES.has(w[0]) and w[1] >= 1 and w[1] <= 3 and w[2] >= 0 and w[2] < 6 and w[3] >= 4 and w[3] < 8, "wave %d %s" % [r, w])
			ok(not seen.has([w[2], w[3]]), "wave %d overlaps" % r)
			seen[[w[2], w[3]]] = true
	for l: int in Db.SHOP_ODDS:
		var sum := 0
		for o: int in Db.SHOP_ODDS[l]: sum += o
		ok(sum == 100, "odds level %d" % l)


# ---------------------------------------------------------------- run

func new_run(seed_ := 3) -> RunState:
	var r := RunState.new()
	r.save_path = "user://test_run_%d.json" % OS.get_process_id()
	r.new_run(seed_)
	return r


## Puts a copy straight into the shop, keeping the pool honest.
func stock(r: RunState, id: String, slot := 0) -> void:
	if r.shop[slot] != "": r.pool[r.shop[slot]] += 1
	r.pool[id] -= 1
	r.shop[slot] = id


func invariants(r: RunState) -> String:
	if r.gold < 0: return "gold below zero"
	var left := {}
	for id: String in Db.UNITS: left[id] = r.pool[id]
	for id: String in r.shop:
		if id != "": left[id] += 1
	var places := {}
	for k: int in r.pieces:
		var p: Dictionary = r.pieces[k]
		if p["key"] != k: return "key mismatch"
		if (p["slot"] >= 0) == (p["cell"] != Vector2i(-1, -1)): return "neither or both places"
		if p["slot"] >= Db.BENCH_SLOTS: return "ghost bench slot"
		if places.has([p["cell"], p["slot"]]): return "two pieces in one place"
		places[[p["cell"], p["slot"]]] = true
		if p["slot"] < 0 and (p["cell"].y > 3 or p["cell"].y < 0 or p["cell"].x < 0 or p["cell"].x > 5): return "outside the player rows"
		left[p["id"]] += int(pow(3, p["star"] - 1))
	for id: String in left:
		if r.pool[id] < 0 or left[id] != Db.POOL_COPIES[Db.UNITS[id]["cost"]]: return "pool of %s" % id
	if r.board_pieces().size() > r.team_size(): return "team too large"
	var trio := {}
	for p: Dictionary in r.pieces.values():
		var t := [p["id"], p["star"]]
		trio[t] = trio.get(t, 0) + 1
		if p["star"] < 3 and trio[t] >= 3: return "unmerged trio"
	return ""


func test_new_run_and_shop() -> void:
	for i in range(1, 60):
		var r := new_run(i)
		var cheap := 0
		var front := false
		for id: String in r.shop:
			if Db.UNITS[id]["cost"] <= Db.START_GOLD: cheap += 1
			front = front or Db.UNITS[id]["range"] == 1
		ok(cheap == 5 and front and invariants(r) == "", "sensible first shop, seed %d" % i)
		r.free()
	var a := new_run(42)
	var b := new_run(42)
	ok(a.shop == b.shop, "seeded shop")
	a.gold = 2
	var old := a.shop.duplicate()
	ok(a.reroll() and a.gold == 0 and not a.reroll(), "reroll costs 2")
	a.gold = 100
	var same := 0
	for i in 5:
		a.reroll()
		same += int(a.shop == old)
	ok(same < 5 and invariants(a) == "", "reroll changes the shop")
	a.free(); b.free()


func test_shop_odds() -> void:
	var r := new_run(9)
	for lv: int in [1, 5, 8]:
		r.level = lv
		var n := [0, 0, 0, 0, 0]
		for i in 1200:
			r._roll_shop()
			for id: String in r.shop: n[Db.UNITS[id]["cost"] - 1] += 1
		for c in 5: near(n[c] / 60.0, Db.SHOP_ODDS[lv][c], "level %d cost %d" % [lv, c + 1], 3.0)
	r.free()


func test_merges() -> void:
	var r := new_run()
	r.gold = 1000
	var seen: Array = []
	r.merged.connect(func(p: Dictionary) -> void: seen.append([p["id"], p["star"]]))
	for i in 2:
		stock(r, "nakula"); r.buy(0)
	var first: int = r.pieces.keys()[0]
	ok(r.move_piece(first, Vector2i(2, 3), -1), "to the board")
	stock(r, "nakula")
	ok(r.buy(0) and r.pieces.size() == 1 and r.pieces[first]["star"] == 2 and r.pieces[first]["cell"] == Vector2i(2, 3), "merges onto the board piece")
	for i in 6:
		stock(r, "nakula"); r.buy(0)
	ok(seen == [["nakula", 2], ["nakula", 2], ["nakula", 2], ["nakula", 3]], "chain merge %s" % [seen])
	ok(r.pieces.size() == 1 and r.pieces[first]["star"] == 3 and invariants(r) == "", "one 3-star piece")
	r.gold = 0
	ok(r.sell(first) and r.gold == Db.sell_value("nakula", 3) and invariants(r) == "" and r.pieces.is_empty(), "sell returns 9 copies")
	r.free()
	# Full bench
	r = new_run()
	r.gold = 1000
	for id: String in ["nakula", "nakula", "nila", "angada", "eklavya", "bhima", "drona"]:
		stock(r, id); r.buy(0)
	stock(r, "karna")
	var g := r.gold
	ok(not r.buy(0) and r.gold == g and r.shop[0] == "karna", "full bench refuses")
	stock(r, "nakula")
	ok(r.buy(0) and r.pieces.size() == 6 and invariants(r) == "", "but completes a merge")
	r.free()


func test_drag_rules() -> void:
	var r := new_run()
	r.gold = 1000
	for id: String in ["nakula", "nila", "bhima"]:
		stock(r, id); r.buy(0)
	var k: Array = r.pieces.keys()
	ok(r.team_size() == 1, "level 1 fields one")
	ok(not r.move_piece(k[0], Vector2i(0, 4), -1) and not r.move_piece(k[0], Vector2i(6, 0), -1) and not r.move_piece(k[0], Vector2i(-1, 2), -1), "rows 0..3 only")
	ok(not r.move_piece(k[0], Vector2i(-1, -1), 7) and not r.move_piece(k[0], Vector2i(-1, -1), -1) and not r.move_piece(k[0], Vector2i(1, 1), 2) and not r.move_piece(999, Vector2i(1, 1), -1), "malformed targets")
	ok(r.move_piece(k[0], Vector2i(1, 1), -1), "bench to board")
	ok(not r.move_piece(k[1], Vector2i(2, 2), -1), "team is full")
	ok(r.move_piece(k[1], Vector2i(1, 1), -1) and r.pieces[k[0]]["slot"] == 1 and r.pieces[k[1]]["cell"] == Vector2i(1, 1), "swap when full")
	ok(r.move_piece(k[1], Vector2i(3, 0), -1), "board to board")
	ok(r.move_piece(k[1], Vector2i(-1, -1), 2) and r.pieces[k[2]]["cell"] == Vector2i(3, 0), "board to occupied bench swaps")
	ok(r.move_piece(k[1], Vector2i(-1, -1), 6), "bench to bench")
	ok(invariants(r) == "", invariants(r))
	r.blessings = ["ganesha"]
	ok(r.team_size() == 2 and r.move_piece(k[1], Vector2i(0, 0), -1), "ganesha adds a place")
	ok(r.active_traits().size() == 4 and r.active_traits()[0]["count"] >= 1, "traits listed")
	r.free()


## Plays the current round, forcing the result.
func force(r: RunState, win: bool) -> void:
	var s := r.start_battle()
	s.finished = true
	s.winner = 0 if win else 1
	for u: Dictionary in s.units.values():
		if (u["team"] == 1) == win: u["alive"] = false
	r.finish_battle(s)


func field_one(r: RunState) -> void:
	stock(r, "nakula")
	r.gold += 1
	r.buy(0)
	r.move_piece(r.pieces.keys()[0], Vector2i(2, 2), -1)


func test_economy_and_rounds() -> void:
	var r := new_run()
	ok(r.start_battle() == null and r.phase == RunState.Phase.PREP, "needs a hero")
	field_one(r)
	r.gold = 37
	force(r, true)
	ok(r.phase == RunState.Phase.RESULT and r.life == Db.START_LIFE and r.streak == 1, "win")
	ok(r.last_result["gold"] == {"base": 3, "interest": 3, "streak": 0, "blessing": 0, "total": 6} and r.gold == 43, "income %s" % [r.last_result])
	ok(not r.buy(1) and not r.reroll() and not r.buy_xp() and not r.sell(1) and r.start_battle() == null, "nothing outside PREP")
	var gifts: Array = []
	r.astra_offered.connect(func(i: Array) -> void: gifts.assign(i))
	r.next_round()
	ok(r.phase == RunState.Phase.ASTRA and gifts.size() == 3 and r.round_no == 1, "astra after round 1")
	r.choose_astra("nobody")
	r.choose_blessing(gifts[0])
	ok(r.phase == RunState.Phase.ASTRA and r.astras.is_empty(), "only from the offer")
	r.choose_astra(gifts[0])
	ok(r.astras == [gifts[0]], "astra kept")
	ok(r.phase == RunState.Phase.PREP and r.round_no == 2 and r.level == 2, "round 2, level 2")
	r.toggle_lock()
	var kept := r.shop.duplicate()
	r.gold = 500
	force(r, true)
	ok(r.last_result["gold"]["interest"] == 5 and r.last_result["gold"]["streak"] == 1, "interest cap and streak")
	var offers: Array = []
	r.blessing_offered.connect(func(i: Array) -> void: offers.assign(i))
	r.next_round()
	ok(r.phase == RunState.Phase.BLESSING and offers.size() == 3 and r.round_no == 2, "blessing after round 2")
	r.choose_blessing("nobody")
	ok(r.phase == RunState.Phase.BLESSING, "only from the offer")
	r.choose_blessing(offers[0])
	ok(r.phase == RunState.Phase.PREP and r.round_no == 3 and r.blessings == [offers[0]] and r.shop == kept and not r.shop_locked, "locked shop kept")
	r.blessings = ["lakshmi"]
	force(r, false)
	ok(r.life < Db.START_LIFE and r.last_result["damage"] == Db.START_LIFE - r.life and r.streak == -1, "loss costs life")
	ok(r.last_result["gold"]["blessing"] == 2, "lakshmi")
	r.next_round()
	ok(r.phase == RunState.Phase.ITEM and r.offered.size() == 3 and r.round_no == 3, "treasure after round 3")
	r.choose_item("nobody")
	ok(r.phase == RunState.Phase.ITEM, "only from the offer")
	var prize: String = r.offered[0]
	r.choose_item(prize)
	ok(r.items == [prize], "treasure kept")
	ok(r.round_no == 4 and r.phase == RunState.Phase.PREP, "advances after a loss")
	while r.round_no < 15:
		force(r, true)
		r.next_round()
		if r.phase == RunState.Phase.BLESSING:
			ok(not r.offered.has("lakshmi"), "never offers an owned blessing")
			r.choose_blessing(r.offered[0])
		elif r.phase == RunState.Phase.ASTRA:
			ok(not r.offered.has(r.astras[0]), "never offers an owned astra")
			r.choose_astra(r.offered[0])
		elif r.phase == RunState.Phase.ITEM:
			ok(not r.offered.has(prize), "never offers an owned treasure")
			r.choose_item(r.offered[0])
	ok(r.items.size() == 4, "treasures %s" % [r.items])
	ok(r.astras.size() == 4, "astras %s" % [r.astras])
	ok(r.blessings.size() == 4, "blessings %s" % [r.blessings])
	var over: Array = []
	r.run_over.connect(func(w: bool) -> void: over.append(w))
	r.life = 90
	force(r, false)
	r.next_round()
	ok(r.round_no == 15 and r.phase == RunState.Phase.PREP and over.is_empty(), "round 15 is fought again")
	force(r, true)
	r.next_round()
	ok(over == [true] and r.phase == RunState.Phase.OVER, "run won")
	r.new_run(4)
	over.clear()
	field_one(r)
	r.life = 1
	force(r, false)
	ok(r.life == 0 and r.phase == RunState.Phase.RESULT, "no life left")
	r.next_round()
	ok(over == [false] and r.phase == RunState.Phase.OVER, "run lost")
	r.free()


func test_items_in_the_run() -> void:
	var r := new_run()
	r.pieces = {}
	for i in 3: r.pieces[i + 1] = {"key": i + 1, "id": "nakula", "star": 1, "cell": Vector2i(i, 0), "slot": -1, "item": ""}
	r.items = ["gada", "mani", "khadga"]
	ok(r.give_item("gada", 1) and r.items == ["mani", "khadga"] and r.carrier("gada")["key"] == 1, "handed out")
	ok(not r.give_item("gada", 1) and not r.give_item("gandiva", 1) and not r.give_item("gada", 9), "refuses nonsense")
	ok(r.give_item("mani", 1) and r.pieces[1]["item"] == "mani" and r.items.has("gada"), "one each: the old one returns")
	ok(r.give_item("mani", 2) and r.pieces[1]["item"] == "" and r.pieces[2]["item"] == "mani", "passes from hero to hero")
	r.stow_item("mani")
	ok(r.pieces[2]["item"] == "" and r.items.size() == 3, "stowed")
	r.give_item("gada", 2)
	r.give_item("khadga", 3)
	near(r.foe_vigour(), 2 * Db.ITEM_FOE_HP, "foes grow only with what is carried", 0.001)
	r._merge("nakula")
	ok(r.pieces.size() == 1 and r.pieces.values()[0]["item"] != "" and r.held_items().size() == 3, "merging loses nothing")
	r.pool["nakula"] = 0
	r.sell(r.pieces.keys()[0])
	ok(r.pieces.is_empty() and r.items.size() == 3, "selling returns it")
	r.free()


func test_items_are_saved() -> void:
	var r := new_run()
	field_one(r)
	r.items = ["gada", "tunira"]
	r.give_item("gada", r.pieces.keys()[0])
	r.save_run()
	r.items = []
	ok(r.load_run() and r.items == ["tunira"] and r.pieces.values()[0]["item"] == "gada", "round trip")
	var text := FileAccess.get_file_as_string(r.save_path)
	var tries := {"no treasures": [func(d: Dictionary) -> void:
			d.erase("items")
			for p: Dictionary in d["pieces"]: p.erase("item"), true],
		"unknown": [func(d: Dictionary) -> void: d["items"] = ["nuke"], false],
		"twice": [func(d: Dictionary) -> void: d["items"] = ["gada"], false],
		"not a list": [func(d: Dictionary) -> void: d["items"] = 4, false],
		"carried nonsense": [func(d: Dictionary) -> void: d["pieces"][0]["item"] = 3, false]}
	for what: String in tries:
		var d: Dictionary = JSON.parse_string(text)
		tries[what][0].call(d)
		var f := FileAccess.open(r.save_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
		ok(r.load_run() == tries[what][1], "save: " + what)
	r.free()


func test_items_in_battle() -> void:
	var with := func(id: String, item: String) -> Dictionary:
		var h := H(id, 1, 0)
		h["item"] = item
		return h
	var plain := make([H("bhima", 1, 0)], [F("danava", 2, 7)])
	var keyed := make([with.call("bhima", "keyura")], [F("danava", 2, 7)])
	near(unit(keyed, "bhima")["max_hp"], unit(plain, "bhima")["max_hp"] * 1.35, "keyura", 2.0)
	near(unit(keyed, "danava")["max_hp"], unit(plain, "danava")["max_hp"] * (1.0 + Db.ITEM_FOE_HP), "the host answers", 2.0)
	var angada := make([with.call("angada", "keyura")], [F("danava", 2, 7)])
	near(unit(angada, "angada")["max_hp"], unit(make([H("angada", 1, 0)], [F("danava", 2, 7)]), "angada")["max_hp"] * 1.525, "its own bearer", 2.0)
	var two := make([with.call("bhima", "keyura"), H("nakula", 3, 0)], [F("danava", 2, 7)])
	near(unit(two, "nakula")["max_hp"], unit(make([H("bhima", 1, 0), H("nakula", 3, 0)], [F("danava", 2, 7)]), "nakula")["max_hp"], "the bearer alone")
	var life := make([with.call("nakula", "sanjivani"), H("bhima", 4, 0)], [F("danava", 2, 7)])
	var n := unit(life, "nakula")
	life._fall(n)
	ok(n["alive"], "sanjivani raises")
	near(n["hp"], n["max_hp"] * 0.35, "with its share of health", 2.0)
	life._fall(n)
	ok(not n["alive"], "only once")
	for id: String in Db.ITEMS:
		ok(UiIcons.ITEM_ICON.has(id) and (Db.ITEMS[id]["bearer"] == "" or Db.UNITS.has(Db.ITEMS[id]["bearer"])), "emblem and bearer of " + id)
		for u: String in Db.UNITS:
			var s := make([with.call(u, id)], [F("danava", 2, 7), F("pishacha", 3, 7)])
			while not s.finished: s.step(0.5)


func some_team(m: RandomNumberGenerator) -> Array:
	var cells := range(24)
	var bag := Db.ITEMS.keys()
	var out: Array = []
	for i in m.randi_range(1, TeamCode.MAX_TEAM):
		var c: int = cells.pop_at(m.randi_range(0, cells.size() - 1))
		out.append({"id": Db.UNITS.keys()[m.randi_range(0, Db.UNITS.size() - 1)], "star": m.randi_range(1, 3), "cell": Vector2i(c % 6, c / 6),
			"item": bag.pop_at(m.randi_range(0, bag.size() - 1)) if m.randf() < 0.4 else ""})
	return out


func test_team_codes() -> void:
	var m := RandomNumberGenerator.new()
	m.seed = 5
	var caught := 0
	for i in 200:
		var team := some_team(m)
		var bl: Array = Db.BLESSINGS.keys().slice(i % 6, i % 6 + i % 5)
		var code := TeamCode.encode(team, bl, 1 + i % 15)
		var d := TeamCode.decode(UiDuel.message(code))
		if d.get("pieces") != team or d.get("blessings") != bl or d.get("round") != 1 + i % 15 or d.get("code") != code: ok(false, "round trip %d" % i)
		if TeamCode.decode("  " + code.to_lower() + "\n") != d: ok(false, "lower case")
		var at := m.randi_range(4, code.length() - 1)
		if code[at] != "-":
			var wrong := code.substr(0, at) + ("7" if code[at] != "7" else "8") + code.substr(at + 1)
			caught += int(TeamCode.decode(wrong).is_empty())
			ok(TeamCode.decode(wrong).is_empty(), "a mistyped letter is noticed")
		ok(TeamCode.decode(code.left(-3)).is_empty(), "a cut code is noticed")
	ok(caught > 100, "tried %d typing errors" % caught)
	for junk: String in ["", "hello", "DK1-", "DK1-00000", "DK1-ILOU0-00000-00000", "DK2-00000-00000-00000"]: ok(TeamCode.decode(junk).is_empty(), "junk '%s'" % junk)
	ok(TeamCode.encode([], [], 3) == "", "no team, no code")


func test_duels() -> void:
	var m := RandomNumberGenerator.new()
	m.seed = 9
	var wins := 0
	for i in 40:
		var a := TeamCode.decode(TeamCode.encode(some_team(m), ["shiva"], 9))
		var b := TeamCode.decode(TeamCode.encode(some_team(m), ["durga", "surya"], 12))
		var ends: Array = []
		for again in 2:
			var r := RunState.new()
			r.save_path = "user://test_duel.json"
			var s := r.start_duel(a, b)
			ok(r.phase == RunState.Phase.BATTLE and s._count(0) == a["pieces"].size() and s._count(1) == b["pieces"].size(), "both teams stand")
			while not s.finished: s.step(0.25)
			ends.append([s.winner, s.time, s._vigour(0), s._vigour(1)])
			r.finish_battle(s)
			ok(r.phase == RunState.Phase.BATTLE, "never enters a campaign")
			r.end_duel()
			r.next_round()
			ok(r.phase == RunState.Phase.RESULT and not FileAccess.file_exists(r.save_path), "ends without a save")
			r.free()
		ok(ends[0] == ends[1], "the same codes, the same battle")
		wins += int(ends[0][0] == 0)
	ok(wins > 5 and wins < 35, "either side can win: %d of 40" % wins)
	var even := TeamCode.decode(TeamCode.encode([{"id": "bhima", "star": 1, "cell": Vector2i(1, 2), "item": "keyura"}], ["durga"], 9))
	var r2 := RunState.new()
	var s2 := r2.start_duel(even, even)
	var u: Array = s2.units.values()
	near(u[0]["max_hp"], u[1]["max_hp"], "both sides get their own blessings and treasures")
	ok(u[1]["cell"] == Vector2i(4, 5), "the friend stands opposite")
	r2.free()


func test_xp_and_run_blessings() -> void:
	var r := new_run()
	r.gold = 1000
	ok(r.buy_xp() and r.level == 2 and r.xp == Db.XP_GAIN - Db.XP_TO_LEVEL[1], "xp carries over")
	for i in 60: r.buy_xp()
	ok(r.level == Db.MAX_LEVEL and not r.buy_xp() and r.gold > 0, "stops at the top level")
	r.new_run(5)
	r.phase = RunState.Phase.BLESSING
	r.offered = ["saraswati"]
	r.choose_blessing("saraswati")
	ok(r.level >= 3, "saraswati grants xp")
	r.free()


func test_save_round_trip() -> void:
	var r := new_run(21)
	for i in 5: r.buy(i)
	r.move_piece(r.pieces.keys()[0], Vector2i(3, 2), -1)
	r.toggle_lock()
	r.streak = -2
	r.blessings = ["vayu"]
	r.astras = ["varunastra", "prajnastra"]
	r.save_run()
	ok(r.has_save(), "saved")
	var q := new_run(99)
	ok(q.load_run(), "loads")
	for k: String in ["round_no", "gold", "life", "level", "xp", "shop", "shop_locked", "blessings", "astras", "pieces", "streak", "pool"]:
		ok(q.get(k) == r.get(k), "%s: %s vs %s" % [k, q.get(k), r.get(k)])
	ok(q.pieces.values()[0]["cell"] is Vector2i and q.pieces.keys()[0] is int and typeof(q.gold) == TYPE_INT, "types")
	q.gold = 50; r.gold = 50
	q.reroll(); r.reroll()
	ok(q.shop == r.shop, "same luck after loading")
	var good := FileAccess.get_file_as_string(r.save_path)
	var before := JSON.stringify([q.gold, q.shop, q.pieces])
	var bad: Array = ["", "{", "[]", "null", "42", "{}", good.left(good.length() / 2), good.replace("\"version\":1", "\"version\":0")]
	var fresh: Dictionary = JSON.parse_string(good)
	for k: String in fresh:
		for v: Variant in [null, "x", -99, 1e300, 2.5, [], {}, [1, 2], [{}], [[]], ["nobody"], ["nakula", 3, null, {}, []], [null, null, null, null, null]]:
			var d := fresh.duplicate(true)
			d[k] = v
			if v is Array and v.is_empty() and k in ["blessings", "astras", "pieces"]: continue
			if v is int and k == "streak" or v is Array and k == "items": continue
			bad.append(JSON.stringify(d))
		var gone := fresh.duplicate(true)
		gone.erase(k)
		if k in ["astras", "items"]: continue              # a save from before the astras: checked below
		bad.append(JSON.stringify(gone))
	for k: String in fresh["pieces"][0]:
		for v: Variant in [null, "x", 99, -5, 1.5, []]:
			var d := fresh.duplicate(true)
			d["pieces"][0][k] = v
			if k == "key" and v is int and v == 99: continue
			bad.append(JSON.stringify(d))
	var old := fresh.duplicate(true)
	old.erase("astras")
	var of := FileAccess.open(r.save_path, FileAccess.WRITE)
	of.store_string(JSON.stringify(old))
	of.close()
	var elder := new_run(5)
	elder.astras = ["brahmastra"]
	ok(elder.load_run() and elder.astras.is_empty() and elder.gold == int(fresh["gold"]), "an older save still loads, without astras")
	elder.free()
	for twice: String in ["varunastra"]: bad.append(good.replace("\"prajnastra\"", "\"%s\"" % twice))
	var refused := 0
	for text: String in bad:
		var f := FileAccess.open(r.save_path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		if not q.load_run() and not q.has_save(): refused += 1
		else: print("accepted: ", text)
	ok(refused == bad.size(), "corrupt files refused %d/%d" % [refused, bad.size()])
	ok(JSON.stringify([q.gold, q.shop, q.pieces]) == before, "and change nothing")
	var f := FileAccess.open(r.save_path, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0, 255, 3, 0, 200, 200]))
	f.close()
	ok(not q.load_run(), "binary junk")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(r.save_path))
	ok(not r.has_save() and not r.load_run(), "no file")
	r.free(); q.free()


func test_random_monkey() -> void:
	var m := RandomNumberGenerator.new()
	var rounds := 0
	var battles := 0
	for run in 25:
		m.seed = run
		var r := new_run(run + 1)
		var bad := ""
		var won_items := 0
		for i in 700:
			if m.randf() < 0.02: r.gold += 30
			match m.randi_range(0, 11):
				0, 1, 2, 3: r.buy(m.randi_range(-1, 5))
				4: r.reroll()
				5: r.buy_xp()
				6: if m.randf() < 0.3 and not r.pieces.is_empty(): r.sell(r.pieces.keys()[m.randi_range(0, r.pieces.size() - 1)])
				7, 8, 9:
					if not r.pieces.is_empty():
						var k: int = r.pieces.keys()[m.randi_range(0, r.pieces.size() - 1)]
						if m.randf() < 0.7: r.move_piece(k, Vector2i(m.randi_range(-1, 6), m.randi_range(-1, 4)), -1)
						else: r.move_piece(k, Vector2i(-1, -1), m.randi_range(-1, 7))
				10: r.toggle_lock()
				11:
					if m.randf() < 0.3:
						var s := r.start_battle()
						if s:
							battles += 1
							if battles % 6 == 0:
								while not s.finished: s.step(0.5)
							else:
								s.finished = true
								s.winner = m.randi_range(0, 1)
							r.finish_battle(s)
							r.next_round()
							if r.phase == RunState.Phase.BLESSING: r.choose_blessing(r.offered[m.randi_range(0, 2)])
							if r.phase == RunState.Phase.ASTRA: r.choose_astra(r.offered[m.randi_range(0, 2)])
							if r.phase == RunState.Phase.ITEM: r.choose_item(r.offered[m.randi_range(0, 2)])
							if r.phase == RunState.Phase.PREP and not r.pieces.is_empty():
								for it: String in r.held_items():
									if m.randf() < 0.6: r.give_item(it, r.pieces.keys()[m.randi_range(0, r.pieces.size() - 1)])
							won_items = r.held_items().size()
							rounds += 1
					elif m.randf() < 0.1 and r.phase == RunState.Phase.PREP:
						r.save_run()
						if not r.load_run(): bad = "reload"
			var e := invariants(r)
			var held := r.held_items(); var once := {}
			for it: String in held: once[it] = true
			if once.size() != held.size() or held.size() != won_items: e = "treasures lost or doubled %s" % [held]
			if e != "": bad = "%s at step %d" % [e, i]
			if bad != "" or r.phase == RunState.Phase.OVER: break
		ok(bad == "", "monkey %d: %s" % [run, bad])
		r.free()
	ok(rounds > 100, "monkeys fought %d rounds" % rounds)


func test_sfx_silent_without_files() -> void:
	var s := Sfx.new()
	root.add_child(s)
	s.play("no_such_sound")
	s.music("no_such_music")
	s.play("tap")
	s.music("music_prep")
	s.music("")
	s.muted = true
	s.play("tap")
	ok(true, "no crash")
	s.queue_free()


func test_every_voice_line_exists() -> void:
	var ids: Array[String] = ["act1", "act2", "act3", "won", "lost"]
	for a: String in Db.ASTRAS:
		ids.append("astra_" + a)
		ok(ResourceLoader.exists("res://assets/audio/astra_%s.ogg" % a) and UiIcons.ASTRA_ICON.has(a), "sound and emblem of " + a)
	for s: String in Story.SCENES:
		for i in Story.SCENES[s].size():
			ids.append("story_%s_%d" % [s, i + 1])
			for a: Array in Story.SCENES[s][i]["cast"]: ok(Db.UNITS.has(a[0]) or Db.ENEMIES.has(a[0]), "actor " + a[0])
	for u: String in Db.UNITS: ids.append_array(["cast_" + u, "pick_" + u])
	for e: String in Db.ENEMIES:
		if Db.ENEMIES[e].get("boss", false): ids.append_array(["cast_" + e, "pick_" + e, "boss_" + e])
	for l: String in ["hi", "en"]:
		for id in ids: ok(ResourceLoader.exists("res://assets/voice/%s/%s.ogg" % [l, id]), "voice %s/%s" % [l, id])


func test_voices_take_turns() -> void:
	var s := Sfx.new()
	root.add_child(s)
	s.language = "en"
	s.play("vo_cast_karna")
	var first := s._speaker.stream
	ok(first != null, "a cry is spoken")
	s.play("vo_cast_bhima")
	ok(s._speaker.stream == first, "a second cry does not cut in")
	s.narrate(["act1", "act2"], 0.0)
	s.play("vo_pick_nila")
	ok(s._queue.size() == 2 and s._speaker.stream == first, "narration goes before a hero line")
	s.language = ""
	ok(s._queue.is_empty(), "no voices: queue emptied")
	s.play("vo_pick_nila")
	ok(s._speaker.stream == first, "no voices: nothing spoken")
	s.queue_free()
