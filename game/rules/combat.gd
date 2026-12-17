class_name Combat
extends RefCounted
## Attack and saving-throw resolution. Everything returns a plain report
## Dictionary so the combat log, replays and tests can read exactly what happened.


static func is_flanked_by(attacker: Creature, target: Creature, allies: Array) -> bool:
	for ally in allies:
		if Grid.is_flanking(attacker, ally, target):
			return true
	return false


## Whether `viewer` can see `target`: not while blinded, and not an invisible
## target unless the viewer sees invisible.
static func can_see(viewer: Creature, target: Creature) -> bool:
	if viewer.is_blind():
		return false
	return not target.has_effect("invisible") or viewer.has_effect("see_invisibility")


## Miss chance from concealment: an unseen (invisible) target has total
## concealment (50%); effects such as a cloaker's shadow shift give 20%.
static func miss_chance(attacker: Creature, target: Creature) -> int:
	var pct := target.concealment()
	if not can_see(attacker, target):
		pct = maxi(pct, 50)
	return pct


## Sneak attack needs a flanked target or one denied its Dex bonus; ranged sneak
## attacks only within 30 ft; creatures immune to critical hits are immune.
## Concealment also blocks it.
static func sneak_attack_applies(attacker: Creature, target: Creature, weapon: Dictionary, flanked: bool, distance_ft: int) -> bool:
	if attacker.sneak_attack_dice <= 0 or target.immune_to_crits or miss_chance(attacker, target) > 0:
		return false
	if Creature.is_ranged(weapon) and distance_ft > 30:
		return false
	return flanked or target.is_denied_dex()


## One attack roll. options: allies (Array of Creature, for flanking), distance_ft,
## attack_index, power_attack, touch, two_weapon, off_hand, rapid_shot,
## into_melee (ranged attack at a target engaged with the attacker's ally), aoo,
## ac_bonus (situational AC: cover, Dodge, Mobility).
## An invisible attacker gets +2 and the target loses its Dex bonus to AC.
## Plain invisibility ends after the attack.
static func attack(attacker: Creature, target: Creature, weapon: Dictionary, dice: Dice, options: Dictionary = {}) -> Dictionary:
	var unseen := not can_see(target, attacker)
	var was_denied := target.denied_dex
	if unseen:
		target.denied_dex = true
	var r := _attack(attacker, target, weapon, dice, options, unseen)
	target.denied_dex = was_denied
	r["unseen_attacker"] = unseen
	var inv := attacker.get_effect("invisible")
	if not inv.is_empty() and bool(inv.get("ends_on_attack", false)):
		attacker.remove_effect("invisible")
		r["invisibility_ended"] = true
	return r


static func _attack(attacker: Creature, target: Creature, weapon: Dictionary, dice: Dice, options: Dictionary, unseen: bool) -> Dictionary:
	var opts := options.duplicate()
	var dist := int(opts.get("distance_ft", Grid.creature_distance_ft(attacker, target)))
	opts["distance_ft"] = dist
	var flanked := false
	if not Creature.is_ranged(weapon):
		flanked = is_flanked_by(attacker, target, opts.get("allies", []))
	var bonus := attacker.attack_bonus(weapon, opts) + (2 if flanked else 0) + (2 if unseen else 0)
	if target.is_helpless() and not Creature.is_ranged(weapon):
		bonus += 4
	var into_melee := Creature.is_ranged(weapon) and bool(opts.get("into_melee", false)) and not attacker.has_feat("precise_shot")
	if into_melee:
		bonus -= 4
	var target_ac := target.touch_ac() if bool(opts.get("touch", false)) else target.ac()
	target_ac += int(opts.get("ac_bonus", 0))
	var images := int(target.get_effect("mirror_image").get("images", 0))
	if images > 0 and can_see(attacker, target) and dice.die(images + 1) > 1:
		# The attack goes at one of the figments (AC 10 + size + Dex); a hit pops it.
		var image_ac := 10 + target.size_ac + target.ability_mod("dex")
		var iroll := dice.d20()
		var popped := iroll == 20 or (iroll != 1 and iroll + bonus >= image_ac)
		if popped:
			var e := target.get_effect("mirror_image")
			e["images"] = images - 1
			if images - 1 <= 0:
				target.remove_effect("mirror_image")
		return {
			"attacker": attacker.name, "target": target.name, "weapon": String(weapon.get("name", "")),
			"roll": iroll, "bonus": bonus, "total": iroll + bonus, "ac": image_ac, "hit": false,
			"image": true, "image_popped": popped, "images_left": maxi(0, images - (1 if popped else 0)),
			"flanked": flanked, "threat": false, "crit": false, "damage": 0, "sneak_dice": 0,
			"sneak_damage": 0, "distance_ft": dist, "aoo": bool(opts.get("aoo", false)),
			"into_melee": into_melee, "concealed_miss": false, "dr_prevented": 0,
		}
	var roll := dice.d20()
	var hit := roll == 20 or (roll != 1 and roll + bonus >= target_ac)
	var r := {
		"attacker": attacker.name, "target": target.name, "weapon": String(weapon.get("name", "")),
		"roll": roll, "bonus": bonus, "total": roll + bonus, "ac": target_ac, "hit": hit,
		"flanked": flanked, "threat": false, "crit": false, "damage": 0,
		"sneak_dice": 0, "sneak_damage": 0, "distance_ft": dist,
		"aoo": bool(opts.get("aoo", false)), "into_melee": into_melee, "concealed_miss": false,
		"dr_prevented": 0,
	}
	if not hit:
		return r
	var chance := miss_chance(attacker, target)
	if chance > 0:
		var pct := dice.percentile()
		r["miss_chance"] = chance
		r["miss_chance_roll"] = pct
		if pct <= chance:
			r["hit"] = false
			r["concealed_miss"] = true
			return r
	if roll >= attacker.threat_min(weapon):
		r["threat"] = true
		if not target.immune_to_crits:
			var confirm := dice.d20()
			r["confirm_roll"] = confirm
			r["crit"] = confirm == 20 or (confirm != 1 and confirm + bonus >= target_ac)
	if bool(weapon.get("no_damage", false)):
		# A touch that only delivers a spell (touch of madness): the hit is all it needs.
		return r
	var times := int(weapon.get("crit_mult", 2)) if bool(r["crit"]) else 1
	var dmg := 0
	for i in times:
		dmg += dice.roll_expr(attacker.damage_dice(weapon)) + attacker.damage_bonus(weapon, opts)
	if sneak_attack_applies(attacker, target, weapon, flanked, dist):
		var sneak := dice.roll(attacker.sneak_attack_dice, 6)
		r["sneak_dice"] = attacker.sneak_attack_dice
		r["sneak_damage"] = sneak
		dmg += sneak
		if attacker.special_abilities.has("crippling_strike"):
			target.ability_damage["str"] = int(target.ability_damage.get("str", 0)) + 2
			r["crippling_strike"] = 2
	dmg = maxi(1, dmg)
	var prevented := apply_damage_reduction(target, dmg, weapon)
	r["dr_prevented"] = prevented
	dmg -= prevented
	target.hp -= dmg
	r["damage"] = dmg
	return r


const ENERGY := ["fire", "cold", "electricity", "acid", "sonic", "force"]


## Whether a weapon gets through damage reduction "/bypass": the right material,
## the right kind of damage (a mace against 5/bludgeoning), or any magic weapon
## against "/magic".
static func bypasses_dr(weapon: Dictionary, bypass: String) -> bool:
	if bypass.is_empty():
		return false
	if String(weapon.get("material", "")) == bypass or (weapon.get("types", []) as Array).has(bypass):
		return true
	return bypass == "magic" and int(weapon.get("enhancement", 0)) > 0


## Damage reduction from effects such as stoneskin (10/adamantine, absorbing up
## to its limit before it is used up) or a gibbering mouther's 5/bludgeoning.
## Energy (a scorching ray's fire) ignores it, as in the SRD. Returns the damage prevented.
static func apply_damage_reduction(target: Creature, dmg: int, weapon: Dictionary) -> int:
	if ENERGY.has(String(weapon.get("damage_type", ""))):
		return 0
	for e in target.effects:
		var amount := int(e.get("dr", 0))
		if amount <= 0:
			continue
		if bypasses_dr(weapon, String(e.get("dr_bypass", ""))):
			continue
		var prevented := mini(dmg, amount)
		if e.has("absorb"):
			prevented = mini(prevented, int(e["absorb"]))
			e["absorb"] = int(e["absorb"]) - prevented
			if int(e["absorb"]) <= 0:
				target.remove_effect(String(e["id"]))
		return prevented
	return 0


## A saving throw. A natural 1 always fails and a natural 20 always succeeds.
## `bonus` is a situational bonus (+2 for a dominated creature ordered against its nature).
static func saving_throw(c: Creature, kind: String, dc: int, dice: Dice, bonus: int = 0) -> Dictionary:
	var roll := dice.d20()
	var total := roll + c.save_total(kind) + bonus
	var success := roll == 20 or (roll != 1 and total >= dc)
	return {"roll": roll, "total": total, "dc": dc, "success": success}


## Area damage with a save for half. Evasion (light or no armor) turns a
## successful Reflex save into no damage; improved evasion also halves a failure.
static func area_damage(target: Creature, rolled: int, save_kind: String, dc: int, dice: Dice) -> Dictionary:
	var s := saving_throw(target, save_kind, dc, dice)
	var evasion := save_kind == "ref" and (target.special_abilities.has("evasion") or target.special_abilities.has("improved_evasion"))
	if target.armor_category == "medium" or target.armor_category == "heavy":
		evasion = false
	var dmg := rolled
	if bool(s["success"]):
		dmg = 0 if evasion else floori(rolled / 2.0)
	elif evasion and target.special_abilities.has("improved_evasion"):
		dmg = floori(rolled / 2.0)
	target.hp -= dmg
	return {"target": target.name, "save": s, "damage": dmg, "evasion": evasion}


## Initiative order: highest total first, ties to the higher modifier.
static func roll_initiative(creatures: Array, dice: Dice) -> Array:
	var rolls: Array = []
	for c in creatures:
		rolls.append({"c": c, "total": dice.d20() + int(c.initiative), "mod": int(c.initiative)})
	rolls.sort_custom(func(a, b): return a["total"] > b["total"] or (a["total"] == b["total"] and a["mod"] > b["mod"]))
	return rolls.map(func(e): return e["c"])
