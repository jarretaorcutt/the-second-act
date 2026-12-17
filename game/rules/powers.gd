class_name Powers
extends RefCounted
## Runs spells and monster abilities written as data (see data/POWERS.md), and
## estimates what a use is worth so the AI can choose between them.
##
## Nothing in here knows a spell by name. A new power is a data record; a new
## kind of power is a new building block here plus a test.

## How many rounds of a lasting effect the AI counts: fights rarely run longer.
const HORIZON := 4.0
## Creature types immune to mind-affecting effects (no mind to affect).
const MINDLESS_TYPES := ["undead", "construct", "ooze", "vermin", "plant"]
## Creature types that are not living (stench, enslave and the like skip them).
const NONLIVING_TYPES := ["undead", "construct"]
## Hit points of harm the AI counts for one point of Sanity lost.
const SANITY_WEIGHT := 1.0


# --- Numbers ------------------------------------------------------------------

## A scaled value at level `lvl`: a number, a dice expression, or a rule such as
## {"per_level": 1, "max": 10} or {"base": 1, "every": 2, "after": 1, "max": 5}.
## With no dice given, dice expressions count as their average (for estimates).
static func scaled(v: Variant, lvl: int, dice: Dice = null) -> int:
	return int(round(_scaled(v, lvl, dice)))


static func _scaled(v: Variant, lvl: int, dice: Dice) -> float:
	if v is int or v is float:
		return float(v)
	if v is String:
		return float(dice.roll_expr(v)) if dice != null else average(v)
	if v is Dictionary:
		var r: Dictionary = v
		var n := 0.0
		if r.has("dice"):
			n = float(dice.roll_expr(String(r["dice"]))) if dice != null else average(String(r["dice"]))
		n += float(r.get("base", 0)) + float(r.get("per_level", 0)) * lvl
		if r.has("every"):
			var after := int(r.get("after", 0))
			if lvl > after:
				n += floorf((lvl - after) / float(r["every"]))
		n *= float(r.get("times", 1))
		if r.has("max"):
			n = minf(n, float(r["max"]))
		return n
	return 0.0


static func is_scaled_rule(v: Variant) -> bool:
	if not v is Dictionary:
		return false
	var d: Dictionary = v
	return d.has("per_level") or d.has("base") or d.has("every") or d.has("dice") or d.has("times")


static func average(expr: String) -> float:
	var p := Dice.parse(expr)
	return float(p["count"]) * (float(p["sides"]) + 1.0) / 2.0 + float(p["bonus"])


## The dice a damage step rolls at this level, as an expression such as "10d6".
static func dice_expr(step: Dictionary, lvl: int) -> String:
	var d: Variant = step.get("dice", "0")
	if d is Dictionary:
		var dd: Dictionary = d
		return "%dd%d" % [scaled(dd, lvl), int(dd["die"])]
	return String(d)


## What "per level" counts for this user and power.
static func level_of(user: Creature, power: Dictionary) -> int:
	var use: Dictionary = power.get("use", {})
	var from: Variant = use.get("level_from", "caster_level")
	if from is int or from is float:
		return int(from)
	if String(from) == "hit_dice" or user.caster_level <= 0:
		return maxi(1, user.level)
	return user.caster_level


static func save_dc(db: RulesDB, user: Creature, power: Dictionary) -> int:
	var use: Dictionary = power.get("use", {})
	if use.has("dc"):
		return int(use["dc"])
	return Spellcasting.save_dc(int(power.get("level", 0)), user.ability_mod(user.casting_ability)) + user.spell_dc_bonus


## A spell (cast from a prepared slot) rather than a monster ability. Spells live
## in spells.json; spells from other class lists (a cleric's) live in powers.json
## with kind "spell".
static func is_spell_record(power: Dictionary) -> bool:
	return String(power.get("kind", "spell")) == "spell" and power.has("level")


## Passive abilities that work on their own (stench, gibbering), never chosen as an action.
static func is_aura(power: Dictionary) -> bool:
	return String((power.get("use", {}) as Dictionary).get("trigger", "")) == "aura"


static func is_mind_affecting(power: Dictionary) -> bool:
	return (power.get("descriptors", []) as Array).has("mind-affecting")


## Why `t` shrugs off this step of this power without a save, or "" if it does not.
static func immunity(power: Dictionary, step: Dictionary, t: Creature) -> String:
	if (step.get("immune_races", []) as Array).has(t.race_id) and not t.race_id.is_empty():
		return t.race_id
	if bool(step.get("living_only", false)) and NONLIVING_TYPES.has(t.creature_type):
		return "not living"
	if is_mind_affecting(power) and MINDLESS_TYPES.has(t.creature_type):
		return "mindless"
	return ""


## "ref_half" -> ["ref", "half"]; "none" or missing -> ["", "none"].
static func parse_save(s: String) -> Array[String]:
	var out: Array[String] = ["", "none"]
	var parts := s.split("_")
	if parts.size() == 2:
		out = [parts[0], parts[1]]
	return out


static func save_name(kind: String) -> String:
	return {"fort": "Fortitude", "ref": "Reflex", "will": "Will"}.get(kind, kind)


# --- Shape of a use ------------------------------------------------------------

static func target_kind(power: Dictionary) -> String:
	var t: Dictionary = (power.get("use", {}) as Dictionary).get("target", {})
	return String(t.get("kind", "self"))


static func aim(power: Dictionary) -> String:
	var t: Dictionary = (power.get("use", {}) as Dictionary).get("target", {})
	return String(t.get("aim", ""))


## How the player picks a target: enemy, ally, self, party, burst, cone or line.
static func targeting(power: Dictionary) -> String:
	var t: Dictionary = (power.get("use", {}) as Dictionary).get("target", {})
	match String(t.get("kind", "self")):
		"creature":
			return "ally" if String(t.get("who", "enemy")) == "ally" else "enemy"
		"allies":
			return "party"
		"area":
			match String(t.get("aim", "")):
				"corner":
					return "burst"
				"square":
					var a: Dictionary = (power["use"] as Dictionary).get("area", {})
					return "line" if String(a.get("shape", "")) == "line" else "cone"
	return "self"


## The energy or flavor of a power, for its look and sound: the first damage type
## unless the record names one.
static func element(power: Dictionary) -> String:
	var use: Dictionary = power.get("use", {})
	if use.has("element"):
		return String(use["element"])
	for s in use.get("steps", []):
		var step: Dictionary = s
		if step.has("type"):
			return String(step["type"])
	return "arcane"


## Squares an area use covers (empty for powers without an area on the grid).
static func area_squares(b: Battle, user: Creature, power: Dictionary, point: Vector2i) -> Array[Vector2i]:
	var use: Dictionary = power.get("use", {})
	var a: Dictionary = use.get("area", {})
	var none: Array[Vector2i] = []
	if target_kind(power) != "area":
		return none
	if aim(power) == "self":
		var half := user.space_squares / 2
		return Battle.burst_squares(user.position + Vector2i(half, half), int(a.get("radius_ft", 0)), b.cols, b.rows)
	if point.x < 0:
		return none
	match String(a.get("shape", "")):
		"burst", "spread", "cylinder":
			return Battle.burst_squares(point, int(a["radius_ft"]), b.cols, b.rows)
		"cone":
			var toward := Vector2(point) + Vector2(0.5, 0.5)
			return Battle.cone_squares(b.cone_corner(user, toward), toward, int(a["length_ft"]), b.cols, b.rows)
		"line":
			return b.line_area(user, point, int(a["length_ft"]))
	return none


## The creatures a use would affect, in the battle's order. `budget` is the rolled
## Hit Dice budget for a power with target.hd_budget (its average when left out).
static func affected(b: Battle, user: Creature, power: Dictionary, target: Creature, point: Vector2i, budget: float = -1.0) -> Array[Creature]:
	var out := _affected(b, user, power, target, point)
	var t: Dictionary = (power["use"] as Dictionary).get("target", {})
	if bool(t.get("sight", false)):
		# Only those who can see it: not the blinded, and the user must be visible to them.
		out = out.filter(func(c: Creature) -> bool:
			return not c.is_blind() and (aim(power) not in ["self", ""] or c == user or Combat.can_see(c, user)))
	if t.has("hd_budget"):
		out = _within_hd_budget(b, user, power, out, point, budget)
	return out


## Fewest Hit Dice first, nearest to the point of origin among equals; Hit Dice
## that are not enough for the next creature are wasted (hypnotic pattern).
static func _within_hd_budget(b: Battle, user: Creature, power: Dictionary, pool: Array[Creature], point: Vector2i, budget: float) -> Array[Creature]:
	var t: Dictionary = (power["use"] as Dictionary).get("target", {})
	var left := budget if budget >= 0.0 else _scaled(t["hd_budget"], level_of(user, power), null)
	var origin := point if point.x >= 0 else user.position
	var sorted := pool.duplicate()
	sorted.sort_custom(func(x: Creature, y: Creature) -> bool:
		var hx := maxi(1, x.level)
		var hy := maxi(1, y.level)
		if hx != hy:
			return hx < hy
		return Grid.distance_ft(x.position, origin) < Grid.distance_ft(y.position, origin))
	var out: Array[Creature] = []
	for x in sorted:
		var c: Creature = x
		if float(maxi(1, c.level)) > left:
			break
		left -= maxi(1, c.level)
		out.append(c)
	out.sort_custom(func(x: Creature, y: Creature) -> bool: return b.creatures.find(x) < b.creatures.find(y))
	return out


static func _affected(b: Battle, user: Creature, power: Dictionary, target: Creature, point: Vector2i) -> Array[Creature]:
	var use: Dictionary = power["use"]
	var t: Dictionary = use.get("target", {})
	var out: Array[Creature] = []
	match String(t.get("kind", "self")):
		"self":
			out.append(user)
		"creature":
			if target != null:
				out.append(target)
		"allies":
			var within := int(t.get("within_ft", 30))
			var limit := scaled(t.get("count", 1), level_of(user, power))
			var pool: Array[Creature] = [user]
			for x in b.allies_of(user):
				var ally: Creature = x
				if ally.hp >= 0:
					pool.append(ally)
			pool.sort_custom(func(x: Creature, y: Creature) -> bool:
				return x == user or (y != user and Grid.creature_distance_ft(user, x) < Grid.creature_distance_ft(user, y)))
			for x in pool:
				if out.size() >= limit:
					break
				var ok := true
				for y in out:
					if Grid.creature_distance_ft(x, y) > within:
						ok = false
				if ok:
					out.append(x)
			out.sort_custom(func(x: Creature, y: Creature) -> bool: return b.creatures.find(x) < b.creatures.find(y))
		"area":
			if aim(power) == "self":
				var r := int((use.get("area", {}) as Dictionary).get("radius_ft", 0))
				for x in b.creatures:
					var c: Creature = x
					if c != user and c.hp > 0 and Grid.creature_distance_ft(user, c) <= r:
						out.append(c)
			else:
				out = b.creatures_in(area_squares(b, user, power, point))
			var affects := String(t.get("affects", "all"))
			var same_kind := bool(t.get("exclude_same_kind", false))
			out = out.filter(func(c: Creature) -> bool:
				if affects == "others" and c == user:
					return false
				if affects == "enemies" and c.side == user.side:
					return false
				return not (same_kind and c != user and c.id == user.id and not c.id.is_empty()))
	return out


# --- Running a use -----------------------------------------------------------------

## Applies a power whose action and target the caller has already checked.
static func run(b: Battle, user: Creature, id: String, power: Dictionary, target: Creature, point: Vector2i) -> void:
	var use: Dictionary = power["use"]
	var lvl := level_of(user, power)
	var t: Dictionary = use.get("target", {})
	var budget := -1.0
	if t.has("hd_budget"):
		budget = float(scaled(t["hd_budget"], lvl, b.dice))
		b._say("   %d Hit Dice of creatures can be caught." % int(budget))
	var who := affected(b, user, power, target, point, budget)
	if target_kind(power) == "area":
		b.events.append({"type": "area", "who": user, "spell": id, "squares": area_squares(b, user, power, point), "element": element(power)})
	run_steps(b, user, id, power, who)


## Runs a power's steps on these creatures. A step with "if" runs only on those an
## earlier step hit ("hit") or that failed an earlier save ("failed").
static func run_steps(b: Battle, user: Creature, id: String, power: Dictionary, who: Array[Creature]) -> void:
	var use: Dictionary = power["use"]
	var lvl := level_of(user, power)
	var dc := save_dc(b.db, user, power)
	var marks := {"hit": {}, "failed": {}}
	for s in use.get("steps", []):
		var step: Dictionary = s
		var these := who
		if step.has("if"):
			var gate: Dictionary = marks.get(String(step["if"]), {})
			these = who.filter(func(c: Creature) -> bool: return gate.has(c))
		match String(step.get("do", "")):
			"damage":
				_damage_step(b, user, id, power, step, these, lvl, dc)
			"touch_attack":
				for c in _touch_step(b, user, id, power, step, these, lvl):
					(marks["hit"] as Dictionary)[c] = true
			"effect":
				for c in these:
					if apply_effect(b, user, id, power, step, c, lvl, dc) == "failed":
						(marks["failed"] as Dictionary)[c] = true
			"sanity":
				for c in these:
					sanity_step(b, user, step, c)
			_:
				push_error("Power '%s' has an unknown step: %s" % [id, String(step.get("do", ""))])


## Steps from a monster attack's "on_hit" list, run against what it hit.
static func run_on_hit(b: Battle, user: Creature, weapon: Dictionary, target: Creature) -> void:
	var power := {"name": String(weapon.get("name", "attack")), "use": {"dc": int(weapon.get("dc", 10))}}
	for s in weapon.get("on_hit", []):
		var step: Dictionary = s
		match String(step.get("do", "")):
			"effect":
				apply_effect(b, user, String(weapon.get("id", "")), power, step, target, maxi(1, user.level), int(weapon.get("dc", 10)))
			"sanity":
				sanity_step(b, user, step, target)


## A Sanity step: "1d4/2d6" is a Sanity check (lose the first on a success, the
## second on a failure); a bare "1d6" is lost with no check. Creatures without
## Sanity (monsters) are untouched.
static func sanity_step(b: Battle, user: Creature, step: Dictionary, t: Creature) -> void:
	if t.sanity == null or t.hp < 0:
		return
	b.lose_sanity(t, String(step.get("loss", "0")), user)


## An aura (stench, gibbering) reaching `t` as its turn starts: the steps run on
## `t` alone if it is in the area and the aura's filters let it through.
static func run_aura(b: Battle, owner: Creature, id: String, power: Dictionary, t: Creature) -> void:
	if t.immunities.has("%s:%d" % [id, owner.get_instance_id()]):
		return
	var reaches := false
	for s in (power["use"] as Dictionary).get("steps", []):
		var step: Dictionary = s
		if immunity(power, step, t).is_empty() and not (step.has("skip_if") and t.has_effect(String(step["skip_if"]))):
			reaches = true
	if not reaches:
		return  # immune or already affected: nothing to say every turn
	var who := affected(b, owner, power, null, Vector2i(-1, -1))
	if not who.has(t):
		return
	var at := b.lines.size()
	var one: Array[Creature] = [t]
	run_steps(b, owner, id, power, one)
	if b.lines.size() > at:
		b.lines.insert(at, "%s: %s reaches %s." % [owner.name, String(power["name"]), t.name])


static func _blocked(b: Battle, id: String, power: Dictionary, t: Creature) -> bool:
	for e in t.effects:
		var fx: Dictionary = e
		if (fx.get("blocks_spells", []) as Array).has(id):
			b._say("   %s's %s stops the %s." % [t.name, String(fx.get("name", fx["id"])), String(power["name"])])
			return true
	return false


static func _damage_step(b: Battle, user: Creature, id: String, power: Dictionary, step: Dictionary, who: Array[Creature], lvl: int, dc: int) -> void:
	var expr := dice_expr(step, lvl)
	var dtype := String(step.get("type", ""))
	var sv := parse_save(String(step.get("save", "none")))
	if target_kind(power) == "area":
		var rolled := b.dice.roll_expr(expr)
		var save_text := "" if sv[0].is_empty() else ", %s DC %d for %s" % [save_name(sv[0]), dc, sv[1]]
		b._say("   %s = %d %s damage%s." % [expr, rolled, dtype, save_text])
		for t in who:
			if _blocked(b, id, power, t):
				continue
			if sv[0].is_empty():
				b._damage(user, t, rolled, "%d %s damage" % [rolled, dtype])
				continue
			var before := t.hp
			var amount := rolled
			var res := {}
			if sv[1] == "half":
				res = Combat.area_damage(t, rolled, sv[0], dc, b.dice)
				amount = int(res["damage"])
			else:
				var s0 := Combat.saving_throw(t, sv[0], dc, b.dice)
				res = {"save": s0, "evasion": false}
				amount = 0 if bool(s0["success"]) else rolled
				t.hp -= amount
			var s: Dictionary = res["save"]
			b._say("   %s: %s %d (%s)%s, takes %d." % [t.name, save_name(sv[0]), int(s["total"]), "saved" if bool(s["success"]) else "failed",
				" with evasion" if bool(res.get("evasion", false)) and bool(s["success"]) else "", amount])
			b._after_damage(user, t, before, amount)
		return
	var n := scaled(step.get("instances", 1), lvl)
	for t in who:
		if _blocked(b, id, power, t):
			continue
		var total := 0
		for i in n:
			total += b.dice.roll_expr(expr)
		var what := "%d %s damage" % [total, dtype]
		if n > 1:
			what = "%d %s, %d %s damage" % [n, String(step.get("instance_name", "hits")), total, dtype]
		b._damage(user, t, total, what)


## Touch attacks; returns the creatures hit at least once.
static func _touch_step(b: Battle, user: Creature, id: String, power: Dictionary, step: Dictionary, who: Array[Creature], lvl: int) -> Array[Creature]:
	var weapon := touch_weapon(b, user, id, power, step, lvl)
	var n := scaled(step.get("count", 1), lvl)
	var hits: Array[Creature] = []
	for t in who:
		for i in n:
			if t.hp <= 0 and (t.side == "foes" or t.hp <= -10):
				break
			var r := b._resolve_attack(user, t, weapon, {"touch": true})
			if bool(r.get("hit", false)) and not hits.has(t):
				hits.append(t)
	return hits


## A ray or touch spell as a weapon, so attack rolls, criticals, concealment and
## mirror images work exactly as they do for swords and bows. A monster's touch
## attack carries its own attack bonus ("bonus"); dice "0" is a touch that only
## delivers the power.
static func touch_weapon(b: Battle, user: Creature, id: String, power: Dictionary, step: Dictionary, lvl: int) -> Dictionary:
	var ranged := String(step.get("touch", "ranged")) == "ranged"
	var w := {"id": "spell:" + id, "name": String(power["name"]), "kind": "ray" if ranged else "melee",
		"monster_damage": dice_expr(step, lvl), "range_ft": b.power_range_ft(user, power), "reach_ft": 5,
		"threat_min": 20, "crit_mult": 2, "damage_type": String(step.get("type", ""))}
	if step.has("bonus"):
		w["monster_bonus"] = int(step["bonus"])
	if dice_expr(step, lvl) == "0":
		w["no_damage"] = true
	return w


## Puts one lasting effect (a buff, a debuff or a condition) on `t`, with its save.
## Returns "applied", "failed" (a save was failed and the effect applied),
## "saved", "immune" or "skipped".
static func apply_effect(b: Battle, user: Creature, id: String, power: Dictionary, step: Dictionary, t: Creature, lvl: int, dc: int) -> String:
	if t.hp <= 0 and (t.side == "foes" or t.hp <= -10):
		return "skipped"
	var fx_id := String(step.get("condition", step.get("id", id)))
	if step.has("skip_if") and t.has_effect(String(step["skip_if"])):
		return "skipped"
	var key := "%s:%d" % [id, user.get_instance_id()]
	if t.immunities.has(key):
		return "immune"
	var why := immunity(power, step, t)
	if not why.is_empty():
		b._say("   %s is immune (%s)." % [t.name, why])
		return "immune"
	if _blocked(b, id, power, t):
		return "immune"
	var sv := parse_save(String(step.get("save", "none")))
	var save_total := -1
	if not sv[0].is_empty():
		var s := Combat.saving_throw(t, sv[0], dc, b.dice)
		save_total = int(s["total"])
		if bool(s["success"]):
			if bool(step.get("immune_on_save", false)):
				t.immunities.append(key)
			b._say("   %s: %s %d, resists." % [t.name, save_name(sv[0]), save_total])
			return "saved"
	var fx := build_effect(b.db, user, id, step, lvl, b.dice)
	if bool(step.get("repeat_save", false)) and not sv[0].is_empty():
		fx["repeat_save"] = {"kind": sv[0], "dc": dc, "bonus": int(step.get("repeat_bonus", 0)), "free": bool(step.get("repeat_free", false))}
	t.add_effect(fx)
	var label := String(fx["name"])
	if step.has("condition"):
		label = label.to_lower()
	var lasting := duration_text(int(fx["rounds"]))
	if save_total >= 0:
		b._say("   %s: %s %d, %s %s." % [t.name, save_name(sv[0]), save_total, label, lasting])
	else:
		b._say("   %s gains %s." % [t.name, label])
	b.events.append({"type": "effect", "who": t, "effect": fx_id, "source": user})
	if bool(fx.get("dominated", false)):
		b.dominate(t, user)
	return "failed" if save_total >= 0 else "applied"


## Rounds that count as "until cured" (a day; corporeal instability, blindness).
const UNTIL_CURED := 14400


## "for 3 rounds", "for 7 minutes" or "until cured", for the log.
static func duration_text(rounds: int) -> String:
	if rounds >= UNTIL_CURED:
		return "until cured"
	if rounds >= 100:
		return "for %d minutes" % int(round(rounds / 10.0))
	return "for %d rounds" % rounds


## The effect dictionary a step puts on a creature: its mods (or its condition's),
## with every scaled value worked out.
static func build_effect(db: RulesDB, user: Creature, id: String, step: Dictionary, lvl: int, dice: Dice) -> Dictionary:
	var fx := {}
	if step.has("condition"):
		var cid := String(step["condition"])
		var cond: Dictionary = db.conditions.get(cid, {})
		for k in cond:
			if not String(k) in ["ai_weight", "source", "not_modeled", "summary"]:
				var v: Variant = cond[k]
				fx[k] = v.duplicate(true) if v is Dictionary or v is Array else v
		fx["id"] = cid
		fx["name"] = String(cond.get("name", cid.capitalize()))
	else:
		var mods: Dictionary = step.get("mods", {})
		for k in mods:
			fx[k] = scaled(mods[k], lvl, dice) if is_scaled_rule(mods[k]) else mods[k]
		fx["id"] = String(step.get("id", id))
		fx["name"] = String(step.get("name", id.capitalize()))
		if fx.has("images"):
			fx["name"] = "%s (%d images)" % [fx["name"], int(fx["images"])]
	fx["rounds"] = maxi(1, scaled(step.get("rounds", 1), lvl, dice))
	fx["caster"] = user.get_instance_id()
	fx["from"] = user.position
	fx["power"] = id
	return fx


# --- What a use is worth (for the AI) ------------------------------------------------

## Expected worth of a use in hit points: harm to the user's foes and help to its
## friends count for it, harm to friends against it. -INF when it would damage
## the user or an ally. Spells also pay for the slot they burn.
static func estimate(b: Battle, user: Creature, id: String, power: Dictionary, target: Creature, point: Vector2i) -> float:
	var who := affected(b, user, power, target, point)
	if who.is_empty():
		return -INF
	var use: Dictionary = power["use"]
	var lvl := level_of(user, power)
	var dc := save_dc(b.db, user, power)
	var total := 0.0
	var p_hit := {}
	var p_failed := {}
	for s in use.get("steps", []):
		var step: Dictionary = s
		for t in who:
			var friend := t.side == user.side
			var gate := 1.0
			if step.has("if"):
				gate = float((p_hit if String(step["if"]) == "hit" else p_failed).get(t, 0.0))
			match String(step.get("do", "")):
				"damage", "touch_attack":
					if friend:
						return -INF
					var v := _damage_value(b, user, id, power, step, t, lvl, dc) * gate
					if String(t.memory.get("true_side", "")) == user.side:
						v *= 0.25  # a dominated friend: hold back
					total += v
					if String(step["do"]) == "touch_attack":
						p_hit[t] = gate * _p_touch_hit(b, user, id, power, step, t, lvl)
				"effect":
					var v := _effect_value(b, user, id, power, step, t, lvl, dc) * gate
					var harmful := step.has("condition") or bool(step.get("harmful", false))
					total += v if friend != harmful else -v
					var sv := parse_save(String(step.get("save", "none")))
					if not sv[0].is_empty() and immunity(power, step, t).is_empty():
						p_failed[t] = gate * (1.0 - _p_save(t, sv[0], dc))
				"sanity":
					var v := sanity_value(b, step, t) * gate
					total += -v if friend else v
	return total - cost(power)


## Rough worth, in hit points, of a Sanity step against `t`: the Sanity it should
## lose plus the chance of temporary insanity (confused for the rest of the fight).
static func sanity_value(b: Battle, step: Dictionary, t: Creature) -> float:
	if t.sanity == null:
		return 0.0
	var loss := String(step.get("loss", "0"))
	var mad: Dictionary = b.db.conditions.get("mad", {})
	return t.sanity.expected_loss(loss) * SANITY_WEIGHT \
		+ t.sanity.temporary_chance(loss, t.save_total("will")) * float(mad.get("ai_weight", 20)) * HORIZON


static func _p_touch_hit(b: Battle, user: Creature, id: String, power: Dictionary, step: Dictionary, t: Creature, lvl: int) -> float:
	var w := touch_weapon(b, user, id, power, step, lvl)
	var p := clampf((21.0 + user.attack_bonus(w, {}) - t.touch_ac()) / 20.0, 0.05, 0.95)
	return p * (1.0 - Combat.miss_chance(user, t) / 100.0)


## What spending the power costs: a spell slot is worth keeping for a better moment.
static func cost(power: Dictionary) -> float:
	if not power.has("level"):
		return 0.0
	var lv := int(power["level"])
	return 0.5 if lv == 0 else 2.0 * lv * lv


static func _p_save(t: Creature, kind: String, dc: int) -> float:
	return clampf((21.0 + t.save_total(kind) - dc) / 20.0, 0.05, 0.95)


static func _damage_value(b: Battle, user: Creature, id: String, power: Dictionary, step: Dictionary, t: Creature, lvl: int, dc: int) -> float:
	for e in t.effects:
		if ((e as Dictionary).get("blocks_spells", []) as Array).has(id):
			return 0.0
	var avg := average(dice_expr(step, lvl))
	if String(step.get("do", "")) == "touch_attack":
		avg *= _p_touch_hit(b, user, id, power, step, t, lvl) * scaled(step.get("count", 1), lvl)
	else:
		avg *= scaled(step.get("instances", 1), lvl)
		var sv := parse_save(String(step.get("save", "none")))
		if not sv[0].is_empty():
			var ps := _p_save(t, sv[0], dc)
			var keep := 0.5 if sv[1] == "half" else 0.0
			var evasion := sv[0] == "ref" and t.special_abilities.has("evasion")
			avg *= (1.0 - ps) + ps * (0.0 if evasion else keep)
	var hp := float(maxi(t.hp, 0))
	return minf(avg, hp) + (10.0 if avg >= hp else 0.0)


static func _effect_value(b: Battle, user: Creature, id: String, power: Dictionary, step: Dictionary, t: Creature, lvl: int, dc: int) -> float:
	var fx_id := String(step.get("condition", step.get("id", id)))
	if t.has_effect(fx_id) or (step.has("skip_if") and t.has_effect(String(step["skip_if"]))):
		return 0.0
	if t.immunities.has("%s:%d" % [id, user.get_instance_id()]) or not immunity(power, step, t).is_empty():
		return 0.0
	var rounds := minf(_scaled(step.get("rounds", 1), lvl, null), HORIZON)
	var sv := parse_save(String(step.get("save", "none")))
	var p_take := 1.0 if sv[0].is_empty() else 1.0 - _p_save(t, sv[0], dc)
	if step.has("condition"):
		var cond: Dictionary = b.db.conditions.get(String(step["condition"]), {})
		return float(cond.get("ai_weight", 5)) * rounds * p_take
	return mods_value(b, t, step.get("mods", {}), lvl, rounds) * p_take


## Rough hit points a buff is worth to `t` over `rounds` rounds.
static func mods_value(b: Battle, t: Creature, mods: Dictionary, lvl: int, rounds: float) -> float:
	var danger := 0.5
	for x in b.foes_of(t):
		if Grid.creature_distance_ft(t, x as Creature) <= 30:
			danger = 1.0
	var per_round := 0.0
	var once := 0.0
	var ac: Dictionary = mods.get("ac", {})
	for part in ac:
		var gain := int(ac[part]) if part == "dodge" else maxi(0, int(ac[part]) - t._part(String(part)))
		per_round += 0.75 * gain * danger
	per_round += float(mods.get("attack", 0))
	var sv: Dictionary = mods.get("saves", {})
	for k in sv:
		per_round += 0.3 * float(sv[k]) * (3.0 if k == "all" else 1.0)
	if int(mods.get("speed_bonus", 0)) > 0:
		per_round += 0.5
	if bool(mods.get("extra_attack", false)):
		per_round += 7.0 * clampf(float(t.bab) / float(maxi(t.level, 1)), 0.0, 1.0) if t.kind != "monster" else 7.0
	per_round += 0.15 * float(mods.get("miss_chance", 0)) * danger * (2.0 if t.hp * 2 < t.hp_max else 1.0)
	if bool(mods.get("invisible", false)):
		per_round += (2.0 if bool(mods.get("ends_on_attack", false)) else 5.0) * danger
	if bool(mods.get("see_invisible", false)):
		for x in b.foes_of(t):
			if (x as Creature).has_effect("invisible"):
				per_round += 5.0
				break
	if mods.has("images"):
		once += 3.0 * _scaled(mods["images"], lvl, null) * danger
	if mods.has("dr"):
		var absorb := _scaled(mods.get("absorb", 999), lvl, null)
		once += minf(absorb, float(mods["dr"]) * 1.5 * rounds) * danger
	return per_round * rounds + once


# --- Checking records ------------------------------------------------------------------

const STEP_KINDS := ["damage", "touch_attack", "effect", "sanity"]
const TARGET_KINDS := ["self", "creature", "allies", "area"]
const AIMS := ["corner", "square", "self"]
const SHAPES := ["burst", "spread", "cylinder", "cone", "line"]
const ACTIONS := ["standard", "move", "full_round", "free"]
const EFFECT_KEYS := ["ac", "attack", "damage", "saves", "speed_bonus", "extra_attack", "miss_chance", "invisible",
	"ends_on_attack", "see_invisible", "images", "dr", "dr_bypass", "absorb", "blocks_spells", "flee", "no_actions", "helpless",
	"blind", "confused", "dominated", "no_attacks", "no_spells", "speed_max", "speed_quarter", "ability", "items_useless",
	"drain", "recover_check", "ends_on_harm"]
const STEP_KEYS := ["do", "dice", "type", "instances", "instance_name", "save", "touch", "count", "id", "name", "mods",
	"rounds", "condition", "immune_on_save", "repeat_save", "repeat_bonus", "repeat_free", "skip_if", "immune_races",
	"harmful", "if", "living_only", "loss", "bonus"]
const USE_KEYS := ["action", "range", "target", "area", "steps", "dc", "level_from", "element", "trigger", "uses_per_day", "recharge"]
const TARGET_KEYS := ["kind", "who", "types", "within_ft", "count", "aim", "affects", "exclude_same_kind", "sight", "hd_budget"]


## Every problem in the records the engine runs: spells with a use block, monster
## powers, conditions and on-hit riders. Empty means all of them follow data/POWERS.md.
static func validate(db: RulesDB) -> Array[String]:
	var errs: Array[String] = []
	for id in db.spells:
		if (db.spells[id] as Dictionary).has("use"):
			errs.append_array(validate_record(db, "spell " + String(id), db.spells[id], true))
	for id in db.powers:
		errs.append_array(validate_record(db, "power " + String(id), db.powers[id], false))
	for cid in db.conditions:
		for k in (db.conditions[cid] as Dictionary):
			if not (String(k) in EFFECT_KEYS or String(k) in ["name", "ai_weight", "source", "not_modeled", "summary"]):
				errs.append("condition %s: unknown key '%s'" % [cid, k])
	for mid in db.monsters:
		var m: Dictionary = db.monsters[mid]
		for special in m.get("special", []):
			if not db.powers.has(String(special)):
				errs.append("monster %s: no power record for special '%s'" % [mid, special])
			elif is_spell_record(db.powers[String(special)]):
				errs.append("monster %s: '%s' is a spell; prepare it under spellcasting instead" % [mid, special])
		var sc: Dictionary = m.get("spellcasting", {})
		for k in (sc.get("prepared", {}) as Dictionary):
			for v in (sc["prepared"][k] as Array):
				var sid := String(v)
				var rec: Dictionary = db.spells.get(sid, db.powers.get(sid, {}))
				if not is_spell_record(rec) or not rec.has("use"):
					errs.append("monster %s: prepared spell '%s' has no spell record the engine can run" % [mid, sid])
				elif int(rec["level"]) > int(k):
					errs.append("monster %s: '%s' (level %d) cannot go in a level %s slot" % [mid, sid, int(rec["level"]), k])
		if not sc.is_empty() and not String(sc.get("ability", "")) in Abilities.KEYS:
			errs.append("monster %s: spellcasting needs an ability" % mid)
		if m.has("dr") and not ((m["dr"] as Dictionary).has("amount") and (m["dr"] as Dictionary).has("bypass")):
			errs.append("monster %s: dr needs amount and bypass" % mid)
		for a in m.get("attacks", []):
			var atk: Dictionary = a
			if not atk.has("on_hit"):
				continue
			for s in atk["on_hit"]:
				errs.append_array(_validate_step(db, "monster %s %s on_hit" % [mid, String(atk.get("name", "attack"))], s, false))
				if String((s as Dictionary).get("save", "none")) != "none" and not atk.has("dc"):
					errs.append("monster %s: an on_hit save needs a 'dc' on the attack" % mid)
	return errs


static func validate_record(db: RulesDB, where: String, rec: Dictionary, is_spell: bool) -> Array[String]:
	var errs: Array[String] = []
	for k in ["name", "source"]:
		if not rec.has(k):
			errs.append("%s: missing '%s'" % [where, k])
	if not is_spell and not String(rec.get("kind", "")) in ["sp", "su", "ex", "spell"]:
		errs.append("%s: kind must be sp, su, ex or spell" % where)
	if not is_spell and String(rec.get("kind", "")) == "spell" and not rec.has("level"):
		errs.append("%s: a spell needs its level" % where)
	var use: Dictionary = rec.get("use", {})
	if use.is_empty():
		errs.append("%s: missing 'use'" % where)
		return errs
	for k in use:
		if not String(k) in USE_KEYS:
			errs.append("%s: unknown use key '%s'" % [where, k])
	if not String(use.get("action", "standard")) in ACTIONS:
		errs.append("%s: unknown action '%s'" % [where, use["action"]])
	var t: Dictionary = use.get("target", {})
	var kind := String(t.get("kind", ""))
	if not kind in TARGET_KINDS:
		errs.append("%s: unknown target kind '%s'" % [where, kind])
	for k in t:
		if not String(k) in TARGET_KEYS:
			errs.append("%s: unknown target key '%s'" % [where, k])
	if use.has("trigger"):
		if String(use["trigger"]) != "aura":
			errs.append("%s: the only trigger is 'aura'" % where)
		elif kind != "area" or String(t.get("aim", "")) != "self":
			errs.append("%s: an aura is an area centred on its owner (aim self)" % where)
	if use.has("uses_per_day") and int(use["uses_per_day"]) <= 0:
		errs.append("%s: uses_per_day must be at least 1" % where)
	if use.has("recharge") and not _dice_ok(use["recharge"]):
		errs.append("%s: recharge must be dice such as 1d4" % where)
	if t.has("hd_budget") and not (_dice_ok(t["hd_budget"]) or is_scaled_rule(t["hd_budget"])):
		errs.append("%s: hd_budget must be a number or scaled value" % where)
	var needs_range := kind == "creature" or (kind == "area" and String(t.get("aim", "")) != "self")
	if needs_range and String(use.get("range", rec.get("range", ""))).is_empty():
		errs.append("%s: needs a range" % where)
	if kind == "creature" and not String(t.get("who", "enemy")) in ["enemy", "ally", "any"]:
		errs.append("%s: target.who must be enemy, ally or any" % where)
	if kind == "area":
		var a: Dictionary = use.get("area", {})
		var aim_kind := String(t.get("aim", ""))
		if not aim_kind in AIMS:
			errs.append("%s: area aim must be corner, square or self" % where)
		elif aim_kind == "self":
			if not a.has("radius_ft"):
				errs.append("%s: an area on itself needs radius_ft" % where)
		else:
			var shape := String(a.get("shape", ""))
			if not shape in SHAPES:
				errs.append("%s: unknown area shape '%s'" % [where, shape])
			elif shape in ["cone", "line"] and not a.has("length_ft"):
				errs.append("%s: a %s needs length_ft" % [where, shape])
			elif shape in ["burst", "spread", "cylinder"] and not a.has("radius_ft"):
				errs.append("%s: a %s needs radius_ft" % [where, shape])
			if shape in ["cone", "line"] and aim_kind != "square":
				errs.append("%s: a %s is aimed at a square" % [where, shape])
	var steps: Array = use.get("steps", [])
	if steps.is_empty():
		errs.append("%s: no steps" % where)
	var has_save := false
	for s in steps:
		errs.append_array(_validate_step(db, where, s, kind == "area"))
		if String((s as Dictionary).get("save", "none")) != "none":
			has_save = true
	if has_save and not is_spell and not is_spell_record(rec) and not use.has("dc"):
		errs.append("%s: a monster power with a save needs a fixed 'dc'" % where)
	return errs


static func _validate_step(db: RulesDB, where: String, step: Dictionary, in_area: bool) -> Array[String]:
	var errs: Array[String] = []
	var what := String(step.get("do", ""))
	for k in step:
		if not String(k) in STEP_KEYS:
			errs.append("%s: unknown step key '%s'" % [where, k])
	if not what in STEP_KINDS:
		errs.append("%s: unknown step '%s'" % [where, what])
		return errs
	var save := String(step.get("save", "none"))
	if save != "none":
		var sv := parse_save(save)
		if not sv[0] in ["fort", "ref", "will"] or not sv[1] in ["half", "negates"]:
			errs.append("%s: save must look like ref_half or will_negates, not '%s'" % [where, save])
		elif sv[1] == "half" and what != "damage":
			errs.append("%s: only damage can be halved" % where)
	if step.has("if") and not String(step["if"]) in ["hit", "failed"]:
		errs.append("%s: 'if' must be hit or failed" % where)
	if what == "sanity":
		var parts := String(step.get("loss", "")).split("/")
		if parts.size() > 2 or not step.has("loss"):
			errs.append("%s: a sanity step needs a loss such as 1d4/2d6 or 1d6" % where)
		for p in parts:
			if not _dice_ok(String(p)):
				errs.append("%s: bad Sanity loss '%s'" % [where, p])
	if what == "damage" or what == "touch_attack":
		if not _dice_ok(step.get("dice")):
			errs.append("%s: bad dice %s" % [where, str(step.get("dice"))])
		if not step.has("type") and str(step.get("dice")) != "0":
			errs.append("%s: damage needs a type" % where)
	if what == "touch_attack":
		if in_area:
			errs.append("%s: touch attacks go against a creature, not an area" % where)
		if not String(step.get("touch", "ranged")) in ["ranged", "melee"]:
			errs.append("%s: touch must be ranged or melee" % where)
	if what == "effect":
		if step.has("condition"):
			if not db.conditions.has(String(step["condition"])):
				errs.append("%s: no condition '%s' in conditions.json" % [where, step["condition"]])
		else:
			if not step.has("id") or not step.has("mods"):
				errs.append("%s: an effect needs a condition, or an id and mods" % where)
			for k in (step.get("mods", {}) as Dictionary):
				if not String(k) in EFFECT_KEYS:
					errs.append("%s: unknown effect key '%s'" % [where, k])
		if not step.has("rounds"):
			errs.append("%s: an effect needs rounds" % where)
		if bool(step.get("repeat_save", false)) and save == "none":
			errs.append("%s: repeat_save needs a save" % where)
	return errs


static func _dice_ok(d: Variant) -> bool:
	if d is Dictionary:
		var dd: Dictionary = d
		return dd.has("die") and (dd.has("per_level") or dd.has("base"))
	if d is String:
		var e := String(d).strip_edges().to_lower()
		return e.is_valid_int() or RegEx.create_from_string("^\\d*d\\d+([+-]\\d+)?$").search(e) != null
	return false
