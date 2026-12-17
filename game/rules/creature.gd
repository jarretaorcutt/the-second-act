class_name Creature
extends RefCounted
## One combatant: a hero from HeroBuilder or a monster from RulesDB.make_monster().
## Holds final numbers plus temporary effects (spells, conditions). The rules that
## use them live in Combat, Grid, Battle, Spellcasting and SanityTracker.

const RANGED_KINDS := ["bow", "crossbow", "ray", "thrown"]

var id: String = ""
var name: String = ""
var kind: String = "monster"
var class_id: String = ""
var level: int = 0
var race_id: String = ""
var creature_type: String = "humanoid"
var subtypes: Array[String] = []
var size: String = "medium"
var size_ac: int = 0
var size_attack: int = 0
var space_squares: int = 1
var reach_ft: int = 5
var threatens_adjacent: bool = true
var can_threaten: bool = true
var abilities: Dictionary = {}
var base_abilities: Dictionary = {}
var bab: int = 0
var hp_max: int = 0
var hp: int = 0
var ac_parts: Dictionary = {"armor": 0, "shield": 0, "natural": 0, "deflection": 0, "dodge": 0}
var max_dex_bonus: int = 99
var armor_check_penalty: int = 0
var armor_category: String = ""
var fixed_ac: Dictionary = {}
var saves: Dictionary = {"fort": 0, "ref": 0, "will": 0}
var initiative: int = 0
var speed_ft: int = 30
var fly_ft: int = 0
var vision: String = "normal"
var darkvision_ft: int = 0
var feats: Array[String] = []
var weapon_feat_target: String = ""
var main_weapon: Dictionary = {}
var off_weapon: Dictionary = {}
var ranged_weapon: Dictionary = {}
var monster_attacks: Array = []
var immune_to_crits: bool = false
var can_be_flanked: bool = true
var sneak_attack_dice: int = 0
var special_abilities: Array[String] = []
var special: Array[String] = []
var flat_footed: bool = false
var denied_dex: bool = false
var position: Vector2i = Vector2i.ZERO
var skills: Dictionary = {}
var spell_slots: Array[int] = []
var spellbook: Array[String] = []
var prepared: Dictionary = {}
var caster_level: int = 0
var casting_ability: String = ""
## Added to the save DCs of this caster's spells (a Madness cleric's Insanity score).
var spell_dc_bonus: int = 0
var sanity: SanityTracker = null
var items: Array[String] = []
var conditions: Array[String] = []
var ability_damage: Dictionary = {}

# Battle state.
var side: String = ""
var ai: String = ""
var effects: Array[Dictionary] = []
var aoo_used: int = 0
var aoo_moved_targets: Array[int] = []
var power_attack: int = 0
var immunities: Array[String] = []
var memory: Dictionary = {}


## Modifier for an ability after ability damage or drain and effects such as
## corporeal instability (Dexterity -4).
func ability_mod(key: String) -> int:
	var score := int(abilities.get(key, 10)) - int(ability_damage.get(key, 0))
	for e in effects:
		score += int((e.get("ability", {}) as Dictionary).get(key, 0))
	return Abilities.mod(score)


## What monsters.json says beyond what RulesDB.make_monster reads: Hit Dice, base
## attack bonus (for touch spells), spellcasting, spell-like caster level and
## damage reduction. Battle.add calls it.
func apply_monster_data(m: Dictionary) -> void:
	if bool(memory.get("monster_data", false)):
		return
	memory["monster_data"] = true
	level = int(m.get("hd", level))
	bab = int(m.get("bab", bab))
	caster_level = int(m.get("caster_level", caster_level))
	var sc: Dictionary = m.get("spellcasting", {})
	if not sc.is_empty():
		caster_level = int(sc.get("caster_level", caster_level))
		casting_ability = String(sc.get("ability", ""))
		spell_dc_bonus = int(sc.get("dc_bonus", 0))
		prepared = (sc.get("prepared", {}) as Dictionary).duplicate(true)
		skills["concentration"] = {"total": int(sc.get("concentration", ability_mod("con")))}
	var dr: Dictionary = m.get("dr", {})
	if not dr.is_empty():
		effects.append({"id": "damage_reduction", "name": "Damage reduction %d/%s" % [int(dr["amount"]), String(dr["bypass"])],
			"dr": int(dr["amount"]), "dr_bypass": String(dr["bypass"])})


func has_feat(feat_id: String) -> bool:
	return feats.has(feat_id)


func rogue_level() -> int:
	return level if class_id == "rogue" else 0


func is_down() -> bool:
	return hp <= 0


# --- Effects (spells and conditions) -------------------------------------------
# An effect is a Dictionary with an "id", a "name", "rounds", and any of the
# effect keys in data/POWERS.md: "ac" {part: bonus}, "attack", "damage",
# "saves" {kind or "all": bonus}, "speed_bonus", "extra_attack", "miss_chance",
# "invisible", "images", "dr", "absorb", "blocks_spells", "flee", "no_actions",
# "helpless", "blind", "confused", "dominated", "no_attacks", "no_spells",
# "speed_max", "speed_quarter", "ability", "items_useless", "drain",
# "recover_check", "ends_on_harm".

func add_effect(effect: Dictionary) -> void:
	remove_effect(String(effect["id"]))
	effects.append(effect)


func remove_effect(effect_id: String) -> void:
	for i in range(effects.size() - 1, -1, -1):
		if String(effects[i]["id"]) == effect_id:
			effects.remove_at(i)


func has_effect(effect_id: String) -> bool:
	return not get_effect(effect_id).is_empty()


func get_effect(effect_id: String) -> Dictionary:
	for e in effects:
		if String(e["id"]) == effect_id:
			return e
	return {}


func _effects_sum(key: String) -> int:
	var total := 0
	for e in effects:
		total += int(e.get(key, 0))
	return total


## Bonuses of the same type do not stack, except dodge bonuses.
func _effect_ac(part: String) -> int:
	var best := 0
	var dodge_total := 0
	for e in effects:
		var ac_fx: Dictionary = e.get("ac", {})
		if ac_fx.has(part):
			best = maxi(best, int(ac_fx[part]))
			dodge_total += int(ac_fx[part])
	return dodge_total if part == "dodge" else best


func _any_effect(key: String) -> Dictionary:
	for e in effects:
		if bool(e.get(key, false)):
			return e
	return {}


## Panicked or anything else that makes it run from the source.
func is_panicked() -> bool:
	return not _any_effect("flee").is_empty()


## Paralyzed, or anything else that takes away its actions.
func cannot_act() -> bool:
	return not _any_effect("no_actions").is_empty()


func cannot_act_reason() -> String:
	return String(_any_effect("no_actions").get("name", "unable to act")).to_lower()


## Helpless (paralyzed, held): Dexterity counts as 0, melee attacks get +4.
func is_helpless() -> bool:
	return not _any_effect("helpless").is_empty()


## Blinded: cannot see, so every opponent has total concealment against it and it
## loses its Dexterity bonus against their attacks (Combat.can_see).
func is_blind() -> bool:
	return not _any_effect("blind").is_empty()


## The effect making it confused (rolls on the confusion table each turn), or {}.
func confusion() -> Dictionary:
	return _any_effect("confused")


## Dominated: fights for whoever dominated it (Battle switches its side).
func is_dominated() -> bool:
	return not _any_effect("dominated").is_empty()


## Cannot make attacks (corporeal instability: it cannot hold a weapon).
func cannot_attack() -> bool:
	return not _any_effect("no_attacks").is_empty()


## Cannot cast spells (corporeal instability).
func cannot_cast() -> bool:
	return not _any_effect("no_spells").is_empty()


## The first effect that carries `key`, or {}.
func effect_with(key: String) -> Dictionary:
	return _any_effect(key)


## The name of the effect granting an extra attack in a full attack (haste), or "".
func extra_attack_source() -> String:
	var e := _any_effect("extra_attack")
	return "" if e.is_empty() else String(e.get("name", e["id"])).to_lower()


func concealment() -> int:
	var best := 0
	for e in effects:
		best = maxi(best, int(e.get("miss_chance", 0)))
	return best


const SAVE_ABILITY := {"fort": "con", "ref": "dex", "will": "wis"}


## A save with effects, and with any change to its ability since the save was
## worked out (Wisdom drain lowers Will; corporeal instability's -4 Dex lowers Reflex).
func save_total(kind_key: String) -> int:
	var total := int(saves[kind_key])
	for e in effects:
		var sv: Dictionary = e.get("saves", {})
		total += int(sv.get(kind_key, 0)) + int(sv.get("all", 0))
	var ab := String(SAVE_ABILITY[kind_key])
	if abilities.has(ab):
		total += ability_mod(ab) - Abilities.mod(int(abilities[ab]))
	return total


## Current speed: fly speed if it has one, plus enhancement bonuses such as haste
## (never more than double the base speed). Blinded halves it; corporeal
## instability cuts it to a quarter, at most 10 ft (whole squares).
func speed_now() -> int:
	var base := fly_ft if fly_ft > 0 else speed_ft
	var s := base + mini(_effects_sum("speed_bonus"), base)
	if is_blind():
		s = floori(s / 10.0) * 5
	for e in effects:
		if bool(e.get("speed_quarter", false)):
			s = mini(s, floori(s / 20.0) * 5)
		if e.has("speed_max"):
			s = mini(s, int(e["speed_max"]))
	return s


func max_aoo() -> int:
	if has_feat("combat_reflexes"):
		return 1 + maxi(0, ability_mod("dex"))
	return 1


## Flat-footed creatures cannot make attacks of opportunity unless they have Combat Reflexes.
func can_make_aoo() -> bool:
	if is_down() or not can_threaten or is_panicked() or cannot_act() or aoo_used >= max_aoo():
		return false
	if cannot_attack() or not confusion().is_empty():
		return false
	return not flat_footed or has_feat("combat_reflexes")


func iterative_count() -> int:
	return 1 + maxi(0, floori((bab - 1) / 5.0))


# --- Armor class --------------------------------------------------------------

## Flat-footed creatures lose their Dexterity bonus to AC, unless they have uncanny dodge.
func is_denied_dex() -> bool:
	if denied_dex or is_helpless():
		return true
	return flat_footed and not special_abilities.has("uncanny_dodge")


func _dex_to_ac() -> int:
	if is_helpless():
		return -5
	var d := mini(ability_mod("dex"), max_dex_bonus)
	if is_denied_dex() and d > 0:
		return 0
	return d


func _part(key: String) -> int:
	var base := int(ac_parts.get(key, 0))
	if key in ["armor", "shield", "deflection"] and not _any_effect("items_useless").is_empty():
		base = 0
	if key == "dodge":
		return base + _effect_ac("dodge")
	return maxi(base, _effect_ac(key))


## A helpless monster with a fixed AC: its flat-footed AC with Dexterity 0 (-5).
func _helpless_fixed(base: int) -> int:
	var d := ability_mod("dex") if abilities.has("dex") else 0
	return base - mini(d, 0) - 5


func ac() -> int:
	if not fixed_ac.is_empty():
		if is_helpless():
			return _helpless_fixed(int(fixed_ac["flat_footed"]))
		return int(fixed_ac["flat_footed"]) if is_denied_dex() else int(fixed_ac["normal"])
	var dodge := 0 if is_denied_dex() else _part("dodge")
	return 10 + _part("armor") + _part("shield") + _part("natural") + _part("deflection") + dodge + size_ac + _dex_to_ac()


func touch_ac() -> int:
	if not fixed_ac.is_empty():
		if is_helpless():
			var d := ability_mod("dex") if abilities.has("dex") else 0
			return int(fixed_ac["touch"]) - d - 5
		return int(fixed_ac["touch"])
	var dodge := 0 if is_denied_dex() else _part("dodge")
	return 10 + _part("deflection") + dodge + size_ac + _dex_to_ac()


func flat_footed_ac() -> int:
	if not fixed_ac.is_empty():
		return int(fixed_ac["flat_footed"])
	var dex := mini(mini(ability_mod("dex"), max_dex_bonus), 0)
	return 10 + _part("armor") + _part("shield") + _part("natural") + _part("deflection") + size_ac + dex



# --- Attacks -------------------------------------------------------------------

static func is_ranged(weapon: Dictionary) -> bool:
	return RANGED_KINDS.has(String(weapon.get("kind", "melee")))


## Farthest a ranged weapon can shoot: ten range increments (five when thrown).
static func max_range_ft(weapon: Dictionary) -> int:
	if String(weapon.get("kind", "")) == "ray":
		return int(weapon.get("range_ft", 0))
	var inc := int(weapon.get("range_increment_ft", 0))
	return inc * (5 if String(weapon.get("kind", "")) == "thrown" else 10)


## Dice for a weapon's damage at this creature's size.
func damage_dice(weapon: Dictionary) -> String:
	if weapon.has("monster_damage"):
		return String(weapon["monster_damage"])
	var by_size: Dictionary = weapon.get("damage", {})
	return String(by_size.get("small" if size == "small" else "medium", "1d4"))


## Lowest natural attack roll that threatens a critical, after Improved Critical.
func threat_min(weapon: Dictionary) -> int:
	var low := int(weapon.get("threat_min", 20))
	if has_feat("improved_critical") and weapon_feat_target == String(weapon.get("id", "")):
		var width := 21 - low
		low = 21 - width * 2
	return low


func _range_penalty(weapon: Dictionary, dist: int) -> int:
	var increment := int(weapon.get("range_increment_ft", 0))
	if increment <= 0:
		return 0
	var increments := ceili(float(dist) / increment)
	return -2 * maxi(0, increments - 1)


## Attack bonus with one weapon.
## options: attack_index (iterative attacks, 0 = first), distance_ft, power_attack,
## two_weapon (bool), off_hand (bool), rapid_shot (bool).
func attack_bonus(weapon: Dictionary, options: Dictionary = {}) -> int:
	var ranged := Creature.is_ranged(weapon)
	var dist := int(options.get("distance_ft", 5))
	var total := 0
	if weapon.has("monster_bonus"):
		total = int(weapon["monster_bonus"]) - 5 * int(options.get("attack_index", 0))
		if ranged:
			total += _range_penalty(weapon, dist)
		return total + _effects_sum("attack")
	total = bab - 5 * int(options.get("attack_index", 0))
	if ranged:
		total += ability_mod("dex")
	elif has_feat("weapon_finesse") and bool(weapon.get("finesse", false)):
		total += maxi(ability_mod("str"), ability_mod("dex"))
	else:
		total += ability_mod("str")
	total += size_attack
	total += int(weapon.get("enhancement", 0))
	if weapon_feat_target == String(weapon.get("id", "")):
		if has_feat("weapon_focus"):
			total += 1
		if has_feat("greater_weapon_focus"):
			total += 1
	if ranged:
		if has_feat("point_blank_shot") and dist <= 30:
			total += 1
		total += _range_penalty(weapon, dist)
		if bool(options.get("rapid_shot", false)):
			total -= 2
	else:
		total -= int(options.get("power_attack", 0))
	if bool(options.get("two_weapon", false)):
		total += _two_weapon_penalty(bool(options.get("off_hand", false)))
	return total + _effects_sum("attack")


func _two_weapon_penalty(is_off_hand: bool) -> int:
	var light := String(off_weapon.get("handed", "")) == "light"
	if has_feat("two_weapon_fighting"):
		return -2 if light else -4
	if is_off_hand:
		return -8 if light else -10
	return -4 if light else -6


## Flat damage added to each weapon damage roll (the whole roll repeats on a
## critical, as in the SRD). Monster attacks and spells carry their bonus in the dice.
func damage_bonus(weapon: Dictionary, options: Dictionary = {}) -> int:
	if weapon.has("monster_damage"):
		return _effects_sum("damage")
	var weapon_kind := String(weapon.get("kind", "melee"))
	var str_mod := ability_mod("str")
	var handed := String(weapon.get("handed", ""))
	var total := 0
	if weapon_kind == "melee":
		if bool(options.get("off_hand", false)):
			total += floori(str_mod / 2.0) if str_mod > 0 else str_mod
		elif handed == "two_handed" and str_mod > 0:
			total += floori(str_mod * 1.5)
		else:
			total += str_mod
		var pa := int(options.get("power_attack", 0))
		total += pa * 2 if handed == "two_handed" else pa
	elif weapon_kind == "bow":
		if str_mod < 0:
			total += str_mod
		elif bool(weapon.get("composite", false)):
			total += mini(str_mod, int(weapon.get("strength_rating", 0)))
	total += int(weapon.get("enhancement", 0))
	var dist := int(options.get("distance_ft", 5))
	var ranged := Creature.is_ranged(weapon)
	if weapon_feat_target == String(weapon.get("id", "")) and has_feat("weapon_specialization"):
		if not ranged or dist <= 30:
			total += 2
	if ranged and has_feat("point_blank_shot") and dist <= 30:
		total += 1
	return total + _effects_sum("damage")


## Short sheet used by the HUD and logs.
func summary() -> String:
	var atk := ""
	if not main_weapon.is_empty():
		var b := attack_bonus(main_weapon)
		atk = "%s %+d (%s%+d, %d-20/x%d)" % [
			String(main_weapon.get("name", "attack")), b, damage_dice(main_weapon),
			damage_bonus(main_weapon), threat_min(main_weapon), int(main_weapon.get("crit_mult", 2))]
	return "%s (%s %s %d): HP %d, AC %d, Fort %+d Ref %+d Will %+d, Init %+d, Speed %d ft. %s" % [
		name, race_id, class_id, level, hp_max, ac(), int(saves["fort"]), int(saves["ref"]),
		int(saves["will"]), initiative, speed_ft, atk]
