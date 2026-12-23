extends SceneTree
## Headless balance probe.
##   godot --headless --path . -s tests/balance.gd -- bot=sensible from=1 runs=60
##   godot --headless --path . -s tests/balance.gd -- bot=random   from=1 runs=60
##   godot --headless --path . -s tests/balance.gd -- arena=2000 size=5     (hero vs hero, equal gold)
## Prints a table; `raw=1` prints one JSON line instead, to add up parallel processes.

var args := {"bot": "sensible", "from": "1", "runs": "40", "arena": "0", "size": "5", "raw": "0", "secs": "50", "astras": "1"}
var ends: Array = []                      # endless=1: the round in which each march ended
var rnd := RandomNumberGenerator.new()
var stats := {"runs": 0, "wins": 0, "death": {}, "round": {}, "hero": {}, "trait": {}, "bless": {}, "astra": {}, "dur": {}, "level": {}, "life": {}}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	if int(args["arena"]) > 0: arena(int(args["arena"]), int(args["size"]))
	else:
		var t0 := Time.get_ticks_msec()
		for i in int(args["runs"]):
			play(int(args["from"]) + i, args["bot"] == "random")
			if Time.get_ticks_msec() - t0 > 1000 * int(args["secs"]): break
		if args["raw"] == "1": print("RAW ", JSON.stringify(stats))
		else: report()
		if not ends.is_empty(): ends.sort(); print("ENDLESS ", JSON.stringify(ends))
	quit()


# ---------------------------------------------------------------- full runs

func play(seed_: int, random: bool) -> void:
	rnd.seed = seed_ * 7919
	var run := RunState.new()
	run.save_path = "user://balance_unused_%d.json" % OS.get_process_id()
	run.new_run(seed_)
	var tries := 0
	while run.phase != RunState.Phase.OVER or (args.get("endless", "0") == "1" and run.march_on()):
		if random: prep_random(run)
		else: prep_sensible(run)
		var round_no := run.round_no
		var ids: Array = run.board_pieces().map(func(p: Dictionary) -> String: return p["id"])
		var traits := run.active_traits()
		var sim := run.start_battle()
		while not sim.finished:
			sim.step(0.5)
			call_astras(sim, random)
		run.finish_battle(sim)
		var won: bool = run.last_result["won"]
		tally(stats["round"], round_no, won)
		(stats["dur"] as Dictionary).get_or_add(str(round_no), []).append(snappedf(sim.time, 0.1))
		(stats["level"] as Dictionary).get_or_add(str(round_no), []).append(run.level)
		(stats["life"] as Dictionary).get_or_add(str(round_no), []).append(run.life)
		# Heroes: battles, wins and share of team damage plus healing.
		var total := 1.0
		for u: Dictionary in sim.units.values():
			if u["team"] == 0: total += u["dealt"] + u["healed"]
		for u: Dictionary in sim.units.values():
			if u["team"] != 0: continue
			var h: Dictionary = stats["hero"].get_or_add(u["id"], {"n": 0, "w": 0, "share": 0.0, "won": 0, "end": 0})
			h["n"] += 1
			h["w"] += int(won)
			h["share"] += (u["dealt"] + u["healed"]) / total * ids.size()
		run.next_round()
		tries += 1
		if run.phase == RunState.Phase.BLESSING:
			run.choose_blessing(pick_blessing(run, random))
		if run.phase == RunState.Phase.ASTRA and args["astras"] == "0": run.offered = ["skip"]; run._begin_prep()
		elif run.phase == RunState.Phase.ASTRA:
			run.choose_astra(run.offered[rnd.randi_range(0, run.offered.size() - 1)])
		if run.phase == RunState.Phase.ITEM and args.get("items", "1") == "0": run._begin_prep()
		elif run.phase == RunState.Phase.ITEM:
			run.choose_item(run.offered[rnd.randi_range(0, run.offered.size() - 1)])
			hand_out(run)
		if run.phase == RunState.Phase.OVER and run.is_endless():
			ends.append(round_no)
		elif run.phase == RunState.Phase.OVER:
			var win := run.life > 0
			stats["runs"] += 1
			stats["wins"] += int(win)
			if not win: stats["death"][str(round_no)] = stats["death"].get(str(round_no), 0) + 1
			for id: String in ids:
				stats["hero"][id]["end"] += 1
				stats["hero"][id]["won"] += int(win)
			for t: Dictionary in traits:
				if t["tier"] >= 0: tally(stats["trait"], "%s%d" % [t["id"], t["tier"] + 1], win)
			for b: String in run.blessings: tally(stats["bless"], b, win)
			for b: String in run.astras: tally(stats["astra"], b, win)
			for b: String in run.held_items(): tally(stats["astra"], b, win)
	run.free()


## Each item to its own bearer if fielded, else to the strongest hero without one.
func hand_out(run: RunState) -> void:
	for it: String in run.items.duplicate():
		var free := run.board_pieces().filter(func(p: Dictionary) -> bool: return p.get("item", "") == "")
		if free.is_empty(): return
		var score := func(p: Dictionary) -> int: return (100 if p["id"] == Db.ITEMS[it]["bearer"] else 0) + p["star"] * 10 + Db.UNITS[p["id"]]["cost"] * 3
		free.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return score.call(a) > score.call(b))
		run.give_item(it, free[0]["key"])


func tally(into: Dictionary, k: Variant, won: bool) -> void:
	var e: Array = into.get_or_add(str(k), [0, 0])
	e[0] += 1
	e[1] += int(won)


func pick_blessing(run: RunState, random: bool) -> String:
	if random: return run.offered[rnd.randi_range(0, run.offered.size() - 1)]
	return run.offered[rnd.randi_range(0, run.offered.size() - 1)]      # kept random to compare blessings fairly


## Healing waits for wounds, everything else for a gathered host. The random bot fires when it likes.
func call_astras(sim: BattleSim, random: bool) -> void:
	for id: String in sim.astras:
		if not sim.can_invoke(id): continue
		if random:
			if rnd.randf() < 0.1: sim.invoke(id)
			continue
		if Db.ASTRAS[id].has("mend"):
			var hp := 0.0
			var full := 1.0
			for u: Dictionary in sim.units.values():
				if u["team"] == 0 and u["alive"]:
					hp += u["hp"]
					full += u["max_hp"]
			if hp / full > 0.65: continue
		sim.invoke(id)


func prep_random(run: RunState) -> void:
	for i in 12:
		match rnd.randi_range(0, 5):
			0, 1, 2: run.buy(rnd.randi_range(0, 4))
			3: run.reroll()
			4: run.buy_xp()
			5:
				if run._free_slot() < 0:
					var b: Array = run.pieces.values().filter(func(p: Dictionary) -> bool: return p["slot"] >= 0)
					run.sell(b[rnd.randi_range(0, b.size() - 1)]["key"])
	for p: Dictionary in run.pieces.values():
		if run.board_pieces().size() >= run.team_size(): break
		if p["slot"] >= 0: _place_random(run, p["key"])
	if run.board_pieces().is_empty():
		run.gold = maxi(run.gold, 5)
		while run.pieces.is_empty():
			for i in 5: run.buy(i)
			run._roll_shop()
		_place_random(run, run.pieces.keys()[0])


func _place_random(run: RunState, key: int) -> void:
	for i in 40:
		var c := Vector2i(rnd.randi_range(0, 5), rnd.randi_range(0, 3))
		if run.board_pieces().any(func(o: Dictionary) -> bool: return o["cell"] == c): continue
		run.move_piece(key, c, -1)
		return


## A decent casual player: collects pairs, prefers heroes that complete traits, keeps some savings,
## levels when rich, puts melee in front and archers behind.
func prep_sensible(run: RunState) -> void:
	for turn in 30:
		var bought := false
		for i in run.shop.size():
			if run.shop[i] == "" or not wants(run, run.shop[i]): continue
			if run._free_slot() < 0 and run._same(run.shop[i], 1).size() < 2 and not sell_worst(run): continue
			bought = run.buy(i) or bought
		field(run)
		if bought: continue
		var save := 0 if run.life < 35 else mini(30, run.round_no * 5)
		var short := run.pieces.size() < run.team_size()
		if run.level < Db.MAX_LEVEL and run.gold >= Db.XP_COST + save and not short and run.level < 3 + run.round_no / 2: run.buy_xp()
		elif run.gold >= Db.REROLL_COST + save + 3 or (short and run.gold >= 5): run.reroll()
		else: break
	field(run)


func wants(run: RunState, id: String) -> bool:
	var cost: int = Db.UNITS[id]["cost"]
	if run.gold < cost: return false
	var own := 0
	var top := 0
	var ids := {}
	for p: Dictionary in run.pieces.values():
		ids[p["id"]] = true
		if p["id"] == id:
			own += int(pow(3, p["star"] - 1))
			top = maxi(top, p["star"])
	if top >= 3: return false
	if own > 0: return own < 9 and (cost > 1 or run.round_no < 10 or own >= 3)
	if run.pieces.size() < run.team_size() + 1: return true
	# A new hero must beat what is fielded: price plus shared traits.
	var team: Array = run.board_pieces()
	var weakest := 1e9
	for p: Dictionary in team: weakest = minf(weakest, worth(p["id"], p["star"], team))
	return worth(id, 1, team) > weakest * 0.9 and run.pieces.size() < run.team_size() + 5


func worth(id: String, star: int, team: Array) -> float:
	var ids: Array = team.map(func(p: Dictionary) -> String: return p["id"])
	var w: float = (1.0 + 0.35 * Db.UNITS[id]["cost"]) * Db.STAR_MULT[star - 1]
	var with := Db.trait_counts(ids + [id])
	for t: String in [Db.UNITS[id]["origin"], Db.UNITS[id]["cls"]]:
		if with[t] >= 2: w *= 1.15
	return w


func sell_worst(run: RunState) -> bool:
	var team := run.board_pieces()
	var worst := {}
	var lo := 1e9
	for p: Dictionary in run.pieces.values():
		if p["slot"] < 0: continue
		var w := worth(p["id"], p["star"], team) * (1.3 if run._same(p["id"], p["star"]).size() > 1 else 1.0)
		if w < lo: lo = w; worst = p
	return not worst.is_empty() and run.sell(worst["key"])


## Chooses the team greedily by worth (no duplicates unless there is room) and lines it up.
func field(run: RunState) -> void:
	var team: Array = []
	var left: Array = run.pieces.values()
	var back_max := ceili(run.team_size() * 0.6)          # keep a front line
	while team.size() < run.team_size() and not left.is_empty():
		var shooters := team.filter(func(o: Dictionary) -> bool: return Db.UNITS[o["id"]]["range"] > 1).size()
		var best := {}
		var hi := -1.0
		for p: Dictionary in left:
			var w := worth(p["id"], p["star"], team)
			if team.any(func(o: Dictionary) -> bool: return o["id"] == p["id"]): w *= 0.8
			if Db.UNITS[p["id"]]["range"] > 1 and shooters >= back_max: w *= 0.6
			if w > hi: hi = w; best = p
		team.append(best)
		left.erase(best)
	for p: Dictionary in run.board_pieces():
		if team.has(p): continue
		var s := run._free_slot()
		var swap: Array = team.filter(func(o: Dictionary) -> bool: return o["slot"] >= 0)
		if s >= 0: run.move_piece(p["key"], Vector2i(-1, -1), s)
		elif not swap.is_empty(): run.move_piece(swap[0]["key"], p["cell"], -1)
	team.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Db.UNITS[a["id"]]["hp"] * a["star"] > Db.UNITS[b["id"]]["hp"] * b["star"])
	var cols := [2, 3, 1, 4, 0, 5]
	var front := 0
	var back := 0
	for p: Dictionary in team:
		var c: Vector2i
		if Db.UNITS[p["id"]]["range"] == 1:
			c = Vector2i(cols[front % 6], 3 - front / 6)
			front += 1
		else:
			c = Vector2i(cols[back % 6], 1 - back / 6)
			back += 1
		run.move_piece(p["key"], c, -1)


func report() -> void:
	var n: int = stats["runs"]
	print("%s bot: %d runs, win rate %.1f%%" % [args["bot"], n, 100.0 * stats["wins"] / maxi(1, n)])
	var sum := 0
	var cnt := 0
	for k: String in stats["death"]: sum += int(k) * stats["death"][k]; cnt += stats["death"][k]
	print("average death round %.1f  %s" % [float(sum) / maxi(1, cnt), stats["death"]])
	for r in range(1, 16):
		var k := str(r)
		if not stats["round"].has(k): continue
		var d: Array = stats["dur"][k]
		d.sort()
		var lv := 0.0
		for l: int in stats["level"][k]: lv += l
		var lf := 0.0
		for l: int in stats["life"][k]: lf += l
		print("  round %2d: win %3d%%  time %4.1f / %4.1f / %4.1f s (p10/50/90)  level %.1f  life after %d" % [r, 100 * stats["round"][k][1] / stats["round"][k][0], d[d.size() / 10], d[d.size() / 2], d[d.size() * 9 / 10], lv / d.size(), lf / d.size()])
	for id: String in Db.UNITS:
		var h: Dictionary = stats["hero"].get(id, {})
		if h.is_empty(): continue
		print("  %-12s battles %4d won %3d%%  output %.2f  in final team %3d, of which run won %3d%%" % [id, h["n"], 100 * h["w"] / h["n"], h["share"] / h["n"], h["end"], 100 * h["won"] / maxi(1, h["end"])])
	for g: String in ["trait", "bless", "astra"]:
		var line := "  "
		var ks: Array = stats[g].keys()
		ks.sort()
		for k: String in ks: line += "%s %d%%/%d  " % [k, 100 * stats[g][k][1] / stats[g][k][0], stats[g][k][0]]
		print(line)


# ---------------------------------------------------------------- arena

## Random teams (each hero's star chosen so that team price is similar) fight each other. Prints how much more
## often a team with the hero wins compared with the average, separately for each price.
func arena(battles: int, size: int) -> void:
	rnd.seed = int(args["from"])
	var ids: Array = Db.UNITS.keys()
	var t0 := Time.get_ticks_msec()
	var w := {}
	var tw := {}
	for i in battles:
		if Time.get_ticks_msec() - t0 > 50000: break
		var teams: Array = [[], []]
		for side in 2:
			var bag := ids.duplicate()
			for j in size:
				var id: String = bag.pop_at(rnd.randi_range(0, bag.size() - 1))
				teams[side].append(id)
		# Team 0 has the traits, so play both ways.
		for flip in 2:
			var a: Array = teams[flip]
			var s := BattleSim.new()
			s.setup(line_up(a, 0), line_up(teams[1 - flip], 1), [], i)
			while not s.finished: s.step(1.0)
			var hp := [0.0, 0.0]
			for u: Dictionary in s.units.values(): hp[u["team"]] += float(u["hp"]) / u["max_hp"]
			var won: bool = hp[0] > hp[1]
			for id: String in a: tally(w, id, won)
			for id: String in teams[1 - flip]: tally(w, id, not won)
			var c := Db.trait_counts(a)
			for t: String in c:
				if Db.trait_tier(t, c[t]) >= 0: tally(tw, "%s%d" % [t, Db.trait_tier(t, c[t]) + 1], won)
			tally(tw, "any", won)
	for id: String in ids: print("  %-12s cost %d  %.1f%% of %d" % [id, Db.UNITS[id]["cost"], 100.0 * w[id][1] / w[id][0], w[id][0]])
	var ks: Array = tw.keys()
	ks.sort()
	for k: String in ks: print("  %-14s %.1f%% of %d" % [k, 100.0 * tw[k][1] / tw[k][0], tw[k][0]])


func line_up(ids: Array, side: int) -> Array:
	var cols := [2, 3, 1, 4, 0, 5]
	var front := 0
	var back := 0
	var out: Array = []
	for id: String in ids:
		var c: Vector2i
		if Db.UNITS[id]["range"] == 1: c = Vector2i(cols[front], 3); front += 1
		else: c = Vector2i(cols[back], 1); back += 1
		if side == 1: c.y = 7 - c.y
		out.append({"id": id, "star": 1, "cell": c, "key": -1})
	return out
