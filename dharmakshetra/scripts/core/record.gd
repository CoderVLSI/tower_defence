class_name Record
extends RefCounted
## The farthest round of the endless march that was ever won on this phone.

const FILE := "user://record.cfg"

static func best() -> int:
	var c := ConfigFile.new()
	return int(c.get_value("endless", "best", 0)) if c.load(FILE) == OK else 0

## Returns true when `round_no` is a new record.
static func won(round_no: int) -> bool:
	if round_no <= maxi(best(), Db.MAX_ROUND): return false
	var c := ConfigFile.new()
	c.load(FILE)
	c.set_value("endless", "best", round_no)
	c.save(FILE)
	return true
