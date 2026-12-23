class_name TeamCode
extends RefCounted
## A field team as a short text that friends can send each other: "DK1-XXXXX-XXXXX...".
## Heroes, blessings and items are stored by their place in Db: only ever append to those tables, or raise the version.

const PREFIX := "DK1"
const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"      # no I, L, O or U: easy to read aloud
const MAX_TEAM := Db.MAX_LEVEL + 1                        # Ganesha's blessing adds one


## pieces: [{id, star, cell, item?}]. Returns "" when the team is empty or too large.
static func encode(pieces: Array, blessings: Array, round_no: int) -> String:
	if pieces.is_empty() or pieces.size() > MAX_TEAM: return ""
	var bits: Array[int] = []
	var mask := 0
	for b: String in blessings: mask |= 1 << Db.BLESSINGS.keys().find(b)
	_put(bits, round_no, 4); _put(bits, mask, 16); _put(bits, pieces.size(), 4)
	for p: Dictionary in pieces:
		var c: Vector2i = p["cell"]
		_put(bits, Db.UNITS.keys().find(p["id"]), 5); _put(bits, int(p["star"]) - 1, 2)
		_put(bits, c.y * Db.BOARD_COLS + c.x, 5); _put(bits, Db.ITEMS.keys().find(p.get("item", "")) + 1, 5)
	while (bits.size() + 15) % 5 != 0: bits.append(0)
	_put(bits, _sum(bits), 15)
	var out := PREFIX
	for i in bits.size() / 5:
		if i % 5 == 0: out += "-"
		out += ALPHABET[_take(bits, i * 5, 5)]
	return out


## Finds a code anywhere in a pasted text. Returns {pieces, blessings, round, code}, or {} when there is none that holds.
static func decode(text: String) -> Dictionary:
	var re := RegEx.create_from_string("(?i)\\b" + PREFIX + "((?:-[0-9A-Z]{1,5})+)")
	for m in re.search_all(text.left(20000)):
		var d := _read(m.get_string(1).replace("-", "").to_upper())
		if not d.is_empty(): return d
	return {}


static func _read(s: String) -> Dictionary:
	var bits: Array[int] = []
	for ch in s:
		var v := ALPHABET.find(ch)
		if v < 0: return {}
		_put(bits, v, 5)
	if bits.size() < 24 + 17 + 15: return {}
	var sum := _take(bits, bits.size() - 15, 15)
	bits.resize(bits.size() - 15)
	if _sum(bits) != sum: return {}
	var round_no := _take(bits, 0, 4); var mask := _take(bits, 4, 16); var n := _take(bits, 20, 4)
	if round_no < 1 or round_no > Db.MAX_ROUND or n < 1 or n > MAX_TEAM or bits.size() != ceili((24 + n * 17) / 5.0) * 5: return {}
	var bless: Array = []
	for i in 16:
		if mask & (1 << i):
			if i >= Db.BLESSINGS.size(): return {}
			bless.append(Db.BLESSINGS.keys()[i])
	if bless.size() > Db.BLESSING_ROUNDS.size(): return {}
	var pieces: Array = []; var cells := {}; var items := {}
	for i in n:
		var at := 24 + i * 17
		var id := _take(bits, at, 5); var star := _take(bits, at + 5, 2) + 1; var cell := _take(bits, at + 7, 5); var item := _take(bits, at + 12, 5)
		if id >= Db.UNITS.size() or star > Db.MAX_STAR or cell >= Db.BOARD_COLS * Db.PLAYER_ROWS or item > Db.ITEMS.size(): return {}
		if cells.has(cell) or (item > 0 and items.has(item)): return {}
		cells[cell] = true; items[item] = true
		pieces.append({"id": Db.UNITS.keys()[id], "star": star, "cell": Vector2i(cell % Db.BOARD_COLS, cell / Db.BOARD_COLS),
			"item": Db.ITEMS.keys()[item - 1] if item > 0 else ""})
	return {"pieces": pieces, "blessings": bless, "round": round_no, "code": encode(pieces, bless, round_no)}


static func _put(bits: Array[int], v: int, n: int) -> void:
	for i in range(n - 1, -1, -1): bits.append((v >> i) & 1)


static func _take(bits: Array[int], at: int, n: int) -> int:
	var v := 0
	for i in n: v = v * 2 + bits[at + i]
	return v


static func _sum(bits: Array[int]) -> int:
	var h := 7
	for b in bits: h = (h * 31 + b + 1) % 32749
	return h
