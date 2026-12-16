extends SceneTree

## CardEffectResolver unit tests: effects, combat, harvest, summon, engine,
## enrage, fatigue and targeted spells asserted directly on BattleState /
## RunState through a recording fake host — no Control, no scene tree.
## The fake host implements the same call surface card_game.gd provides.

const RESOLVER := preload("res://scripts/card_effect_resolver.gd")
const BATTLE_STATE := preload("res://scripts/battle_state.gd")
const RUN_STATE := preload("res://scripts/run_state.gd")
const DB := preload("res://scripts/card_database.gd")

var failures: Array[String] = []
var checks := 0


class FakeHost extends RefCounted:
	var events: Array[Dictionary] = []
	var logs: Array[String] = []
	var renders := 0
	var banner_text := ""
	var banner_color := Color.WHITE
	var screen_name := "battle"
	var debug_fast := true
	var suppress_juice := false
	var juice = null
	var pending_action := {}
	var pending_draw_reveals := {}
	var enemy_hero_anchor := Vector2(220, 75)
	var tweaks := {}
	var spell_hand_index := -1

	func t(key: String, _args: Variant = {}) -> String:
		return key

	func _log(message: String) -> void:
		logs.append(message)

	func _queue_juice_event(event: Dictionary) -> void:
		events.append(event)

	func _consume_tweak_int(identifier: StringName, fallback: int) -> int:
		return int(tweaks.get(String(identifier), fallback))

	func _consume_tweak_float(identifier: StringName, fallback: float) -> float:
		return float(tweaks.get(String(identifier), fallback))

	func _tweak_int(identifier: StringName, fallback: int) -> int:
		return int(tweaks.get(String(identifier), fallback))

	func _tweak_float(identifier: StringName, fallback: float) -> float:
		return float(tweaks.get(String(identifier), fallback))

	func _unit_visual_rect(_unit: Dictionary) -> Rect2:
		return Rect2(400, 200, 158, 142)

	func _card_visual_rect(_card: Dictionary) -> Rect2:
		return Rect2(560, 540, 138, 164)

	func _ingredient_name(ingredient: String) -> String:
		return ingredient

	func _shuffle_gameplay(_values: Array) -> void:
		pass

	func _target_battle_zone(_identifier: StringName) -> Rect2:
		return Rect2(600, 600, 80, 80)

	func _update_run_dish_servings(_uid: int, _remaining: int) -> void:
		pass

	func _render_battle() -> void:
		renders += 1

	func _check_end_state() -> bool:
		return false

	func _tutorial_complete_action(_action: String) -> void:
		pass

	func _pending_spell_hand_index() -> int:
		return spell_hand_index

	func kinds() -> Array:
		var out: Array = []
		for event in events:
			out.append(String(event.get("kind", "")))
		return out


func _initialize() -> void:
	call_deferred("_run")


func _eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [message, expected, actual])
		push_error("[CARD_EFFECT_FAIL] " + failures.back())


func _card(id: String, uid: int) -> Dictionary:
	return {"id": id, "uid": uid, "servings": 0}


func _unit(id: String, uid: int, attack: int, health: int, extra: Dictionary = {}) -> Dictionary:
	var definition := DB.card(id)
	var unit := {
		"id": id, "uid": uid, "attack": attack, "health": health, "max_health": health,
		"guard": bool(definition.get("guard", false)), "ready": false,
		"name_key": definition.name_key, "art": definition.art,
		"ingredient": String(definition.get("ingredient", "")),
	}
	unit.merge(extra, true)
	return unit


## Fresh world with a mid-run player and one enemy encounter.
func _world() -> Dictionary:
	var state = BATTLE_STATE.new()
	var run = RUN_STATE.new()
	var host := FakeHost.new()
	run.run_active = true
	run.current_encounter_id = "picklemancer"
	run.pantry = {"fungus": 0, "herb": 0, "meat": 0, "ember": 0}
	state.player_health = 20
	state.player_max_health = 28
	state.player_max_mana = 3
	state.player_mana = 3
	state.enemy_health = 20
	state.enemy_max_health = 20
	state.turn_number = 1
	state.is_player_turn = true
	return {"state": state, "run": run, "host": host, "resolver": RESOLVER.new(state, run, host)}


func _test_paying_and_basic_spells() -> void:
	var w := _world()
	var state = w.state
	var resolver = w.resolver
	state.player_hand.assign([_card("precise_chop", 1), _card("searing_arc", 2)])
	state.player_mana = 1
	_eq(resolver.pay_and_remove_hand_card(1), false, "a card that costs more than the mana pool is not paid for")
	_eq([state.player_mana, state.player_hand.size()], [1, 2], "a refused payment leaves mana and hand untouched")
	_eq(resolver.pay_and_remove_hand_card(0), true, "an affordable card is paid for")
	_eq([state.player_mana, state.player_hand.size()], [0, 1], "payment deducts mana and removes the card")

	# searing_arc: 2 damage to every enemy unit, then dead units are removed.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.player_board.append(_unit("coal_squire", 1, 1, 2))
	state.enemy_board.assign([_unit("pickle_imp", 10, 2, 2), _unit("dough_golem", 11, 3, 5)])
	state.player_hand.assign([_card("searing_arc", 3)])
	state.player_mana = 3
	resolver.resolve_nontarget_card(0)
	_eq(state.player_mana, 0, "searing_arc spends 3 mana")
	_eq(state.enemy_board.size(), 1, "searing_arc removes enemy units at or below zero health")
	_eq(String(state.enemy_board[0].id), "dough_golem", "the surviving enemy keeps its place")
	_eq(int(state.enemy_board[0].health), 3, "the surviving enemy takes 2 damage")
	_eq(int(state.player_board[0].health), 2, "area damage does not touch the player board")
	_eq(state.player_discard.size(), 1, "a played spell goes to the discard pile")
	_eq(w.run.pantry.herb, 1, "killing an ingredient enemy with exact damage harvests it")
	_eq(w.run.precise_kills, 1, "the harvest counts as a precise kill")

	# draw: draws two cards.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.player_deck.assign([_card("coal_squire", 10), _card("coal_squire", 11), _card("coal_squire", 12)])
	state.player_hand.assign([_card("mise_en_place", 1)])
	state.player_mana = 2
	resolver.resolve_nontarget_card(0)
	_eq(state.player_hand.size(), 2, "draw adds the drawn cards to the hand")
	_eq(state.player_deck.size(), 1, "draw takes the cards from the deck")

	# armor: gains 5 armor.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.player_hand.assign([_card("kitchen_guard", 1)])
	state.player_mana = 2
	resolver.resolve_nontarget_card(0)
	_eq(state.player_armor, 5, "armor grants 5 armor")

	# mooncap_broth: heal 2 then draw twice.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.player_hand.assign([_card("mooncap_broth", 1)])
	state.player_deck.assign([_card("coal_squire", 20), _card("coal_squire", 21), _card("coal_squire", 22)])
	state.player_mana = 1
	resolver.resolve_nontarget_card(0)
	_eq(state.player_health, 22, "mooncap_broth heals 2")
	_eq(state.player_hand.size(), 2, "mooncap_broth draws two cards")
	_eq(state.player_discard.size(), 0, "the dish stays out of the discard while it has servings")

	# leftover_stew: heal 4 and draw 1.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.player_hand.assign([_card("leftover_stew", 1)])
	state.player_deck.assign([_card("coal_squire", 30)])
	state.player_mana = 1
	resolver.resolve_nontarget_card(0)
	_eq([state.player_health, state.player_hand.size()], [24, 1], "leftover_stew heals 4 and draws 1")

	# dragonpepper_roast: 6 damage straight to the enemy hero.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.player_hand.assign([_card("dragonpepper_roast", 1)])
	state.enemy_armor = 2
	state.player_mana = 3
	resolver.resolve_nontarget_card(0)
	_eq([state.enemy_armor, state.enemy_health], [0, 16], "dragonpepper_roast hits hero armor then health")


func _test_summons_and_legendaries() -> void:
	# braised_bulwark: 5 armor and a 2/3 guard ally when a slot is free.
	var w := _world()
	var state = w.state
	var resolver = w.resolver
	state.player_hand.assign([_card("braised_bulwark", 1)])
	state.player_mana = 2
	resolver.resolve_nontarget_card(0)
	_eq(state.player_armor, 5, "braised_bulwark grants 5 armor")
	_eq(state.player_board.size(), 1, "braised_bulwark summons one guardian")
	_eq([state.player_board[0].attack, state.player_board[0].health, state.player_board[0].guard], [2, 3, true], "the guardian is a 2/3 guard")
	_eq(state.player_board[0].ready, false, "the summoned guardian starts asleep")

	# A full board blocks the guardian summon but still grants armor.
	w = _world()
	state = w.state
	resolver = w.resolver
	for index in range(4):
		state.player_board.append(_unit("coal_squire", 100 + index, 1, 2))
	state.player_hand.assign([_card("braised_bulwark", 1)])
	state.player_mana = 2
	resolver.resolve_nontarget_card(0)
	_eq([state.player_armor, state.player_board.size()], [5, 4], "a full board blocks the guardian but keeps the armor")

	# bell_of_the_last_service: heal 8, +3/+3 and ready to every ally.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.player_board.append(_unit("coal_squire", 1, 1, 2))
	state.player_hand.assign([_card("bell_of_the_last_service", 1)])
	state.player_mana = 8
	resolver.resolve_nontarget_card(0)
	_eq(state.player_health, 28, "the bell heals up to the cap")
	_eq([state.player_board[0].attack, state.player_board[0].health, state.player_board[0].max_health, state.player_board[0].ready], [4, 5, 5, true], "the bell buffs and readies every ally")

	# the_sovereign_cleaver: 5 to all enemies and the hero; kills harvest.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.enemy_board.assign([_unit("pickle_imp", 10, 2, 2), _unit("moldling", 11, 2, 4), _unit("dough_golem", 12, 3, 6)])
	state.player_hand.assign([_card("the_sovereign_cleaver", 1)])
	state.player_mana = 7
	resolver.resolve_nontarget_card(0)
	_eq(state.enemy_board.size(), 1, "the cleaver clears enemy units at 5 health or less")
	_eq(state.enemy_health, 15, "the cleaver hits the enemy hero for 5")
	_eq(String(state.enemy_board[0].id), "dough_golem", "a 6-health enemy survives the 5-damage cleaver")
	_eq(int(state.enemy_board[0].health), 1, "the surviving dough_golem is left at 1 health")
	_eq(w.run.pantry.herb, 1, "the cleaver's kill harvests the fallen herb carrier")
	_eq(w.run.pantry.fungus, 1, "the cleaver's kill harvests the fallen fungus carrier too")

	# summon_unit: hero-power bonus applies to the next ally summon only.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.next_summon_attack_bonus = 2
	var first: Dictionary = resolver.summon_unit("coal_squire", true, true)
	var second: Dictionary = resolver.summon_unit("coal_squire", true, true)
	_eq([first.attack, second.attack], [3, 1], "the next-summon attack bonus is consumed once")
	_eq(state.player_armor, 2, "each coal_squire grants 1 armor on play")
	_eq(state.player_board.size(), 2, "both allies are on the board")
	_eq(w.host.kinds().has("summon"), true, "summoning queues a summon event")


func _test_on_play_effects() -> void:
	# pepper_mage: hero_damage_on_play hits the enemy hero for 2.
	var w := _world()
	var resolver = w.resolver
	resolver.summon_unit("pepper_mage", true, true)
	_eq(w.state.enemy_health, 18, "pepper_mage deals 2 to the enemy hero on play")

	# broth_elemental: draws a card then heals 1.
	w = _world()
	resolver = w.resolver
	w.state.player_deck.assign([_card("coal_squire", 40), _card("coal_squire", 41)])
	resolver.summon_unit("broth_elemental", true, true)
	_eq([w.state.player_hand.size(), w.state.player_health], [1, 21], "broth_elemental draws 1 and heals 1")

	# cursed_onion: enemy_on_play_damage hurts the enemy hero for 1.
	w = _world()
	resolver = w.resolver
	resolver.summon_unit("cursed_onion", false, true)
	_eq(w.state.enemy_health, 19, "cursed_onion costs the enemy hero 1 health")

	# gravy_specter: enemy_heal_on_play heals the enemy hero by 2, capped.
	w = _world()
	resolver = w.resolver
	w.state.enemy_health = 15
	resolver.summon_unit("gravy_specter", false, true)
	_eq(w.state.enemy_health, 17, "gravy_specter heals the enemy hero by 2")
	w = _world()
	resolver = w.resolver
	w.state.enemy_health = 20
	resolver.summon_unit("gravy_specter", false, true)
	_eq(w.state.enemy_health, 20, "enemy healing never exceeds the enemy maximum")

	# picklemancer passive: only the first enemy summon of the turn gains health.
	w = _world()
	resolver = w.resolver
	w.run.current_encounter_id = "picklemancer"
	w.state.enemy_first_summon = true
	var first: Dictionary = resolver.summon_unit("dough_golem", false, true)
	var later: Dictionary = resolver.summon_unit("dough_golem", false, true)
	_eq([first.health, later.health], [6, 5], "picklemancer's passive boosts only the first summon")
	_eq(w.state.enemy_first_summon, false, "the first-summon flag is cleared by an enemy summon")


func _test_combat_and_harvest() -> void:
	# unit combat trades both attacks; exact lethal harvests, overkill ruins.
	var w := _world()
	var state = w.state
	var resolver = w.resolver
	var attacker := _unit("coal_squire", 1, 1, 2)
	var defender := _unit("pickle_imp", 10, 2, 1)
	state.player_board.append(attacker)
	state.enemy_board.append(defender)
	resolver.resolve_unit_combat(attacker, defender, true)
	_eq([int(defender.health), int(attacker.health)], [0, 0], "combat applies both units' attack")
	_eq([w.run.pantry.herb, w.run.precise_kills, w.run.overkills], [1, 1, 0], "exact lethal in combat harvests the ingredient")
	_eq(w.host.kinds().count("death"), 2, "both dead units queue a death event")
	resolver.remove_dead_units()
	_eq([state.player_board.size(), state.enemy_board.size()], [0, 0], "remove_dead_units clears both boards")

	w = _world()
	resolver = w.resolver
	w.state.enemy_board.append(_unit("pickle_imp", 11, 2, 2))
	resolver.damage_unit(w.state.enemy_board[0], 5, true)
	_eq([w.run.pantry.herb, w.run.overkills, w.run.precise_kills], [0, 1, 0], "overkill ruins the ingredient instead of harvesting it")
	_eq(w.host.banner_color, Color("#D95757"), "overkill shows the warning banner")
	_eq(w.host.banner_text, "battle.overkill_ruined", "overkill banner uses the ruined-load text")
	_eq(w.state.enemy_board[0].health, -3, "the damaged unit keeps the negative health until cleanup")

	# damage_player: armor absorbs first, then health; events are queued.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.player_armor = 3
	resolver.damage_player(5)
	_eq([state.player_armor, state.player_health], [0, 18], "player armor absorbs damage before health")
	_eq(w.host.kinds(), ["armor_absorb", "armor_break", "hero_damage"], "armor absorb, break and hero damage events are queued in order")

	# boss enrage: banquet_tyrant enrages once at half health.
	w = _world()
	state = w.state
	resolver = w.resolver
	w.run.current_encounter_id = "banquet_tyrant"
	state.enemy_health = 18
	state.enemy_max_health = 34
	state.enemy_board.append(_unit("dough_golem", 12, 3, 5))
	resolver.damage_enemy_hero(2)
	_eq(state.boss_enraged, true, "banquet_tyrant enrages at half health")
	_eq([state.enemy_board[0].attack, state.enemy_board[0].health, state.enemy_board[0].max_health], [4, 6, 6], "the boss buffs its board on enrage")
	_eq(w.host.kinds().has("boss_enrage"), true, "enrage queues a boss_enrage event")
	resolver.damage_enemy_hero(2)
	_eq([state.enemy_board[0].attack, state.enemy_board[0].health], [4, 6], "the boss enrages only once")


func _test_targeted_spells() -> void:
	var w := _world()
	var state = w.state
	var host = w.host
	var resolver = w.resolver
	state.enemy_board.append(_unit("dough_golem", 12, 3, 5))
	state.player_hand.assign([_card("precise_chop", 1)])
	state.player_mana = 1
	host.spell_hand_index = 0
	host.pending_action = {"kind": "spell", "hand_index": 0, "card_uid": 1, "effect": "target_enemy_damage"}
	resolver.resolve_targeted_spell(0, false, false)
	_eq([state.enemy_board[0].health, state.player_mana, host.pending_action], [3, 0, {}], "precise_chop deals exactly 2 to the chosen enemy, pays 1 mana and clears the pending action")

	# lethal precise_chop: the target dies, the harvest is recorded, the board is cleaned.
	w = _world()
	state = w.state
	host = w.host
	resolver = w.resolver
	state.enemy_board.append(_unit("pickle_imp", 10, 2, 2))
	state.player_hand.assign([_card("precise_chop", 1)])
	state.player_mana = 1
	host.spell_hand_index = 0
	host.pending_action = {"kind": "spell", "hand_index": 0, "card_uid": 1, "effect": "target_enemy_damage"}
	resolver.resolve_targeted_spell(0, false, false)
	_eq([state.enemy_health, state.enemy_board.size()], [20, 0], "a lethal precise_chop removes the unit without touching the enemy hero")
	_eq([w.run.pantry.herb, w.run.precise_kills], [1, 1], "a lethal precise_chop harvests the ingredient as a precise kill")

	# invalid target: wrong side for a friendly-only effect is ignored.
	w = _world()
	state = w.state
	host = w.host
	resolver = w.resolver
	state.player_board.append(_unit("coal_squire", 1, 1, 2))
	state.player_hand.assign([_card("seasoned_strike", 1)])
	state.player_mana = 2
	host.spell_hand_index = 0
	host.pending_action = {"kind": "spell", "hand_index": 0, "card_uid": 1, "effect": "target_friend_buff"}
	resolver.resolve_targeted_spell(0, false, false)
	_eq([state.player_mana, state.player_hand.size()], [2, 1], "an invalid target neither pays mana nor removes the card")
	_eq(int(state.player_board[0].attack), 1, "an invalid target leaves the board untouched")

	# seasoned_strike on a friendly unit: +2/+2.
	resolver.resolve_targeted_spell(0, true, false)
	_eq([state.player_board[0].attack, state.player_board[0].health, state.player_board[0].max_health], [3, 4, 4], "seasoned_strike grants +2/+2 to the chosen ally")
	_eq([state.player_mana, state.player_hand.size(), host.pending_action], [0, 0, {}], "the buff spell pays its cost, leaves the hand and clears the pending action")

	# insufficient mana on a targeted spell: refused, card kept.
	w = _world()
	state = w.state
	host = w.host
	resolver = w.resolver
	state.enemy_board.append(_unit("pickle_imp", 10, 2, 2))
	state.player_hand.assign([_card("precise_chop", 1)])
	state.player_mana = 0
	host.spell_hand_index = 0
	host.pending_action = {"kind": "spell", "hand_index": 0, "card_uid": 1, "effect": "target_enemy_damage"}
	resolver.resolve_targeted_spell(0, false, false)
	_eq([state.player_hand.size(), state.enemy_board[0].health, host.pending_action], [1, 2, {}], "a targeted spell without enough mana is refused and keeps the card")
	_eq(host.banner_text, "battle.not_enough_mana", "the refused spell explains the mana shortfall")


func _test_engine_and_fatigue() -> void:
	# mise engine: a cheap play while the engine lives restores 1 mana and draws 1.
	var w := _world()
	var state = w.state
	var resolver = w.resolver
	state.player_board.append(_unit("mise_the_thousand_handed", 1, 4, 7))
	state.player_mana = 2
	state.player_max_mana = 3
	state.player_deck.assign([_card("coal_squire", 50), _card("coal_squire", 51)])
	state.player_hand.assign([_card("kitchen_guard", 2)])
	resolver.resolve_nontarget_card(0)
	_eq(state.player_mana, 1, "the engine restores 1 mana after a 2-cost card (2 paid, 1 back)")
	_eq(state.player_hand.size(), 1, "the engine draws 1 card")
	_eq(w.host.kinds().has("legendary_engine"), true, "the engine queues its trigger event")

	# engine does not fire for expensive cards or without the engine unit.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.player_deck.assign([_card("coal_squire", 50), _card("coal_squire", 51)])
	state.player_hand.assign([_card("kitchen_guard", 2)])
	state.player_mana = 2
	resolver.resolve_nontarget_card(0)
	_eq([state.player_mana, state.player_hand.size()], [0, 0], "no engine, no bonus mana and no extra draw")

	# fatigue: empty deck and discard hurt the player and grow each draw.
	w = _world()
	state = w.state
	resolver = w.resolver
	_eq(resolver.draw_player_card(), true, "the first fatigue draw survives at full health")
	_eq([state.player_health, state.fatigue], [19, 1], "the first fatigue deals base 1 damage")
	resolver.draw_player_card()
	_eq([state.player_health, state.fatigue], [17, 2], "the second fatigue deals 2 damage")

	# lethal fatigue returns false so callers stop drawing.
	w = _world()
	state = w.state
	resolver = w.resolver
	state.player_health = 1
	_eq(resolver.draw_player_card(), false, "lethal fatigue reports failure to the caller")
	_eq(state.player_health, 0, "lethal fatigue drops health to zero")

	# a full hand burns the drawn card instead of adding it.
	w = _world()
	state = w.state
	resolver = w.resolver
	for index in range(8):
		state.player_hand.append(_card("coal_squire", 200 + index))
	state.player_deck.assign([_card("coal_squire", 300)])
	_eq(resolver.draw_player_card(), true, "a full hand still consumes the draw")
	_eq([state.player_hand.size(), state.player_deck.size()], [8, 0], "the burned card leaves the deck without entering the hand")
	_eq(w.host.kinds().has("burn"), true, "burning queues a burn event")


func _run() -> void:
	_test_paying_and_basic_spells()
	_test_summons_and_legendaries()
	_test_on_play_effects()
	_test_combat_and_harvest()
	_test_targeted_spells()
	_test_engine_and_fatigue()
	print("[CARD_EFFECT] %d checks" % checks)
	if failures.is_empty():
		print("[CARD_EFFECT_PASS] effects, summons, on-play, combat, harvest, enrage, targeted spells, engine and fatigue validated on plain state")
		quit(0)
	else:
		print("[CARD_EFFECT_FAIL] %d of %d checks failed" % [failures.size(), checks])
		quit(1)
