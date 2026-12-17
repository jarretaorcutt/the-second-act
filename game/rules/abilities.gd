class_name Abilities
extends RefCounted
## Ability score math from the SRD.

const KEYS: Array[String] = ["str", "dex", "con", "int", "wis", "cha"]


## Modifier for an ability score: (score - 10) / 2, rounded down.
static func mod(score: int) -> int:
	return floori((score - 10) / 2.0)


## Bonus spells per day for a spell level from a casting ability modifier.
## None for 0-level spells or when the modifier is below the spell level.
static func bonus_spells(ability_mod: int, spell_level: int) -> int:
	if spell_level <= 0 or ability_mod < spell_level:
		return 0
	return floori((ability_mod - spell_level) / 4.0) + 1
