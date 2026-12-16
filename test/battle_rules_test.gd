extends SceneTree

## Unit tests for the pure battle rules. Every case is deterministic math
## over plain dictionaries and arrays: no scene, no rendering, no disk.
## Together they pin the numbers the UI must not drift from.

const RULES := preload("res://scripts/battle_rules.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [message, expected, actual])
		push_error("[BATTLE_RULES_FAIL] " + failures.back())


func _unit(attack: int, health: int, extra: Dictionary = {}) -> Dictionary:
	var unit := {"id": "test_unit", "name_key": "card.test_unit.name", "attack": attack, "health": health, "max_health": health, "guard": false, "ready": true, "art": "", "ingredient": "", "uid": 1}
	unit.merge(extra, true)
	return unit


# ---------------------------------------------------------------- hero math --

func _test_hero_math() -> void:
	_eq(RULES.scaled_damage(0, 2.0), 0, "zero damage stays zero")
	_eq(RULES.scaled_damage(3, 0.0), 0, "zero multiplier deals nothing")
	_eq(RULES.scaled_damage(3, 1.0), 3, "identity multiplier")
	_eq(RULES.scaled_damage(3, 1.5), 5, "4.5 rounds to 5")
	_eq(RULES.scaled_damage(1, 0.1), 1, "positive damage never scales below 1")

	var absorb: Dictionary = RULES.armor_absorb(5, 3)
	_eq([absorb.armor, absorb.absorbed, absorb.remaining], [2, 3, 0], "armor fully absorbs a small hit")
	absorb = RULES.armor_absorb(2, 5)
	_eq([absorb.armor, absorb.absorbed, absorb.remaining], [0, 2, 3], "armor partially absorbs a big hit")
	absorb = RULES.armor_absorb(-4, 5)
	_eq([absorb.absorbed, absorb.remaining], [0, 5], "negative armor absorbs nothing")

	var hit: Dictionary = RULES.hero_damage(10, 4, 6)
	_eq([hit.health, hit.armor, hit.dealt], [8, 0, 2], "hero damage spills past armor")
	hit = RULES.hero_damage(3, 0, 9)
	_eq([hit.health, hit.dealt], [0, 3], "hero health never drops below zero")
	hit = RULES.hero_damage(10, 0, 0)
	_eq([hit.health, hit.dealt], [10, 0], "a zero hit deals nothing")

	var healed: Dictionary = RULES.heal(6, 12, 4)
	_eq([healed.health, healed.healed], [10, 4], "heal applies in full below the cap")
	healed = RULES.heal(10, 12, 9)
	_eq([healed.health, healed.healed], [12, 2], "heal stops at max health")
	healed = RULES.heal(12, 12, 5)
	_eq(healed.healed, 0, "heal at full health reports zero")

	var gained: Dictionary = RULES.gain_armor(3, 5, 1.0)
	_eq([gained.armor, gained.gained], [8, 5], "armor gain adds to current armor")
	gained = RULES.gain_armor(3, 5, 0.0)
	_eq([gained.armor, gained.gained], [3, 0], "zero armor multiplier grants nothing")


# ---------------------------------------------------------------- unit math --

func _test_unit_math() -> void:
	var hurt: Dictionary = RULES.unit_damage(_unit(2, 5), 3)
	_eq([hurt.health_after, hurt.dead, hurt.excess], [2, false, 0], "surviving hit")
	hurt = RULES.unit_damage(_unit(2, 5), 5)
	_eq([hurt.health_after, hurt.dead, hurt.excess], [0, true, 0], "lethal hit has no excess")
	hurt = RULES.unit_damage(_unit(2, 5), 8)
	_eq([hurt.health_after, hurt.dead, hurt.excess], [-3, true, 3], "overkill reports excess")

	var source := _unit(2, 5)
	RULES.unit_damage(source, 9)
	_eq(source.health, 5, "unit_damage never mutates its input")

	_eq(RULES.harvest_kind(5, 5, 1, false), "precise", "exact lethal is precise")
	_eq(RULES.harvest_kind(6, 5, 1, false), "precise", "lethal within tolerance is precise")
	_eq(RULES.harvest_kind(7, 5, 1, false), "overkill", "lethal beyond tolerance is overkill")
	_eq(RULES.harvest_kind(4, 5, 1, false), "", "a non-lethal hit harvests nothing")
	_eq(RULES.harvest_kind(9, 5, 0, true), "precise", "forced precise ignores the damage amount")
	_eq(RULES.harvest_kind(1, 5, 0, false), "", "forced-precise flag is off for a non-lethal hit")

	var trade: Dictionary = RULES.combat_damage(_unit(4, 5), _unit(2, 3))
	_eq([trade.to_defender, trade.to_attacker], [4, 2], "both units trade their attack")


func _test_build_unit() -> void:
	var definition := {"name_key": "card.x.name", "attack": 2, "health": 3, "guard": true, "art": "x", "ingredient": "herb"}
	var plain: Dictionary = RULES.build_unit("x", definition, true, 7, 1.0, 1.0, 0, "", false, 1)
	_eq([plain.unit.attack, plain.unit.health, plain.unit.max_health, plain.unit.uid, plain.unit.guard, plain.unit.ingredient], [2, 3, 3, 7, true, "herb"], "base stats are copied")
	_eq([plain.unit.ready, plain.bonus_consumed], [false, false], "a fresh unit is not ready and consumes no bonus")

	var scaled: Dictionary = RULES.build_unit("x", definition, true, 8, 1.5, 0.5, 0, "", false, 1)
	_eq([scaled.unit.attack, scaled.unit.health, scaled.unit.max_health], [3, 2, 2], "multipliers scale attack and health together")

	var boosted: Dictionary = RULES.build_unit("x", definition, true, 9, 1.0, 1.0, 2, "", false, 1)
	_eq([boosted.unit.attack, boosted.bonus_consumed], [4, true], "hero-power bonus is consumed by the friendly summon")
	var unboosted: Dictionary = RULES.build_unit("x", definition, false, 10, 1.0, 1.0, 2, "picklemancer", false, 1)
	_eq([unboosted.unit.attack, unboosted.bonus_consumed], [2, false], "an enemy summon leaves the bonus pending")

	var pickled: Dictionary = RULES.build_unit("x", definition, false, 11, 1.0, 1.0, 0, "picklemancer", true, 1)
	_eq([pickled.unit.health, pickled.unit.max_health], [4, 4], "picklemancer's first summon gains health")
	var later: Dictionary = RULES.build_unit("x", definition, false, 12, 1.0, 1.0, 0, "picklemancer", false, 1)
	_eq(later.unit.health, 3, "picklemancer's passive applies to the first summon only")
	var butchered: Dictionary = RULES.build_unit("x", definition, false, 13, 1.0, 1.0, 0, "ember_butcher", true, 1)
	_eq(butchered.unit.attack, 3, "ember_butcher's first summon gains attack")
	var clamped: Dictionary = RULES.build_unit("x", {"name_key": "card.x.name", "attack": 0, "health": 1}, true, 14, 0.1, 0.1, 0, "", false, 1)
	_eq([clamped.unit.attack, clamped.unit.health], [0, 1], "attack floors at 0 and health at 1")


# ------------------------------------------------------------------- boards --

func _test_guards() -> void:
	_eq(RULES.first_guard_index([_unit(1, 1), _unit(1, 1, {"guard": true})]), 1, "guard index is found")
	_eq(RULES.first_guard_index([_unit(1, 1)]), -1, "no guard on an open board")
	_eq(RULES.first_guard_index([_unit(1, 1, {"guard": true})], false), -1, "guards are ignored when disabled")

	var board := [_unit(1, 1), _unit(1, 1, {"guard": true})]
	_eq(RULES.guard_blocks(board, 0, false), true, "guard blocks a non-guard unit")
	_eq(RULES.guard_blocks(board, 1, false), false, "the guard itself is a legal target")
	_eq(RULES.guard_blocks(board, 0, true), true, "guard blocks the hero")
	_eq(RULES.guard_blocks([_unit(1, 1)], 0, true), false, "nothing blocks the hero on an open board")

	_eq(RULES.choose_enemy_attack_target(3, board), 1, "enemy AI hits the guard first")
	_eq(RULES.choose_enemy_attack_target(3, [_unit(1, 5), _unit(1, 3)]), 1, "enemy AI finishes a unit it can kill")
	_eq(RULES.choose_enemy_attack_target(3, [_unit(1, 5), _unit(1, 4)]), -1, "enemy AI hits the hero when nothing is killable")
	_eq(RULES.choose_enemy_attack_target(2, [_unit(1, 5), _unit(1, 3)]), -1, "enemy AI ignores units with more health than its attack")
	_eq(RULES.choose_enemy_attack_target(0, [_unit(1, 5), _unit(1, 3)]), -1, "a zero-attack enemy never targets a unit")
	_eq(RULES.choose_enemy_attack_target(3, []), -1, "empty board means the hero")

	_eq(RULES.enemy_has_ingredient([_unit(1, 1, {"ingredient": "meat"})], "meat"), true, "ingredient is detected")
	_eq(RULES.enemy_has_ingredient([_unit(1, 1, {"ingredient": "meat"})], "herb"), false, "a different ingredient is not detected")
	_eq(RULES.best_affordable_card([1, 3, 2], 2), 2, "enemy plays the most expensive affordable card")
	_eq(RULES.best_affordable_card([1, 3, 2], 0), -1, "no mana means no card")
	_eq(RULES.best_affordable_card([1, 2, 3], 5), 2, "ties go to the later, equal-or-higher cost")


# -------------------------------------------------------------------- cards --

func _test_draw_step() -> void:
	var deck := [{"id": "a", "uid": 1}, {"id": "b", "uid": 2}]
	var hand: Array = []
	var discard: Array = []
	var step: Dictionary = RULES.draw_step(deck, hand, discard, 8, 0, 1, 30, Callable())
	_eq([step.outcome, deck.size(), hand.size(), String(step.card.id), bool(step.get("reshuffled", false))], ["drawn", 1, 1, "b", false], "a normal draw takes the top card")

	# A lambda captures primitives by value, so the call count lives in a
	# dictionary that the lambda mutates by reference.
	var shuffles := {"count": 0}
	var counting_shuffler := func(_cards: Array) -> void:
		shuffles.count += 1
	var reversing_shuffler := func(cards: Array) -> void:
		cards.reverse()
		shuffles.count += 1
	step = RULES.draw_step(deck, hand, [{"id": "c", "uid": 3}], 8, 0, 1, 30, counting_shuffler)
	_eq([step.outcome, String(step.card.id), int(shuffles.count)], ["drawn", "a", 0], "the last card is drawn before a reshuffle")
	step = RULES.draw_step(deck, hand, [{"id": "c", "uid": 3}, {"id": "d", "uid": 4}], 8, 0, 1, 30, reversing_shuffler)
	_eq([step.outcome, bool(step.get("reshuffled", false)), int(shuffles.count), discard.size(), deck.size(), hand.size()], ["drawn", true, 1, 0, 1, 3], "an empty deck reshuffles the discard pile")
	# The discard was [c, d]; reversing leaves [d, c] and the draw takes the
	# top (back) card, so the reversed order decides which card comes out.
	_eq(String(hand.back().id), "c", "the shuffler controls the reshuffled order")

	step = RULES.draw_step([{"id": "z", "uid": 9}], [1, 2, 3], [], 3, 0, 1, 30, Callable())
	_eq([step.outcome, String(step.card.id)], ["burned", "z"], "a full hand burns the drawn card")
	step = RULES.draw_step([], [1, 2, 3], [], 3, 0, 1, 30, Callable())
	_eq([step.outcome, int(step.fatigue)], ["none", 0], "a full hand with nothing to draw does nothing")

	var fatigued: Dictionary = RULES.draw_step([], [], [], 8, 0, 1, 30, Callable())
	_eq([fatigued.outcome, int(fatigued.fatigue), int(fatigued.damage), bool(fatigued.survived)], ["fatigue", 1, 1, true], "first fatigue deals base damage")
	fatigued = RULES.draw_step([], [], [], 8, 2, 1, 30, Callable())
	_eq([int(fatigued.fatigue), int(fatigued.damage)], [3, 3], "fatigue damage grows by one each time")
	fatigued = RULES.draw_step([], [], [], 8, 0, 1, 1, Callable())
	_eq(bool(fatigued.survived), false, "fatigue can be lethal")
	fatigued = RULES.draw_step([], [], [], 8, 0, 2, 30, Callable())
	_eq(int(fatigued.damage), 2, "a raised fatigue base is respected")


func _test_engine_and_end_state() -> void:
	var engine := _unit(4, 7, {"id": "mise_the_thousand_handed"})
	_eq(RULES.mise_engine_triggers(2, [engine]), true, "cheap play triggers the engine")
	_eq(RULES.mise_engine_triggers(3, [engine]), false, "expensive play does not trigger")
	_eq(RULES.mise_engine_triggers(1, []), false, "no engine, no trigger")
	_eq(RULES.mise_engine_triggers(1, [_unit(4, 0, {"id": "mise_the_thousand_handed"})]), false, "a dead engine does not trigger")

	_eq(RULES.battle_over(0, 10), "enemy_dead", "enemy at zero ends the battle")
	_eq(RULES.battle_over(10, 0), "player_dead", "player at zero ends the battle")
	_eq(RULES.battle_over(0, 0), "enemy_dead", "a simultaneous lethal counts as a win")
	_eq(RULES.battle_over(5, 5), "", "both alive means the battle continues")

	_eq(RULES.opening_unit_for("banquet_tyrant"), "dough_golem", "the boss opens with dough_golem")
	_eq(RULES.opening_unit_for("unknown"), "pickle_imp", "an unknown encounter falls back to pickle_imp")


# ------------------------------------------------------------------ kitchen --

func _test_kitchen() -> void:
	_eq(RULES.scaled_recipe_cost(2, 1.0), 2, "recipe cost is unchanged at identity")
	_eq(RULES.scaled_recipe_cost(1, 1.5), 2, "recipe cost rounds up")
	_eq(RULES.scaled_recipe_cost(3, 0.1), 1, "recipe cost never drops below one")

	var fixed := {"cost": {"meat": 1, "herb": 1}}
	_eq(RULES.can_cook({"meat": 1, "herb": 1, "fungus": 0}, fixed, 1.0), true, "exact ingredients allow cooking")
	_eq(RULES.can_cook({"meat": 1, "herb": 0, "fungus": 5}, fixed, 1.0), false, "other ingredients cannot substitute")
	_eq(RULES.can_cook({"meat": 1, "herb": 1}, fixed, 2.0), false, "a cost multiplier can make a recipe unaffordable")

	var any := {"cost_any": 2}
	_eq(RULES.can_cook({"fungus": 2}, any, 1.0), true, "cost_any accepts any ingredients")
	_eq(RULES.can_cook({"fungus": 1}, any, 1.0), false, "cost_any needs the full total")

	var pantry := {"fungus": 2, "herb": 1, "meat": 1, "ember": 1}
	var spent: Array[String] = RULES.recipe_spend(pantry, fixed, 1.0)
	_eq([spent, pantry], [["meat", "herb"], {"fungus": 2, "herb": 0, "meat": 0, "ember": 1}], "fixed cost spends exactly its ingredients")
	pantry = {"fungus": 1, "herb": 1, "meat": 1, "ember": 1}
	spent = RULES.recipe_spend(pantry, any, 1.0)
	_eq([spent, pantry.fungus, pantry.herb, pantry.meat], [["fungus", "herb"], 0, 0, 1], "cost_any drains fungus, herb, meat, ember in order")

	var exhausted: Dictionary = RULES.dish_servings_after_play({"servings": 2}, {"servings": 2})
	_eq([int(exhausted.remaining), bool(exhausted.exhausted)], [1, false], "first serving leaves one")
	exhausted = RULES.dish_servings_after_play({"servings": 1}, {"servings": 1})
	_eq([int(exhausted.remaining), bool(exhausted.exhausted)], [0, true], "last serving exhausts the dish")
	exhausted = RULES.dish_servings_after_play({}, {"servings": 3})
	_eq(int(exhausted.remaining), 2, "a runtime card without a serving count uses the definition")


func _test_registry() -> void:
	for effect: String in RULES.CARD_EFFECTS:
		var meta: Dictionary = RULES.CARD_EFFECTS[effect]
		_eq(meta.has("dispatch") and meta.has("target") and meta.has("value_fields"), true, "registry row %s is complete" % effect)
	var needs_target := {"effect": "target_enemy_damage"}
	_eq(RULES.effect_needs_target(needs_target), true, "a targeted effect asks for a target")
	_eq(RULES.effect_needs_target({"effect": "draw"}), false, "an untargeted effect does not")
	_eq(RULES.effect_needs_target({}), false, "a card without an effect does not")
	_eq(RULES.effect_needs_target({"effect": "not_registered"}), false, "an unknown effect is treated as untargeted")


func _run() -> void:
	_test_hero_math()
	_test_unit_math()
	_test_build_unit()
	_test_guards()
	_test_draw_step()
	_test_engine_and_end_state()
	_test_kitchen()
	_test_registry()

	print("[BATTLE_RULES] %d assertions" % checks)
	if failures.is_empty():
		print("[BATTLE_RULES_PASS] hero math, unit math, summons, guards, enemy targeting, draw/fatigue, engine, end state and recipes validated")
		quit(0)
	else:
		print("[BATTLE_RULES_FAIL] %d of %d assertions failed" % [failures.size(), checks])
		quit(1)
