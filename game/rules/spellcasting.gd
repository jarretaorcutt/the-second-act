class_name Spellcasting
extends RefCounted
## Wizard spell slots, spellbook limits, preparation, and the numbers spells use.


static func max_spell_level(cls: Dictionary, level: int) -> int:
	var table: Dictionary = cls.get("spells_per_day", {})
	if not table.has(str(level)):
		return -1
	return (table[str(level)] as Array).size() - 1


## Slots per spell level (index 0 = cantrips), including bonus spells for a high
## casting ability. A score below 10 + spell level cannot cast that level.
static func slots_per_day(cls: Dictionary, level: int, ability_score: int) -> Array[int]:
	var out: Array[int] = []
	var table: Dictionary = cls.get("spells_per_day", {})
	if not table.has(str(level)):
		return out
	var base: Array = table[str(level)]
	var mod := Abilities.mod(ability_score)
	for sl in base.size():
		var n := int(base[sl])
		if ability_score < 10 + sl:
			n = 0
		elif sl > 0:
			n += Abilities.bonus_spells(mod, sl)
		out.append(n)
	return out


## Most spells of level L or higher the spellbook may hold. The slice counts only
## the free spells a wizard gains: (3 + Int modifier) at 1st level, then 2 per level,
## each of a level the wizard could cast when it was learned.
static func spellbook_caps(cls: Dictionary, level: int, mod_at_first: int) -> Dictionary:
	var caps := {}
	for l in range(1, max_spell_level(cls, level) + 1):
		caps[l] = 0
	for lv in range(1, level + 1):
		var gained := (3 + mod_at_first) if lv == 1 else 2
		for l in range(1, max_spell_level(cls, lv) + 1):
			caps[l] = int(caps[l]) + gained
	return caps


static func validate_spellbook(db: RulesDB, cls: Dictionary, level: int, mod_at_first: int, book: Array[String]) -> Array[String]:
	var errors: Array[String] = []
	var top := max_spell_level(cls, level)
	var seen := {}
	var counts := {}
	for id in book:
		if seen.has(id):
			errors.append("Spell '%s' is in the spellbook twice" % id)
			continue
		seen[id] = true
		if not db.spells.has(id):
			errors.append("Unknown spell '%s'" % id)
			continue
		var s: Dictionary = db.spells[id]
		if String(s.get("pool", "")) != "included":
			errors.append("'%s' is not in the slice's spell pool" % id)
			continue
		var sl := int(s["level"])
		if sl == 0:
			continue
		if sl > top:
			errors.append("'%s' is level %d; a level %d wizard casts up to level %d" % [id, sl, level, top])
			continue
		counts[sl] = int(counts.get(sl, 0)) + 1
	var caps := spellbook_caps(cls, level, mod_at_first)
	for l in caps:
		var at_or_above := 0
		for k in counts:
			if int(k) >= int(l):
				at_or_above += int(counts[k])
		if at_or_above > int(caps[l]):
			errors.append("Too many spells of level %d or higher: %d (limit %d)" % [int(l), at_or_above, int(caps[l])])
	return errors


## prepared: {"0": [...], "1": [...], ...}. A spell may fill a slot of its own level
## or higher.
static func validate_prepared(db: RulesDB, book: Array[String], prepared: Dictionary, slots: Array[int]) -> Array[String]:
	var errors: Array[String] = []
	for key in prepared:
		var slot_level := int(key)
		var list: Array = prepared[key]
		if slot_level < 0 or slot_level >= slots.size():
			errors.append("No spell slots of level %d" % slot_level)
			continue
		if list.size() > slots[slot_level]:
			errors.append("%d spells prepared in level %d slots, but there are only %d" % [list.size(), slot_level, slots[slot_level]])
		for v in list:
			var id := String(v)
			if not book.has(id):
				errors.append("'%s' is prepared but not in the spellbook" % id)
				continue
			var sl := int(db.spells[id]["level"])
			if sl > slot_level:
				errors.append("'%s' (level %d) cannot go in a level %d slot" % [id, sl, slot_level])
	return errors


## Fills every slot with spells of that level from the book, in rotation.
static func auto_prepare(db: RulesDB, book: Array[String], slots: Array[int]) -> Dictionary:
	var out := {}
	for sl in slots.size():
		var options: Array[String] = []
		for id in book:
			if int(db.spells[id]["level"]) == sl:
				options.append(id)
		options.sort()
		var list: Array = []
		if not options.is_empty():
			for i in slots[sl]:
				list.append(options[i % options.size()])
		out[str(sl)] = list
	return out


## Uses up one prepared copy of a spell, from the lowest slot level holding it.
## Returns the slot level used, or -1 if none is prepared.
static func expend(c: Creature, spell_id: String) -> int:
	var keys := c.prepared.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for k in keys:
		var list: Array = c.prepared[k]
		var at := list.find(spell_id)
		if at >= 0:
			list.remove_at(at)
			return int(k)
	return -1


static func save_dc(spell_level: int, ability_mod: int) -> int:
	return 10 + spell_level + ability_mod


static func spell_dc(db: RulesDB, caster: Creature, spell_id: String) -> int:
	return save_dc(int(db.spells[spell_id]["level"]), caster.ability_mod(caster.casting_ability))


static func range_ft(db: RulesDB, range_name: String, caster_level: int) -> int:
	var r: Dictionary = db.spell_ranges.get(range_name, {})
	match range_name:
		"close":
			return int(r["base_ft"]) + int(r["per_two_levels_ft"]) * floori(caster_level / 2.0)
		"medium", "long":
			return int(r["base_ft"]) + int(r["per_level_ft"]) * caster_level
	return 0


## Sanity cost of casting, per the house rule (only Mythos magic costs Sanity).
static func sanity_cost(db: RulesDB, spell_id: String) -> int:
	var s: Dictionary = db.spells[spell_id]
	var rule: Dictionary = db.house_rules.get("spell_sanity_cost", {})
	if String(rule.get("mode", "mythos_only")) == "mythos_only" and not bool(s.get("mythos", false)):
		return 0
	return int(s["level"])


## Casts an area damage spell (fireball, lightning bolt, cone of cold) outside a
## battle, at chosen targets: one damage roll, each target saves separately.
## Reads the spell's first damage step (data/POWERS.md).
static func cast_area_damage(db: RulesDB, caster: Creature, spell_id: String, targets: Array, dice: Dice) -> Dictionary:
	var spell: Dictionary = db.spells[spell_id]
	var step := {}
	for s in (spell.get("use", {}) as Dictionary).get("steps", []):
		if String((s as Dictionary).get("do", "")) == "damage":
			step = s
			break
	if step.is_empty():
		return {"cast": false, "reason": "'%s' deals no area damage" % spell_id}
	var slot := expend(caster, spell_id)
	if slot < 0:
		return {"cast": false, "reason": "'%s' is not prepared" % spell_id}
	var expr := Powers.dice_expr(step, caster.caster_level)
	var rolled := dice.roll_expr(expr)
	var dc := spell_dc(db, caster, spell_id)
	var kind := Powers.parse_save(String(step.get("save", "ref_half")))[0]
	var results: Array = []
	for t in targets:
		results.append(Combat.area_damage(t, rolled, kind, dc, dice))
	var cost := sanity_cost(db, spell_id)
	if cost > 0 and caster.sanity != null:
		caster.sanity.lose(cost)
	return {"cast": true, "slot": slot, "dice": expr, "rolled": rolled, "dc": dc, "results": results, "sanity_cost": cost}
