class_name NaidanRunSave
extends RefCounted

## Pure run-save model: envelope, schema versioning, migration chain and
## sanitising. No scene tree, no rendering, no file IO — `card_game.gd`
## feeds it a state snapshot and writes the result through `atomic_json_file`.
##
## The snapshot is the complete resumable run: deck, both boards, both
## hands, piles, hero stats, pantry, rewards and the screen the player
## was on. A snapshot that fails validation is rejected whole; callers
## keep the previous file and its backup instead of overwriting them.

const DIFFICULTY := preload("res://scripts/difficulty.gd")
const SCHEMA_VERSION := 3

## Version steps: `MIGRATIONS[from]` is the version the payload becomes after
## `_upgrade(payload, from)` has rewritten it. v1 -> v2 adds difficulty;
## v2 -> v3 adds generic reward claims and a reproducible reward RNG state.
const MIGRATIONS := {1: 2, 2: 3}

const RESUMABLE_SCREENS := ["battle", "kitchen", "route"]
const CARD_PILE_FIELDS := [
	"run_deck", "player_deck", "player_hand", "player_discard", "player_board",
	"enemy_deck", "enemy_hand", "enemy_discard", "enemy_board",
]
const STRING_FIELDS := ["difficulty", "screen_name", "current_encounter_id", "selected_route", "run_result"]
const BOOL_FIELDS := ["reward_done", "run_ranked_eligible", "hero_power_used", "enemy_first_summon", "boss_enraged"]
const INT_FIELDS := {
	"next_card_uid": [1, 2147483647], "next_unit_uid": [1, 2147483647],
	"battle_number": [1, 3], "completed_battles": [0, 3],
	"precise_kills": [0, 100000], "overkills": [0, 100000], "dishes_cooked": [0, 100000],
	"player_health": [0, 100000], "player_max_health": [1, 100000], "player_armor": [0, 100000],
	"player_max_mana": [0, 8], "player_mana": [0, 8],
	"enemy_health": [0, 100000], "enemy_max_health": [1, 100000], "enemy_armor": [0, 100000],
	"enemy_max_mana": [0, 8], "enemy_mana": [0, 8],
	"fatigue": [0, 1000], "next_summon_attack_bonus": [0, 100], "turn_number": [0, 10000],
}


## Wraps a snapshot in the on-disk envelope.
static func capture(snapshot: Dictionary) -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "run": snapshot.duplicate(true)}


## Brings an older envelope up to SCHEMA_VERSION. Returns {} for a payload
## that is unversioned, newer than this build, or has no step defined.
static func migrate(payload: Dictionary) -> Dictionary:
	var version := int(payload.get("schema_version", 0))
	if version <= 0 or version > SCHEMA_VERSION:
		return {}
	var current: Dictionary = payload.duplicate(true)
	while version < SCHEMA_VERSION:
		if not MIGRATIONS.has(version):
			return {}
		current = _upgrade(current, version)
		version = int(MIGRATIONS[version])
		current["schema_version"] = version
	return current


static func _upgrade(payload: Dictionary, from_version: int) -> Dictionary:
	var upgraded: Dictionary = payload.duplicate(true)
	if from_version == 1:
		var run: Variant = upgraded.get("run")
		if run is Dictionary:
			(run as Dictionary)["difficulty"] = DIFFICULTY.NORMAL
	elif from_version == 2:
		var run: Variant = upgraded.get("run")
		if run is Dictionary:
			var run_data := run as Dictionary
			if not run_data.has("claimed_reward_ids"):
				var old_legendary: Variant = run_data.get("claimed_legendary_ids", [])
				run_data["claimed_reward_ids"] = old_legendary.duplicate(true) if old_legendary is Array else []
			if not run_data.has("reward_rng_state"):
				run_data["reward_rng_state"] = "1"
	return upgraded


## Returns a clean, resumable snapshot or {} when the payload is unusable.
## `cards` and `encounters` are the database tables the ids are checked
## against; `card_pile_count` is not trusted for the deck, which must be
## non-empty.
static func restore(payload: Dictionary, cards: Dictionary, encounters: Dictionary) -> Dictionary:
	var migrated := migrate(payload)
	if migrated.is_empty():
		return {}
	var run: Variant = migrated.get("run")
	if not (run is Dictionary):
		return {}
	var out := {}
	for field: String in CARD_PILE_FIELDS:
		var pile: Variant = (run as Dictionary).get(field, [])
		out[field] = _clean_pile(pile, cards)
	out["pantry"] = _clean_pantry((run as Dictionary).get("pantry", {}))
	out["reward_options"] = _clean_id_list((run as Dictionary).get("reward_options", []), cards)
	out["claimed_legendary_ids"] = _clean_id_list((run as Dictionary).get("claimed_legendary_ids", []), cards)
	out["claimed_reward_ids"] = _clean_id_list((run as Dictionary).get("claimed_reward_ids", []), cards)
	var reward_rng_state: Variant = (run as Dictionary).get("reward_rng_state", "1")
	var reward_rng_text := String(reward_rng_state)
	if not reward_rng_text.is_valid_int():
		return {}
	out["reward_rng_state"] = reward_rng_text
	for field: String in STRING_FIELDS:
		out[field] = String((run as Dictionary).get(field, ""))
	out.difficulty = DIFFICULTY.normalize(out.difficulty)
	for field: String in BOOL_FIELDS:
		var value: Variant = (run as Dictionary).get(field, false)
		out[field] = bool(value) if value is bool else false
	for field: String in INT_FIELDS:
		var bounds: Array = INT_FIELDS[field]
		if not (run as Dictionary).has(field):
			return {}
		var value: Variant = (run as Dictionary).get(field)
		if not (value is int or value is float):
			return {}
		out[field] = clampi(int(value), int(bounds[0]), int(bounds[1]))

	if not RESUMABLE_SCREENS.has(out.screen_name):
		return {}
	if not encounters.has(out.current_encounter_id):
		return {}
	if (out.run_deck as Array).is_empty():
		return {}
	if out.screen_name == "battle" and int(out.enemy_health) <= 0:
		return {}
	if int(out.player_health) <= 0:
		return {}
	var max_health := int(out.player_max_health)
	if int(out.player_health) > max_health:
		out.player_health = max_health
	if int(out.enemy_health) > int(out.enemy_max_health):
		out.enemy_health = int(out.enemy_max_health)
	return out


static func _clean_pile(pile: Variant, cards: Dictionary) -> Array:
	var clean: Array = []
	if not (pile is Array):
		return clean
	for entry: Variant in pile:
		if not (entry is Dictionary):
			continue
		var card_id := String((entry as Dictionary).get("id", ""))
		if not cards.has(card_id):
			continue
		var card := {"id": card_id, "uid": maxi(1, int((entry as Dictionary).get("uid", 1))), "servings": maxi(0, int((entry as Dictionary).get("servings", 0)))}
		for extra: String in ["attack", "health", "max_health"]:
			if (entry as Dictionary).has(extra):
				card[extra] = maxi(0, int((entry as Dictionary).get(extra, 0)))
		for flag: String in ["guard", "ready"]:
			if (entry as Dictionary).has(flag):
				card[flag] = bool((entry as Dictionary).get(flag, false))
		if (entry as Dictionary).has("name_key"):
			card["name_key"] = String((entry as Dictionary).get("name_key", ""))
		if (entry as Dictionary).has("art"):
			card["art"] = String((entry as Dictionary).get("art", ""))
		if (entry as Dictionary).has("ingredient"):
			card["ingredient"] = String((entry as Dictionary).get("ingredient", ""))
		clean.append(card)
	return clean


static func _clean_pantry(pantry: Variant) -> Dictionary:
	var clean := {"fungus": 0, "herb": 0, "meat": 0, "ember": 0}
	if not (pantry is Dictionary):
		return clean
	for ingredient: String in clean:
		var value: Variant = (pantry as Dictionary).get(ingredient, 0)
		clean[ingredient] = maxi(0, int(value)) if (value is int or value is float) else 0
	return clean


static func _clean_id_list(ids: Variant, cards: Dictionary) -> Array:
	var clean: Array = []
	if not (ids is Array):
		return clean
	for entry: Variant in ids:
		var card_id := String(entry)
		if cards.has(card_id) and not clean.has(card_id):
			clean.append(card_id)
	return clean
