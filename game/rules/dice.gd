class_name Dice
extends RefCounted
## Seeded dice. Every roll is recorded so fights can be replayed and audited.
## Tests (and replays) can queue exact results with force().

static var _pattern: RegEx

var history: Array[String] = []
var _rng := RandomNumberGenerator.new()
var _forced: Array[int] = []


func _init(seed_value: int = 1) -> void:
	_rng.seed = seed_value


## Queue exact results for the next rolls, in order.
func force(values: Array) -> void:
	for v in values:
		_forced.append(int(v))


func forced_remaining() -> int:
	return _forced.size()


func die(sides: int) -> int:
	var result: int
	if not _forced.is_empty():
		result = _forced.pop_front()
	else:
		result = _rng.randi_range(1, sides)
	history.append("d%d=%d" % [sides, result])
	return result


func roll(count: int, sides: int) -> int:
	var total := 0
	for i in count:
		total += die(sides)
	return total


func d20() -> int:
	return die(20)


func percentile() -> int:
	return die(100)


## Rolls an expression such as "2d6+3", "d8", "1d4-1" or "5".
func roll_expr(expr: String) -> int:
	var p := Dice.parse(expr)
	return roll(int(p["count"]), int(p["sides"])) + int(p["bonus"])


## Parses "NdS", "NdS+B", "NdS-B" or a bare integer into count, sides and bonus.
static func parse(expr: String) -> Dictionary:
	if _pattern == null:
		_pattern = RegEx.create_from_string("^(\\d*)d(\\d+)([+-]\\d+)?$")
	var e := expr.strip_edges().to_lower().replace(" ", "")
	if e.is_valid_int():
		return {"count": 0, "sides": 0, "bonus": e.to_int()}
	var m := _pattern.search(e)
	if m == null:
		push_error("Bad dice expression: %s" % expr)
		return {"count": 0, "sides": 0, "bonus": 0}
	var count_text := m.get_string(1)
	var bonus_text := m.get_string(3)
	return {
		"count": 1 if count_text.is_empty() else count_text.to_int(),
		"sides": m.get_string(2).to_int(),
		"bonus": 0 if bonus_text.is_empty() else bonus_text.to_int(),
	}
