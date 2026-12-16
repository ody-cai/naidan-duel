class_name EmberpanBattleRules
extends RefCounted

## Pure battle-rule helpers for the Naidan card game.
##
## Everything in this file is deterministic math over plain dictionaries and
## arrays: no rendering, no awaiting, no localization, no scene tree access.
## `card_game.gd` stays responsible for orchestration (juice events, banners,
## logs, rendering) and calls into these helpers for every rule decision so
## the numbers cannot drift between gameplay and tests.

const MAX_BOARD := 4
const MAX_HAND := 8
const MAX_MANA := 8

const OPENING_UNITS := {
	"picklemancer": "pickle_imp",
	"mold_monarch": "moldling",
	"ember_butcher": "cellar_rat",
	"banquet_tyrant": "dough_golem",
}


# ------------------------------------------------------- effect registry --
## Single source of truth for every `effect` a card definition may carry.
## `card_game.gd` owns the executable branches; this table records how each
## effect is dispatched and what its definition must provide, so that
## `test/content_validation_test.gd` can prove the data, this table and the
## executor agree. Adding an effect means adding a row here AND a branch in
## the executor; the validator fails if either half is missing.
##
## dispatch: "play"      resolved in `_resolve_nontarget_card` (spell/dish)
##          "targeted"  resolved in `_resolve_targeted_spell` after a target
##                      is chosen; such a spell is parked in `pending_action`
##          "on_play"   resolved in `_resolve_on_play` (unit enters the board)
## target:  ""         no target
##          "enemy"    enemy unit or enemy hero
##          "friend"   friendly unit only
## value_fields: numeric fields the definition must carry as integers

const CARD_EFFECTS := {
	"armor": {"dispatch": "play", "target": "", "value_fields": ["value"]},
	"draw": {"dispatch": "play", "target": "", "value_fields": ["value"]},
	"enemy_area_damage": {"dispatch": "play", "target": "", "value_fields": ["value"]},
	"target_enemy_damage": {"dispatch": "targeted", "target": "enemy", "value_fields": ["value"]},
	"target_friend_buff": {"dispatch": "targeted", "target": "friend", "value_fields": ["value"]},
	"mooncap_broth": {"dispatch": "play", "target": "", "value_fields": []},
	"braised_bulwark": {"dispatch": "play", "target": "", "value_fields": []},
	"dragonpepper_roast": {"dispatch": "play", "target": "", "value_fields": []},
	"leftover_stew": {"dispatch": "play", "target": "", "value_fields": []},
	"sovereign_cleaver": {"dispatch": "play", "target": "", "value_fields": ["value"]},
	"bell_last_service": {"dispatch": "play", "target": "", "value_fields": ["value", "heal"]},
	"armor_on_play": {"dispatch": "on_play", "target": "", "value_fields": ["value"]},
	"hero_damage_on_play": {"dispatch": "on_play", "target": "", "value_fields": ["value"]},
	"broth_on_play": {"dispatch": "on_play", "target": "", "value_fields": []},
	"enemy_on_play_damage": {"dispatch": "on_play", "target": "", "value_fields": ["value"]},
	"enemy_heal_on_play": {"dispatch": "on_play", "target": "", "value_fields": ["value"]},
}

const CARD_TYPES := ["unit", "spell", "dish"]
const CARD_RARITIES := ["common", "rare", "epic", "legendary", "dish", "enemy"]
const INGREDIENTS := ["fungus", "herb", "meat", "ember"]
const AURAS := ["low_cost_engine"]


static func effect_needs_target(definition: Dictionary) -> bool:
	return not String(CARD_EFFECTS.get(String(definition.get("effect", "")), {}).get("target", "")).is_empty()


# ---------------------------------------------------------------- hero math --

static func scaled_damage(amount: int, multiplier: float) -> int:
	return 0 if amount <= 0 or multiplier <= 0.0 else maxi(1, roundi(float(amount) * multiplier))


static func armor_absorb(armor: int, amount: int) -> Dictionary:
	var absorbed: int = mini(maxi(0, armor), maxi(0, amount))
	return {
		"armor": armor - absorbed,
		"absorbed": absorbed,
		"remaining": maxi(0, amount) - absorbed,
	}


static func hero_damage(health: int, armor: int, amount: int) -> Dictionary:
	var absorb := armor_absorb(armor, amount)
	var after: int = maxi(0, health - absorb.remaining)
	return {
		"health": after,
		"armor": absorb.armor,
		"absorbed": absorb.absorbed,
		"dealt": health - after,
		"remaining": absorb.remaining,
	}


static func heal(health: int, max_health: int, amount: int) -> Dictionary:
	var requested: int = maxi(0, amount)
	var after: int = mini(max_health, health + requested)
	return {"health": after, "healed": after - health}


static func gain_armor(current_armor: int, base_amount: int, multiplier: float) -> Dictionary:
	var gained: int = maxi(0, roundi(float(base_amount) * multiplier))
	return {"armor": current_armor + gained, "gained": gained}


# ---------------------------------------------------------------- unit math --

## Returns how a unit reacts to `amount` damage without mutating anything.
static func unit_damage(unit: Dictionary, amount: int) -> Dictionary:
	var before: int = int(unit.get("health", 0))
	return {
		"health_before": before,
		"health_after": before - amount,
		"dead": before - amount <= 0,
		"excess": maxi(0, amount - before),
	}


## "precise" / "overkill" / "" for an enemy unit that just died.
static func harvest_kind(amount: int, health_before: int, tolerance: int, force_precise: bool) -> String:
	if force_precise or (amount >= health_before and amount <= health_before + tolerance):
		return "precise"
	if amount > health_before:
		return "overkill"
	return ""


## Replicates `_summon_unit` stat construction without side effects.
## `bonus_attack` is the pending hero-power bonus; the caller must reset its
## pending bonus when `bonus_consumed` is true.
static func build_unit(card_id: String, definition: Dictionary, friendly: bool, uid: int, attack_multiplier: float, health_multiplier: float, bonus_attack: int, encounter_id: String, enemy_first_summon: bool, passive_strength: int) -> Dictionary:
	var unit := {
		"id": card_id,
		"name_key": definition.get("name_key", ""),
		"attack": int(definition.get("attack", 0)),
		"health": int(definition.get("health", 1)),
		"max_health": int(definition.get("health", 1)),
		"guard": bool(definition.get("guard", false)),
		"ready": false,
		"art": String(definition.get("art", "")),
		"ingredient": String(definition.get("ingredient", "")),
		"uid": uid,
	}
	# caller passes the correct multiplier for the side being summoned
	unit.attack = maxi(0, roundi(float(unit.attack) * attack_multiplier))
	unit.health = maxi(1, roundi(float(unit.health) * health_multiplier))
	unit.max_health = unit.health
	var bonus_consumed := false
	if friendly and bonus_attack > 0:
		unit.attack += bonus_attack
		bonus_consumed = true
	if not friendly:
		if encounter_id == "picklemancer" and enemy_first_summon:
			unit.health += passive_strength
			unit.max_health += passive_strength
		elif encounter_id == "ember_butcher" and enemy_first_summon:
			unit.attack += passive_strength
	return {"unit": unit, "bonus_consumed": bonus_consumed}


static func combat_damage(attacker: Dictionary, defender: Dictionary) -> Dictionary:
	return {
		"to_defender": int(attacker.get("attack", 0)),
		"to_attacker": int(defender.get("attack", 0)),
	}


# ------------------------------------------------------------------- boards --

static func first_guard_index(board: Array, guard_enabled: bool = true) -> int:
	if not guard_enabled:
		return -1
	for index in range(board.size()):
		if bool(board[index].get("guard", false)):
			return index
	return -1


## Guard rule for a player attack: true when the target is illegal because a
## guard must be hit first. `target_is_hero` covers attacking the enemy chef.
static func guard_blocks(board: Array, target_index: int, target_is_hero: bool, guard_enabled: bool = true) -> bool:
	var guard_index := first_guard_index(board, guard_enabled)
	if guard_index < 0:
		return false
	return true if target_is_hero else target_index != guard_index


static func enemy_has_ingredient(board: Array, ingredient: String) -> bool:
	for unit in board:
		if String(unit.get("ingredient", "")) == ingredient:
			return true
	return false


# ------------------------------------------------------------------ enemy AI --

## Index of the most expensive card the enemy can afford; -1 when none.
static func best_affordable_card(costs: Array, mana: int) -> int:
	var best_index := -1
	var best_cost := -1
	for index in range(costs.size()):
		var cost := int(costs[index])
		if cost <= mana and cost > best_cost:
			best_cost = cost
			best_index = index
	return best_index


## Enemy attack targeting: forced guard first, then the cheapest-to-kill unit
## the attacker can exactly finish, otherwise -1 (hit the hero).
static func choose_enemy_attack_target(attacker_attack: int, player_board: Array, guard_enabled: bool = true) -> int:
	var guard_index := first_guard_index(player_board, guard_enabled)
	if guard_index >= 0:
		return guard_index
	var best_index := -1
	var best_health := 999
	for index in range(player_board.size()):
		var target: Dictionary = player_board[index]
		if int(target.get("health", 0)) <= attacker_attack and int(target.get("health", 0)) < best_health:
			best_health = int(target.get("health", 0))
			best_index = index
	return best_index


# -------------------------------------------------------------------- cards --

## Outcome of one draw step, mirroring `_draw_player_card`.
## Mutates `deck`, `hand`, `discard` in place (arrays are by-reference).
## `shuffler` is called with the deck after a discard reshuffle.
static func draw_step(deck: Array, hand: Array, discard: Array, hand_max: int, fatigue_count: int, fatigue_base: int, health: int, shuffler: Callable = Callable()) -> Dictionary:
	if hand.size() >= hand_max:
		if not deck.is_empty():
			return {"outcome": "burned", "card": deck.pop_back(), "fatigue": fatigue_count, "damage": 0}
		return {"outcome": "none", "fatigue": fatigue_count, "damage": 0}
	if deck.is_empty():
		if not discard.is_empty():
			deck.append_array(discard.duplicate(true))
			discard.clear()
			if shuffler.is_valid():
				shuffler.call(deck)
			var reshuffled: Dictionary = deck.pop_back()
			hand.append(reshuffled)
			return {"outcome": "drawn", "card": reshuffled, "fatigue": fatigue_count, "damage": 0, "reshuffled": true}
		else:
			var new_fatigue := fatigue_count + 1
			var damage := fatigue_base + new_fatigue - 1
			return {
				"outcome": "fatigue",
				"fatigue": new_fatigue,
				"damage": damage,
				"survived": health - damage > 0,
			}
	var drawn: Dictionary = deck.pop_back()
	hand.append(drawn)
	return {"outcome": "drawn", "card": drawn, "fatigue": fatigue_count, "damage": 0, "reshuffled": false}


## Legendary engine condition: cheap play (cost <= 2) while the mise unit lives.
static func mise_engine_triggers(played_cost: int, board: Array, engine_unit_id: String = "mise_the_thousand_handed") -> bool:
	if played_cost > 2:
		return false
	for unit in board:
		if String(unit.get("id", "")) == engine_unit_id and int(unit.get("health", 0)) > 0:
			return true
	return false


static func opening_unit_for(encounter_id: String) -> String:
	return String(OPENING_UNITS.get(encounter_id, "pickle_imp"))


static func battle_over(enemy_health: int, player_health: int) -> String:
	if enemy_health <= 0:
		return "enemy_dead"
	if player_health <= 0:
		return "player_dead"
	return ""


# ------------------------------------------------------------------ kitchen --

static func scaled_recipe_cost(base_cost: int, multiplier: float) -> int:
	return maxi(1, ceili(float(base_cost) * multiplier))


static func can_cook(pantry: Dictionary, recipe: Dictionary, multiplier: float) -> bool:
	if recipe.has("cost"):
		for ingredient in recipe.cost:
			if int(pantry.get(ingredient, 0)) < scaled_recipe_cost(int(recipe.cost[ingredient]), multiplier):
				return false
		return true
	var total := 0
	for value in pantry.values():
		total += int(value)
	return total >= scaled_recipe_cost(int(recipe.get("cost_any", 0)), multiplier)


## Spends ingredients in place and returns the spent list (for juice/log).
## `cost_any` drains fungus -> herb -> meat -> ember in that fixed order.
static func recipe_spend(pantry: Dictionary, recipe: Dictionary, multiplier: float) -> Array[String]:
	var spent: Array[String] = []
	if recipe.has("cost"):
		for ingredient in recipe.cost:
			var ingredient_cost := scaled_recipe_cost(int(recipe.cost[ingredient]), multiplier)
			pantry[ingredient] = int(pantry.get(ingredient, 0)) - ingredient_cost
			for count_index in range(ingredient_cost):
				spent.append(String(ingredient))
	else:
		var remaining := scaled_recipe_cost(int(recipe.get("cost_any", 0)), multiplier)
		for ingredient in ["fungus", "herb", "meat", "ember"]:
			while remaining > 0 and int(pantry.get(ingredient, 0)) > 0:
				pantry[ingredient] = int(pantry.get(ingredient, 0)) - 1
				remaining -= 1
				spent.append(String(ingredient))
	return spent


static func dish_servings_after_play(runtime_card: Dictionary, definition: Dictionary) -> Dictionary:
	var remaining := int(runtime_card.get("servings", int(definition.get("servings", 1)))) - 1
	return {"remaining": remaining, "exhausted": remaining <= 0}
