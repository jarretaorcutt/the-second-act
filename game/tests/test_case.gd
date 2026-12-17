class_name TestCase
extends RefCounted
## Minimal test base. Every method whose name starts with "test_" is run.

var failures: Array[String] = []
var checks: int = 0
var current_test: String = ""
var db: RulesDB


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append("%s: %s" % [current_test, message])


func eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s: %s (expected %s, got %s)" % [current_test, message, str(expected), str(actual)])


func no_errors(result: Dictionary, message: String) -> void:
	var errors: Array = result["errors"]
	checks += 1
	if not errors.is_empty():
		failures.append("%s: %s has build errors: %s" % [current_test, message, "; ".join(PackedStringArray(errors))])


func hero(hero_id: String, overrides: Dictionary = {}) -> Dictionary:
	var choices := HeroBuilder.default_choices(db, hero_id)
	for k in overrides:
		choices[k] = overrides[k]
	return HeroBuilder.build(db, hero_id, choices)


## A bare creature for grid tests.
func dummy(pos: Vector2i, reach_ft: int = 5, threatens_adjacent: bool = true, space: int = 1) -> Creature:
	var c := Creature.new()
	c.name = "dummy %s" % str(pos)
	c.position = pos
	c.reach_ft = reach_ft
	c.threatens_adjacent = threatens_adjacent
	c.space_squares = space
	c.hp = 10
	c.hp_max = 10
	return c
