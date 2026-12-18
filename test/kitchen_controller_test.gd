extends SceneTree

## NaidanKitchenController unit tests: cooking, legendary rewards and leaving
## the kitchen asserted directly on NaidanRunState through a fake hook set —
## no Control, no scene tree.

const CONTROLLER := preload("res://scripts/kitchen_controller.gd")
const RUN_STATE := preload("res://scripts/run_state.gd")
const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [message, expected, actual])
		push_error("[KITCHEN_CTRL_FAIL] " + failures.back())


func _world() -> Dictionary:
	var run = RUN_STATE.new()
	run.pantry = {"fungus": 1, "herb": 1, "meat": 0, "ember": 0}
	run.next_card_uid = 1
	run.battle_number = 1
	var revealed := {}
	var events: Array = []
	var banners: Array = []
	var renders := [0]
	var calls := {"route": 0, "battle": []}
	var controller = CONTROLLER.new()
	controller.attach(run, revealed, {
		"recipe_anchor": func(_id: String) -> Vector2: return Vector2(10, 20),
		"reward_anchor": func(_id: String) -> Vector2: return Vector2(30, 40),
		"emit_juice": func(event: Dictionary) -> void: events.append(event),
		"set_banner": func(text: String, color: Color) -> void: banners.append([text, color]),
		"render": func() -> void: renders[0] += 1,
		"route_selection": func() -> void: calls.route += 1,
		"start_battle": func(encounter_id: String) -> void: calls.battle.append(encounter_id),
		"tweak_float": func(_id: StringName, fallback: float) -> float: return fallback,
		"consume_tweak_float": func(_id: StringName, fallback: float) -> float: return fallback,
	})
	return {"run": run, "revealed": revealed, "events": events, "banners": banners, "renders": renders, "calls": calls, "controller": controller}


func _test_cooking() -> void:
	var w := _world()
	var run = w.run
	var controller = w.controller
	_eq(controller.can_cook("mooncap_broth"), true, "mooncap_broth is cookable with fungus and herb")
	_eq(controller.can_cook("dragonpepper_roast"), false, "a recipe with missing ingredients is not cookable")

	controller.cook_recipe("mooncap_broth")
	var recipe: Dictionary = DB.RECIPES["mooncap_broth"]
	_eq(run.dishes_cooked, 1, "cooking counts a dish")
	_eq(run.run_deck.size(), 1, "cooking adds the dish card to the run deck")
	_eq([String(run.run_deck[0].id), int(run.run_deck[0].uid), int(run.next_card_uid)], [String(recipe.card), 1, 2], "the cooked card gets the next uid")
	_eq([int(run.pantry.fungus), int(run.pantry.herb)], [0, 0], "cooking spends the recipe ingredients")
	_eq(w.banners.back()[0], L10N.t("kitchen.cooked", {"dish": L10N.t(recipe.name_key).to_upper()}), "cooking announces the dish")
	_eq(w.events.back().kind, "cook", "cooking emits a cook juice event")
	_eq(w.renders[0], 1, "cooking requests a kitchen re-render")

	controller.cook_recipe("mooncap_broth")
	_eq([run.dishes_cooked, run.run_deck.size()], [1, 1], "a recipe without ingredients is not cooked")
	_eq(w.banners.back()[0], L10N.t("kitchen.missing_ingredients"), "a refused cook explains the missing ingredients")
	_eq(w.events.back().kind, "invalid", "a refused cook emits an invalid event")


func _test_rewards() -> void:
	var w := _world()
	var run = w.run
	var controller = w.controller
	var options: Array[String] = []
	for card_id in DB.LEGENDARY_REWARDS:
		options.append(card_id)
	run.reward_options.assign([options[0], options[1]])

	_eq(controller.available_legendary_rewards(2), [options[0], options[1]], "available rewards return unclaimed legends up to the count")
	_eq(controller.available_legendary_rewards(1).size(), 1, "available rewards respect a smaller count")

	controller.reveal_reward(options[0])
	_eq(w.revealed.get(options[0], false), true, "revealing a reward marks it revealed")
	_eq(w.events.back().kind, "reward_reveal", "revealing emits a reward_reveal event")
	var events_before: int = w.events.size()
	controller.reveal_reward(options[0])
	_eq(w.events.size(), events_before, "revealing an already revealed reward does nothing")

	controller.reveal_all_rewards()
	_eq([w.revealed.get(options[0], false), w.revealed.get(options[1], false)], [true, true], "reveal all opens every reward")
	_eq(int(w.events.back().amount), 2, "reveal all reports how many rewards were opened")

	controller.select_reward(options[0])
	_eq([run.reward_done, run.claimed_legendary_ids], [true, [options[0]]], "selecting a reward claims it and finishes the reward step")
	_eq([run.run_deck.size(), String(run.run_deck.back().id)], [1, options[0]], "the claimed legend joins the run deck")
	_eq(w.banners.back()[0], L10N.t("kitchen.added_to_deck", {"card": L10N.t(DB.card(options[0]).name_key).to_upper()}), "claiming announces the card")
	_eq(w.events.back().kind, "reward", "claiming emits a reward event")
	var after_claim: Array = controller.available_legendary_rewards(2)
	_eq([after_claim.has(options[0]), after_claim.size(), String(after_claim[0])], [false, 2, options[1]], "a claimed legend is no longer offered; the next legends slide in")
	var expanded_pool: Array[String] = controller.available_reward_cards(DB.REWARD_CARDS.size())
	_eq(expanded_pool.has(options[0]), false, "the expanded pool excludes previously claimed legendary cards")
	_eq(expanded_pool.size(), DB.REWARD_CARDS.size() - 1, "the expanded pool contains every other available card")
	_eq(expanded_pool.size(), expanded_pool.duplicate().size(), "the expanded pool has no duplicate card ids")
	run.reward_done = false
	run.reward_options.assign(["egg_shell_guard"])
	controller.select_reward("egg_shell_guard")
	_eq(run.claimed_reward_ids.has("egg_shell_guard"), true, "an ordinary card is recorded in the generic reward history")
	_eq(run.claimed_legendary_ids.has("egg_shell_guard"), false, "an ordinary card does not enter the legendary history")

	# skip path
	w = _world()
	run = w.run
	controller = w.controller
	run.reward_options.assign([options[1]])
	controller.skip_reward()
	_eq(run.reward_done, true, "skipping finishes the reward step")
	_eq(w.banners.back()[0], L10N.t("kitchen.reward_skipped"), "skipping announces the skip")
	_eq([run.run_deck.size(), run.claimed_legendary_ids.size()], [0, 0], "skipping adds nothing")
	var renders_before: int = w.renders[0]
	controller.skip_reward()
	_eq(w.renders[0], renders_before, "skipping twice is ignored")


func _test_leaving_kitchen() -> void:
	var w := _world()
	var run = w.run
	var controller = w.controller
	controller.continue_from_kitchen()
	_eq([w.calls.route, w.calls.battle], [0, []], "leaving before a reward is chosen does nothing")
	_eq(w.banners.back()[0], L10N.t("kitchen.choose_or_skip_first"), "leaving early asks for a reward choice")
	_eq(run.battle_number, 1, "an early leave does not advance the run")

	run.reward_done = true
	controller.continue_from_kitchen()
	_eq(w.calls.route, 1, "after the first store the run goes to route selection")

	run.battle_number = 2
	controller.continue_from_kitchen()
	_eq([run.battle_number, w.calls.battle], [3, ["banquet_tyrant"]], "after the second store the run goes straight to the final encounter")


func _test_add_card() -> void:
	var w := _world()
	var run = w.run
	var controller = w.controller
	var first: Dictionary = controller.add_card_to_run("coal_squire")
	var second: Dictionary = controller.add_card_to_run("coal_squire")
	_eq([int(first.uid), int(second.uid), int(run.next_card_uid)], [1, 2, 3], "adding cards assigns consecutive uids")
	_eq([first.id, int(first.servings)], ["coal_squire", int(DB.card("coal_squire").get("servings", 0))], "the runtime card keeps the definition servings")


func _run() -> void:
	_test_cooking()
	_test_rewards()
	_test_leaving_kitchen()
	_test_add_card()
	print("[KITCHEN_CTRL] %d checks" % checks)
	if failures.is_empty():
		print("[KITCHEN_CTRL_PASS] cooking, rewards and leaving the kitchen validated on plain run state")
		quit(0)
	else:
		print("[KITCHEN_CTRL_FAIL] %d of %d checks failed" % [failures.size(), checks])
		quit(1)
