class_name NaidanKitchenController
extends RefCounted

## Kitchen action owner: cooking recipes, legendary reward reveal/choose/skip
## and leaving the kitchen (route selection / next battle). It mutates
## NaidanRunState directly. Presentation and flow transitions are injected as
## callables, so the controller runs without any scene tree and is unit-tested
## on plain state.

const DB := preload("res://scripts/card_database.gd")
const RULES := preload("res://scripts/battle_rules.gd")
const L10N := preload("res://scripts/localization.gd")

const CRIMSON := Color("#D95757")
const EMBER := Color("#F3A33C")
const TEAL := Color("#55C6A9")
const MUTED := Color("#BBAF9A")

var run: NaidanRunState
var reward_revealed: Dictionary = {}
var reward_rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Injected hooks (all optional; missing ones fall back to no-ops).
var recipe_anchor_fn: Callable = Callable()
var reward_anchor_fn: Callable = Callable()
var emit_juice_fn: Callable = Callable()
var set_banner_fn: Callable = Callable()
var render_fn: Callable = Callable()
var route_selection_fn: Callable = Callable()
var start_battle_fn: Callable = Callable()
var tweak_float_fn: Callable = Callable()
var consume_tweak_float_fn: Callable = Callable()


## Hooks dictionary keys: "recipe_anchor", "reward_anchor", "reward_rng", "emit_juice",
## "set_banner", "render", "route_selection", "start_battle",
## "tweak_float", "consume_tweak_float".
func attach(run_state: NaidanRunState, revealed: Dictionary, hooks: Dictionary) -> void:
	run = run_state
	reward_revealed = revealed
	var configured_rng: Variant = hooks.get("reward_rng")
	if configured_rng is RandomNumberGenerator:
		reward_rng = configured_rng
	else:
		reward_rng = RandomNumberGenerator.new()
		reward_rng.randomize()
	recipe_anchor_fn = hooks.get("recipe_anchor", Callable())
	reward_anchor_fn = hooks.get("reward_anchor", Callable())
	emit_juice_fn = hooks.get("emit_juice", Callable())
	set_banner_fn = hooks.get("set_banner", Callable())
	render_fn = hooks.get("render", Callable())
	route_selection_fn = hooks.get("route_selection", Callable())
	start_battle_fn = hooks.get("start_battle", Callable())
	tweak_float_fn = hooks.get("tweak_float", Callable())
	consume_tweak_float_fn = hooks.get("consume_tweak_float", Callable())


func _banner(text: String, color: Color) -> void:
	if set_banner_fn.is_valid():
		set_banner_fn.call(text, color)


func _juice(event: Dictionary) -> void:
	if emit_juice_fn.is_valid():
		emit_juice_fn.call(event)


func _render() -> void:
	if render_fn.is_valid():
		render_fn.call()


func _recipe_anchor(recipe_id: String) -> Vector2:
	return recipe_anchor_fn.call(recipe_id) if recipe_anchor_fn.is_valid() else Vector2(774, 360)


func _reward_anchor(card_id: String) -> Vector2:
	return reward_anchor_fn.call(card_id) if reward_anchor_fn.is_valid() else Vector2(1074, 330)


func _tweak(identifier: StringName, fallback: float) -> float:
	return float(tweak_float_fn.call(identifier, fallback)) if tweak_float_fn.is_valid() else fallback


func _consume(identifier: StringName, fallback: float) -> float:
	return float(consume_tweak_float_fn.call(identifier, fallback)) if consume_tweak_float_fn.is_valid() else fallback


# ------------------------------------------------------------------ cooking --

func can_cook(recipe_id: String) -> bool:
	return RULES.can_cook(run.pantry, DB.RECIPES[recipe_id], _tweak(&"gameplay.recipe_cost_multiplier", 1.0))


func cook_recipe(recipe_id: String) -> void:
	if not can_cook(recipe_id):
		_banner(L10N.t("kitchen.missing_ingredients"), CRIMSON)
		_juice({"kind": "invalid", "position": _recipe_anchor(recipe_id), "message": L10N.t("kitchen.missing_ingredients")})
		_render()
		return
	var recipe: Dictionary = DB.RECIPES[recipe_id]
	var spent_ingredients := RULES.recipe_spend(run.pantry, recipe, _consume(&"gameplay.recipe_cost_multiplier", 1.0))
	add_card_to_run(recipe.card)
	run.dishes_cooked += 1
	_banner(L10N.t("kitchen.cooked", {"dish": L10N.t(recipe.name_key).to_upper()}), EMBER)
	_juice({"kind": "cook", "recipe_id": recipe_id, "position": _recipe_anchor(recipe_id), "ingredients": spent_ingredients})
	_render()


# ------------------------------------------------------------------ rewards --

func available_legendary_rewards(reward_count: int) -> Array[String]:
	var candidates: Array[String] = []
	for card_id in DB.LEGENDARY_REWARDS:
		if not run.claimed_legendary_ids.has(card_id):
			candidates.append(card_id)
	candidates.resize(mini(maxi(0, reward_count), candidates.size()))
	return candidates


func available_reward_cards(reward_count: int) -> Array[String]:
	var candidates: Array[String] = []
	for card_id in DB.REWARD_CARDS:
		if not run.claimed_reward_ids.has(card_id):
			candidates.append(card_id)
	for index in range(candidates.size() - 1, 0, -1):
		var swap_index := reward_rng.randi_range(0, index)
		var held: String = candidates[index]
		candidates[index] = candidates[swap_index]
		candidates[swap_index] = held
	candidates.resize(mini(maxi(0, reward_count), candidates.size()))
	run.reward_rng_state = reward_rng.state
	return candidates


func select_reward(card_id: String) -> void:
	if run.reward_done or not DB.REWARD_CARDS.has(card_id) or not run.reward_options.has(card_id) or run.claimed_reward_ids.has(card_id):
		return
	add_card_to_run(card_id)
	run.claimed_reward_ids.append(card_id)
	if DB.LEGENDARY_REWARDS.has(card_id):
		run.claimed_legendary_ids.append(card_id)
	run.reward_done = true
	_banner(L10N.t("kitchen.added_to_deck", {"card": L10N.t(DB.card(card_id).name_key).to_upper()}), TEAL)
	_juice({"kind": "reward", "position": _reward_anchor(card_id), "card_id": card_id})
	_render()


func skip_reward() -> void:
	if run.reward_done:
		return
	run.reward_done = true
	_banner(L10N.t("kitchen.reward_skipped"), MUTED)
	_render()


func reveal_reward(card_id: String) -> void:
	if run.reward_done or bool(reward_revealed.get(card_id, false)):
		return
	reward_revealed[card_id] = true
	_juice({"kind": "reward_reveal", "position": _reward_anchor(card_id), "card_id": card_id})
	_render()


func reveal_all_rewards() -> void:
	if run.reward_done:
		return
	for card_id in run.reward_options:
		reward_revealed[card_id] = true
	_juice({"kind": "reward_reveal", "position": Vector2(1074, 330), "amount": run.reward_options.size()})
	_render()


## Leaves the kitchen: a fresh store routes to the next route choice, a second
## one goes straight to the final encounter.
func continue_from_kitchen() -> void:
	if not run.reward_done:
		_banner(L10N.t("kitchen.choose_or_skip_first"), CRIMSON)
		_juice({"kind": "invalid", "position": Vector2(1074, 555), "message": L10N.t("kitchen.choose_or_skip")})
		_render()
		return
	if run.battle_number == 1:
		if route_selection_fn.is_valid():
			route_selection_fn.call()
	else:
		run.battle_number = 3
		if start_battle_fn.is_valid():
			start_battle_fn.call("banquet_tyrant")


# --------------------------------------------------------------------- deck --

func add_card_to_run(card_id: String) -> Dictionary:
	var definition := DB.card(card_id)
	var runtime := {
		"id": card_id,
		"uid": run.next_card_uid,
		"servings": int(definition.get("servings", 0)),
	}
	run.next_card_uid += 1
	run.run_deck.append(runtime)
	return runtime
