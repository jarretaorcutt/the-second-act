class_name SanityTracker
extends RefCounted
## Sanity from the Unearthed Arcana variant (Open Game Content), with the
## slice's house rules from data/house_rules.json.

var wisdom: int
var lore_ranks: int
var starting: int
var maximum: int
var current: int
var hour_start: int
var lost_this_hour: int = 0
var state: String = "sane"
var temp_save_dc: int = 15
var indefinite_fraction: float = 0.2
var permanent_at: int = -10
var events: Array[String] = []


func _init(wis: int = 10, forbidden_lore_ranks: int = 0, house_rules: Dictionary = {}) -> void:
	wisdom = wis
	lore_ranks = forbidden_lore_ranks
	starting = wis * 5
	maximum = 99 - forbidden_lore_ranks
	current = mini(starting, maximum)
	hour_start = current
	var s: Dictionary = house_rules.get("sanity", {})
	var temp: Dictionary = s.get("temporary_insanity", {})
	temp_save_dc = int(temp.get("dc", 15))
	indefinite_fraction = float(s.get("indefinite_insanity_fraction_per_hour", 0.2))
	permanent_at = int(s.get("permanent_at", -10))


## A Sanity check: d% at or under current Sanity succeeds.
func check(dice: Dice) -> bool:
	return dice.percentile() <= current


## One frightening episode written as "success/failure", e.g. "0/1d6" or "1/1d10".
func episode(loss: String, dice: Dice, will_bonus: int = 0) -> Dictionary:
	var parts := loss.split("/")
	var passed := check(dice)
	var amount := dice.roll_expr(parts[0] if passed else parts[parts.size() - 1])
	var r := lose(amount, dice, will_bonus)
	r["check_passed"] = passed
	return r


## Loses Sanity and works out any insanity. A loss of at least half the character's
## Wisdom in one episode calls for a Will save (DC from house rules; unverified).
func lose(amount: int, dice: Dice = null, will_bonus: int = 0) -> Dictionary:
	var r := {"lost": amount, "temporary": false, "indefinite": false, "permanent": false}
	if amount <= 0:
		return r
	current -= amount
	lost_this_hour += amount
	if amount * 2 >= wisdom and dice != null:
		var roll := dice.d20()
		r["will_roll"] = roll
		if roll + will_bonus < temp_save_dc:
			r["temporary"] = true
			_set_state("temporary_insanity")
	if lost_this_hour >= ceili(hour_start * indefinite_fraction):
		r["indefinite"] = true
		_set_state("indefinite_insanity")
	if current <= permanent_at:
		r["permanent"] = true
		_set_state("permanent_insanity")
	events.append("lost %d, now %d (%s)" % [amount, current, state])
	return r


func _set_state(new_state: String) -> void:
	var rank := {"sane": 0, "temporary_insanity": 1, "indefinite_insanity": 2, "permanent_insanity": 3}
	if int(rank[new_state]) > int(rank[state]):
		state = new_state


## The smallest single loss that calls for the temporary-insanity Will save
## (half the character's Wisdom score, rounded up).
func temporary_threshold() -> int:
	return ceili(wisdom / 2.0)


## Chance (0..1) that one episode written "success/failure" (or a bare loss with
## no check) leads to temporary insanity, for a Will save bonus. For the AI.
func temporary_chance(loss: String, will_bonus: int) -> float:
	var parts := loss.split("/")
	var p_pass := clampf(current / 100.0, 0.0, 1.0) if parts.size() > 1 else 0.0
	var p_fail_save := clampf((temp_save_dc - 1.0 - will_bonus) / 20.0, 0.05, 0.95)
	var t := temporary_threshold()
	var p := (1.0 - p_pass) * chance_at_least(parts[parts.size() - 1], t)
	if parts.size() > 1:
		p += p_pass * chance_at_least(parts[0], t)
	return p * p_fail_save


## Expected Sanity lost to one episode, for the AI.
func expected_loss(loss: String) -> float:
	var parts := loss.split("/")
	if parts.size() < 2:
		return Powers.average(parts[0])
	var p_pass := clampf(current / 100.0, 0.0, 1.0)
	return p_pass * Powers.average(parts[0]) + (1.0 - p_pass) * Powers.average(parts[1])


## Chance that a dice expression such as "2d6" or "1d4+1" rolls at least `t`.
static func chance_at_least(expr: String, t: int) -> float:
	var p := Dice.parse(expr)
	var dist := {int(p["bonus"]): 1.0}
	for i in int(p["count"]):
		var next := {}
		for v in dist:
			for f in range(1, int(p["sides"]) + 1):
				next[int(v) + f] = float(next.get(int(v) + f, 0.0)) + float(dist[v]) / int(p["sides"])
		dist = next
	var total := 0.0
	for v in dist:
		if int(v) >= t:
			total += float(dist[v])
	return total


## Starts a new hour for the "20% within one hour" indefinite-insanity rule.
func new_hour() -> void:
	hour_start = current
	lost_this_hour = 0


func restore(amount: int) -> void:
	current = mini(maximum, current + amount)
