class_name HeroBuilder
extends RefCounted
## Builds one of the slice's established 10th-level heroes from data plus the
## player's choices (race, style, weapon, spells, rogue special, signature item).
## build() returns {"creature": Creature, "errors": Array[String]}; any error
## means the build breaks a rule and must not be offered to the player.

const SKILL_ABILITY := {
	"appraise": "int", "balance": "dex", "bluff": "cha", "climb": "str", "concentration": "con",
	"craft": "int", "decipher_script": "int", "diplomacy": "cha", "disable_device": "int",
	"disguise": "cha", "escape_artist": "dex", "forgery": "int", "gather_information": "cha",
	"handle_animal": "cha", "hide": "dex", "intimidate": "cha", "jump": "str",
	"knowledge_arcana": "int", "knowledge_dungeoneering": "int", "knowledge_history": "int",
	"knowledge_local": "int", "knowledge_planes": "int", "knowledge_religion": "int",
	"listen": "wis", "move_silently": "dex", "open_lock": "dex", "perform": "cha",
	"profession": "wis", "ride": "dex", "search": "int", "sense_motive": "wis",
	"sleight_of_hand": "dex", "spellcraft": "int", "spot": "wis", "swim": "str",
	"tumble": "dex", "use_magic_device": "cha", "use_rope": "dex",
}
const ARMOR_CHECK_SKILLS := ["balance", "climb", "escape_artist", "hide", "jump", "move_silently", "sleight_of_hand", "swim", "tumble"]


static func default_choices(db: RulesDB, hero_id: String) -> Dictionary:
	return (db.heroes[hero_id]["default_choices"] as Dictionary).duplicate(true)


static func build(db: RulesDB, hero_id: String, choices: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var c := Creature.new()
	if not db.heroes.has(hero_id):
		errors.append("Unknown hero '%s'" % hero_id)
		return {"creature": c, "errors": errors}
	var hero: Dictionary = db.heroes[hero_id]
	var class_id := String(hero["class"])
	var cls: Dictionary = db.classes[class_id]
	var level := int(hero["level"])
	var race_id := String(choices.get("race", "human"))
	if not db.races.has(race_id):
		errors.append("Unknown race '%s'" % race_id)
		return {"creature": c, "errors": errors}
	var race: Dictionary = db.races[race_id]
	var styles: Dictionary = hero["styles"]
	var style_id := String(choices.get("style", styles.keys()[0]))
	if not styles.has(style_id):
		errors.append("Hero '%s' has no style '%s'" % [hero_id, style_id])
		return {"creature": c, "errors": errors}
	var style: Dictionary = styles[style_id]

	c.id = hero_id
	c.kind = "hero"
	c.name = String(hero["codename"])
	c.class_id = class_id
	c.level = level
	c.race_id = race_id
	c.creature_type = "humanoid"
	c.subtypes.assign([race_id])
	c.size = String(race["size"])
	var size_data: Dictionary = db.sizes[c.size]
	c.size_ac = int(size_data["ac"])
	c.size_attack = int(size_data["attack"])
	c.space_squares = 1
	c.reach_ft = 5

	# Ability scores: the hero's array in the style's priority order, then race.
	var priority: Array = style["ability_priority"]
	var array: Array = hero["ability_array"]
	var scores := {}
	for i in priority.size():
		scores[String(priority[i])] = int(array[i])
	var adjust: Dictionary = race.get("ability_adjust", {})
	for k in adjust:
		scores[k] = int(scores[k]) + int(adjust[k])
	var after_race := scores.duplicate()

	# Feats: the style's package, weapon swaps, class auto feats, race and rogue bonus feats.
	var weapons_allowed: Array = style["weapons"]
	var weapon_id := String(choices.get("weapon", weapons_allowed[0]))
	if not weapons_allowed.has(weapon_id):
		errors.append("Style '%s' does not offer weapon '%s'" % [style_id, weapon_id])
		weapon_id = String(weapons_allowed[0])
	var feat_list: Array[String] = []
	feat_list.assign(style["feats"])
	var swaps: Dictionary = style.get("weapon_feat_swaps", {})
	if swaps.has(weapon_id):
		var swap: Dictionary = swaps[weapon_id]
		var at := feat_list.find(String(swap["replace"]))
		if at >= 0:
			feat_list[at] = String(swap["with"])
	var auto_feats: Array[String] = []
	auto_feats.assign(cls.get("auto_feats", []))
	if int(race.get("bonus_feats", 0)) > 0:
		var bonus_feat := String(choices.get("human_bonus_feat", ""))
		var bonus_options: Array = style.get("human_bonus_feat_options", [])
		if bonus_feat.is_empty():
			errors.append("A human hero needs a bonus feat choice")
		elif not bonus_options.has(bonus_feat):
			errors.append("'%s' is not a bonus feat option for style '%s'" % [bonus_feat, style_id])
		else:
			feat_list.append(bonus_feat)
	var rogue_bonus := 0
	if class_id == "rogue":
		var special := String(choices.get("special_ability", ""))
		var options: Array = cls.get("special_ability_options", [])
		if not options.has(special):
			errors.append("Choose a 10th-level rogue special ability (got '%s')" % special)
		else:
			c.special_abilities.append(special)
			if special == "bonus_feat":
				rogue_bonus = 1
				var extra := String(choices.get("rogue_bonus_feat", ""))
				if extra.is_empty() or not db.feats.has(extra):
					errors.append("The rogue's bonus feat choice is missing or unknown")
				else:
					feat_list.append(extra)
		c.special_abilities.append("evasion")
		c.special_abilities.append("trapfinding")
		if level >= 4:
			c.special_abilities.append("uncanny_dodge")
		if level >= 8:
			c.special_abilities.append("improved_uncanny_dodge")
		c.sneak_attack_dice = ceili(level / 2.0)

	# Level increases (+1 at 4th and 8th): cover unmet prerequisites first.
	var minima := _required_minima(db, feat_list)
	for _n in floori(level / 4.0):
		var target := String(priority[0])
		for key in priority:
			if int(scores[key]) < int(minima.get(String(key), 0)):
				target = String(key)
				break
		scores[target] = int(scores[target]) + 1
	c.base_abilities = scores.duplicate()

	# Magic items: fixed kit plus one signature choice.
	var item_ids: Array[String] = []
	item_ids.assign(hero.get("kit_common", []))
	for it in style.get("kit", []):
		item_ids.append(String(it))
	var signature := String(choices.get("signature_item", ""))
	if not signature.is_empty():
		if not (hero["signature_options"] as Array).has(signature):
			errors.append("'%s' is not a signature item option" % signature)
		else:
			item_ids.append(signature)
	errors.append_array(_check_slots(db, item_ids))
	var final := scores.duplicate()
	var item_ac := {}
	var item_save_bonus := 0
	var item_skills := {}
	for it in item_ids:
		if not db.items.has(it):
			errors.append("Unknown item '%s'" % it)
			continue
		var eff: Dictionary = db.items[it].get("effects", {})
		var eff_abilities: Dictionary = eff.get("ability", {})
		for k in eff_abilities:
			final[k] = int(final[k]) + int(eff_abilities[k])
		var eff_ac: Dictionary = eff.get("ac", {})
		for k in eff_ac:
			item_ac[k] = maxi(int(item_ac.get(k, 0)), int(eff_ac[k]))
		var eff_saves: Dictionary = eff.get("saves", {})
		item_save_bonus = maxi(item_save_bonus, int(eff_saves.get("all", 0)))
		var eff_skills: Dictionary = eff.get("skills", {})
		for k in eff_skills:
			item_skills[k] = maxi(int(item_skills.get(k, 0)), int(eff_skills[k]))
	c.abilities = final
	c.items = item_ids

	# Base attack and saves from the class progressions.
	c.bab = _bab(String(cls["bab"]), level)
	c.caster_level = level if cls.has("spells_per_day") else 0
	c.feats = feat_list.duplicate()
	for f in auto_feats:
		c.feats.append(f)

	# Weapons.
	var enh: Dictionary = db.enhancement
	c.main_weapon = _resolve_weapon(db, weapon_id, int(hero.get("weapon_enhancement", enh.get("weapon", 0))))
	c.weapon_feat_target = weapon_id
	if not _proficient(cls, race, c.feats, weapon_id, db):
		errors.append("%s is not proficient with %s" % [String(cls["name"]), weapon_id])
	if String(c.main_weapon.get("kind", "")) == "bow" and bool(c.main_weapon.get("composite", false)):
		c.main_weapon["strength_rating"] = maxi(0, Abilities.mod(int(c.base_abilities["str"])))
	if style.has("off_hand"):
		var off_id := String(style["off_hand"])
		c.off_weapon = _resolve_weapon(db, off_id, int(enh.get("off_hand", 0)))
		if not _proficient(cls, race, c.feats, off_id, db):
			errors.append("Not proficient with off-hand weapon %s" % off_id)
	if Creature.is_ranged(c.main_weapon):
		c.can_threaten = false
	elif bool(c.main_weapon.get("reach", false)):
		c.reach_ft = 10
		c.threatens_adjacent = bool(c.main_weapon.get("reach_adjacent", false))

	# Feat legality.
	errors.append_array(_check_feats(db, class_id, level, c, style))
	errors.append_array(_check_feat_count(db, cls, level, race, feat_list, rogue_bonus))
	var seen := {}
	for f in c.feats:
		if seen.has(f):
			errors.append("Feat '%s' taken twice" % f)
		seen[f] = true

	# Armor and shield.
	var armor_bonus := 0
	var armor_id := String(style.get("armor", ""))
	if not armor_id.is_empty():
		var a: Dictionary = db.armor[armor_id]
		armor_bonus = int(a["bonus"]) + int(enh.get("armor", 0))
		c.max_dex_bonus = int(a["max_dex"])
		c.armor_check_penalty = int(a["check_penalty"])
		c.armor_category = String(a["category"])
		if not (cls["armor_proficiency"] as Array).has(c.armor_category):
			errors.append("%s is not proficient with %s armor" % [String(cls["name"]), c.armor_category])
	c.ac_parts["armor"] = maxi(armor_bonus, int(item_ac.get("armor", 0)))
	var shield_id := String(style.get("shield", ""))
	if not shield_id.is_empty():
		var s: Dictionary = db.shields[shield_id]
		c.ac_parts["shield"] = int(s["bonus"]) + int(enh.get("shield", 0))
		c.armor_check_penalty += int(s["check_penalty"])
		if not (cls["armor_proficiency"] as Array).has("shield"):
			errors.append("%s is not proficient with shields" % String(cls["name"]))
	c.ac_parts["natural"] = int(item_ac.get("natural", 0))
	c.ac_parts["deflection"] = int(item_ac.get("deflection", 0))
	c.ac_parts["dodge"] = 0

	# Hit points: maximum at 1st level, average rounded up after (house rule).
	var hd := int(cls["hit_die"])
	var con_mod := Abilities.mod(int(final["con"]))
	c.hp_max = hd + (level - 1) * (floori(hd / 2.0) + 1) + con_mod * level
	if c.has_feat("toughness"):
		c.hp_max += 3
	c.hp = c.hp_max

	# Saving throws.
	var class_saves: Dictionary = cls["saves"]
	var race_all := 0
	for sb in race.get("save_bonuses", []):
		if String(sb["vs"]) == "all":
			race_all += int(sb["bonus"])
	var save_ability := {"fort": "con", "ref": "dex", "will": "wis"}
	var save_feat := {"fort": "great_fortitude", "ref": "lightning_reflexes", "will": "iron_will"}
	for s in ["fort", "ref", "will"]:
		var total := _save(String(class_saves[s]), level) + Abilities.mod(int(final[save_ability[s]]))
		total += item_save_bonus + race_all
		if c.has_feat(save_feat[s]):
			total += 2
		c.saves[s] = total

	# Initiative, speed, senses.
	c.initiative = Abilities.mod(int(final["dex"])) + (4 if c.has_feat("improved_initiative") else 0)
	c.speed_ft = int(race["base_speed"])
	if (c.armor_category == "medium" or c.armor_category == "heavy") and not bool(race.get("speed_unaffected_by_armor", false)):
		c.speed_ft = int(db.armor_speed.get(str(c.speed_ft), c.speed_ft))
	c.vision = String(race.get("vision", "normal"))
	c.darkvision_ft = int(race.get("darkvision_ft", 0))

	# Skills.
	c.skills = _allocate_skills(cls, race, level, int(after_race["int"]), hero["skill_priority"], item_skills, c)

	# Spellcasting.
	if cls.has("spells_per_day"):
		c.casting_ability = String(cls["casting_ability"])
		c.caster_level = level
		c.spell_slots = Spellcasting.slots_per_day(cls, level, int(final[c.casting_ability]))
		var book: Array[String] = []
		book.assign(choices.get("spellbook", []))
		var mod_at_first := Abilities.mod(int(after_race[c.casting_ability]))
		errors.append_array(Spellcasting.validate_spellbook(db, cls, level, mod_at_first, book))
		for cantrip in db.pool_spell_ids(0):
			if not book.has(cantrip):
				book.append(cantrip)
		c.spellbook = book
		var prepared: Dictionary = choices.get("prepared", {})
		if prepared.is_empty():
			prepared = Spellcasting.auto_prepare(db, c.spellbook, c.spell_slots)
		errors.append_array(Spellcasting.validate_prepared(db, c.spellbook, prepared, c.spell_slots))
		c.prepared = prepared.duplicate(true)

	# Sanity: Wisdom x 5, using Wisdom before magic items (house rule).
	c.sanity = SanityTracker.new(int(c.base_abilities["wis"]), 0, db.house_rules)
	return {"creature": c, "errors": errors}


static func _bab(progression: String, level: int) -> int:
	match progression:
		"good":
			return level
		"average":
			return floori(level * 3 / 4.0)
		_:
			return floori(level / 2.0)


static func _save(progression: String, level: int) -> int:
	if progression == "good":
		return 2 + floori(level / 2.0)
	return floori(level / 3.0)


static func _required_minima(db: RulesDB, feat_list: Array[String]) -> Dictionary:
	var minima := {}
	for f in feat_list:
		if not db.feats.has(f):
			continue
		var req: Dictionary = db.feats[f].get("prereq", {}).get("ability", {})
		for k in req:
			minima[k] = maxi(int(minima.get(k, 0)), int(req[k]))
	return minima


static func _resolve_weapon(db: RulesDB, weapon_id: String, enhancement: int) -> Dictionary:
	var w: Dictionary = (db.weapons[weapon_id] as Dictionary).duplicate(true)
	w["id"] = weapon_id
	w["enhancement"] = enhancement
	return w


static func _proficient(cls: Dictionary, race: Dictionary, feats: Array[String], weapon_id: String, db: RulesDB) -> bool:
	var w: Dictionary = db.weapons[weapon_id]
	var category := String(w["category"])
	var profs: Array = cls["weapon_proficiency"]
	if category != "exotic" and profs.has(category):
		return true
	if profs.has(weapon_id):
		return true
	if (race.get("weapon_proficiency", []) as Array).has(weapon_id):
		return true
	if (race.get("weapon_familiarity", []) as Array).has(weapon_id) and profs.has("martial"):
		return true
	return category == "exotic" and feats.has("exotic_weapon_proficiency")


static func _check_slots(db: RulesDB, item_ids: Array[String]) -> Array[String]:
	var errors: Array[String] = []
	var used := {}
	for it in item_ids:
		if not db.items.has(it):
			continue
		var slot := String(db.items[it]["slot"])
		used[slot] = int(used.get(slot, 0)) + 1
	for slot in used:
		if int(used[slot]) > int(db.slot_capacity.get(slot, 1)):
			errors.append("Too many items in the %s slot" % slot)
	return errors


static func _check_feats(db: RulesDB, class_id: String, level: int, c: Creature, style: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for f in c.feats:
		if not db.feats.has(f):
			errors.append("Unknown feat '%s'" % f)
			continue
		var req: Dictionary = db.feats[f].get("prereq", {})
		var abil: Dictionary = req.get("ability", {})
		for k in abil:
			if int(c.base_abilities[k]) < int(abil[k]):
				errors.append("%s needs %s %d (has %d)" % [f, k, int(abil[k]), int(c.base_abilities[k])])
		if c.bab < int(req.get("bab", 0)):
			errors.append("%s needs base attack +%d" % [f, int(req["bab"])])
		if req.has("fighter_level") and (class_id != "fighter" or level < int(req["fighter_level"])):
			errors.append("%s needs fighter level %d" % [f, int(req["fighter_level"])])
		if req.has("caster_level") and c.caster_level < int(req["caster_level"]):
			errors.append("%s needs caster level %d" % [f, int(req["caster_level"])])
		for needed in req.get("feats", []):
			if not c.feats.has(String(needed)):
				errors.append("%s needs the feat %s" % [f, String(needed)])
		if bool(req.get("shield_proficiency", false)) and String(style.get("shield", "")).is_empty():
			errors.append("%s needs a shield" % f)
	return errors


static func _check_feat_count(db: RulesDB, cls: Dictionary, level: int, race: Dictionary, feat_list: Array[String], rogue_bonus: int) -> Array[String]:
	var errors: Array[String] = []
	var general_slots := 1 + floori(level / 3.0) + int(race.get("bonus_feats", 0)) + rogue_bonus
	var class_slots := 0
	for lv in cls.get("bonus_feat_levels", []):
		if int(lv) <= level:
			class_slots += 1
	var class_tag := String(cls.get("bonus_feat_list", ""))
	var general_only := 0
	for f in feat_list:
		if not db.feats.has(f):
			continue
		var tags: Array = db.feats[f].get("tags", [])
		if class_tag.is_empty() or not tags.has(class_tag):
			general_only += 1
	if feat_list.size() != general_slots + class_slots:
		errors.append("Feat count %d does not match %d slots (%d general, %d class bonus)" % [feat_list.size(), general_slots + class_slots, general_slots, class_slots])
	if general_only > general_slots:
		errors.append("%d feats need general slots but only %d exist" % [general_only, general_slots])
	return errors


static func _allocate_skills(cls: Dictionary, race: Dictionary, level: int, int_score: int, priority: Array, item_skills: Dictionary, c: Creature) -> Dictionary:
	var per_level := maxi(1, int(cls["skill_points"]) + Abilities.mod(int_score))
	var points := per_level * (level + 3)
	var bonus_points: Dictionary = race.get("bonus_skill_points", {})
	points += int(bonus_points.get("first_level", 0)) + int(bonus_points.get("per_level", 0)) * (level - 1)
	var max_ranks := level + 3
	var class_skills: Array = cls["class_skills"]
	var out := {}
	for skill in priority:
		var s := String(skill)
		if not class_skills.has(s) or points <= 0:
			continue
		var ranks := mini(max_ranks, points)
		points -= ranks
		out[s] = {"ranks": ranks}
	var race_skills: Dictionary = race.get("skill_bonuses", {})
	for s in SKILL_ABILITY:
		var ranks := int(out.get(s, {}).get("ranks", 0))
		var misc := int(race_skills.get(s, 0)) + int(item_skills.get(s, 0))
		if ranks == 0 and misc == 0:
			continue
		var total := ranks + c.ability_mod(SKILL_ABILITY[s]) + misc
		if ARMOR_CHECK_SKILLS.has(s):
			total += c.armor_check_penalty
		if s == "hide" and c.size == "small":
			total += 4
		out[s] = {"ranks": ranks, "total": total}
	return out
