extends SceneTree

## EnemyAI unit tests: turn start, draw/reshuffle, play selection, attack
## targeting and a full-turn sequence, all on plain state objects.
## The host only supplies the shuffler; no scene tree is needed.

const ENEMY_AI := preload("res://scripts/enemy_ai.gd")
const BATTLE_STATE := preload("res://scripts/battle_state.gd")
const RUN_STATE := preload("res://scripts/run_state.gd")
const DB := preload("res://scripts/card_database.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [message, expected, actual])
		push_error("[ENEMY_AI_FAIL] " + failures.back())


func _card(id: String, uid: int = 0) -> Dictionary:
	return {"id": id, "uid": uid, "servings": 0}


func _unit(id: String, uid: int, attack: int, health: int, extra: Dictionary = {}) -> Dictionary:
	var definition := DB.card(id)
	var unit := {"id": id, "uid": uid, "attack": attack, "health": health, "max_health": health, "guard": false, "ready": false, "name_key": definition.name_key, "art": definition.art, "ingredient": String(definition.get("ingredient", ""))}
	unit.merge(extra, true)
	return unit


func _world() -> Dictionary:
	var state = BATTLE_STATE.new()
	var run = RUN_STATE.new()
	run.current_encounter_id = "picklemancer"
	state.enemy_health = 20
	state.enemy_max_health = 20
	state.player_health = 28
	state.player_max_health = 28
	return {"state": state, "run": run, "ai": ENEMY_AI.new()}


func _limits(overrides: Dictionary = {}) -> Dictionary:
	var limits := {"max_mana": 8, "mana_per_turn": 1, "cards_per_turn": 3, "max_board_slots": 4, "max_hand_size": 8, "passive_strength": 1}
	limits.merge(overrides, true)
	return limits


func _test_begin_turn() -> void:
	var w := _world()
	var state = w.state
	var ai = w.ai
	state.enemy_max_mana = 0
	state.enemy_board.assign([_unit("pickle_imp", 1, 2, 2), _unit("dough_golem", 2, 3, 5)])
	ai.plays = 2
	var healed: int = ai.begin_turn(state, w.run, _limits())
	_eq([state.enemy_max_mana, state.enemy_mana], [1, 1], "mana grows by one and refills")
	_eq([state.enemy_first_summon, ai.plays], [true, 0], "turn start resets the first-summon flag and the play counter")
	_eq([state.enemy_board[0].ready, state.enemy_board[1].ready], [true, true], "every enemy unit wakes up")
	_eq(healed, 0, "a non-mold encounter has no fungal heal")

	state.enemy_max_mana = 8
	ai.begin_turn(state, w.run, _limits({"mana_per_turn": 1}))
	_eq(state.enemy_max_mana, 8, "mana never exceeds the cap")

	# mold_monarch heals when a fungus carrier stands on the board.
	w = _world()
	state = w.state
	w.run.current_encounter_id = "mold_monarch"
	state.enemy_health = 12
	state.enemy_board.assign([_unit("moldling", 1, 2, 4)])
	healed = w.ai.begin_turn(state, w.run, _limits({"passive_strength": 3}))
	_eq([healed, state.enemy_health], [3, 15], "mold_monarch restores health while fungus is on the board")
	state.enemy_health = 19
	healed = w.ai.begin_turn(state, w.run, _limits({"passive_strength": 3}))
	_eq([healed, state.enemy_health], [1, 20], "mold_monarch healing is capped at the enemy maximum")
	w = _world()
	state = w.state
	w.run.current_encounter_id = "mold_monarch"
	state.enemy_board.assign([_unit("pickle_imp", 1, 2, 2)])
	_eq(w.ai.begin_turn(state, w.run, _limits({"passive_strength": 3})), 0, "no fungus means no mold_monarch heal")


func _test_draw_card() -> void:
	var w := _world()
	var state = w.state
	state.enemy_deck.assign([_card("pickle_imp", 1), _card("cellar_rat", 2)])
	_eq(w.ai.draw_card(state, 8), true, "a card is drawn from a stocked deck")
	_eq([state.enemy_hand.size(), state.enemy_deck.size(), String(state.enemy_hand[0].id)], [1, 1, "cellar_rat"], "the draw takes the top card")

	w = _world()
	state = w.state
	state.enemy_discard.assign([_card("pickle_imp", 1), _card("moldling", 2)])
	var shuffled := {"count": 0}
	var shuffler := func(cards: Array) -> void:
		cards.reverse()
		shuffled.count += 1
	_eq(w.ai.draw_card(state, 8, shuffler), true, "an empty deck reshuffles the discard pile")
	_eq([int(shuffled.count), state.enemy_discard.size(), state.enemy_deck.size(), state.enemy_hand.size()], [1, 0, 1, 1], "the reshuffle moves the discard pile into the deck")
	_eq(String(state.enemy_hand[0].id), "pickle_imp", "the reshuffled order decides what is drawn")

	w = _world()
	_eq(w.ai.draw_card(w.state, 8), false, "an empty deck and discard draw nothing")
	w = _world()
	w.state.enemy_hand.assign([_card("pickle_imp", 1), _card("pickle_imp", 2)])
	w.state.enemy_deck.assign([_card("moldling", 3)])
	_eq(w.ai.draw_card(w.state, 2), false, "a full enemy hand does not draw")
	_eq([w.state.enemy_hand.size(), w.state.enemy_deck.size()], [2, 1], "a full hand leaves the deck untouched")


func _test_play_selection() -> void:
	var w := _world()
	var state = w.state
	var ai = w.ai
	state.enemy_max_mana = 3
	state.enemy_mana = 3
	state.enemy_hand.assign([_card("pickle_imp"), _card("dough_golem"), _card("moldling")])
	# pickle_imp 1, dough_golem 3, moldling 2
	var action: Dictionary = ai.next_action(state, _limits(), true)
	_eq([String(action.get("kind", "")), int(action.hand_index), int(ai.plays)], ["play", 1, 1], "the enemy plays the most expensive affordable card")
	_eq(ai.next_action(state, _limits({"cards_per_turn": 1}), true).get("kind", ""), "", "once the per-turn card limit is reached the enemy stops playing")
	ai.plays = 0
	state.enemy_mana = 0
	_eq(ai.next_action(state, _limits(), true).get("kind", ""), "", "with no mana and no attackers the turn ends")

	ai = ENEMY_AI.new()
	state = _world().state
	state.enemy_hand.assign([_card("pickle_imp")])
	state.enemy_mana = 5
	_eq(ai.next_action(state, _limits({"max_board_slots": 0}), true).get("kind", ""), "", "a full board stops the enemy from playing")

	ai = ENEMY_AI.new()
	state = _world().state
	state.enemy_hand.assign([_card("pickle_imp"), _card("moldling")])
	state.enemy_mana = 1
	_eq([String(ai.next_action(state, _limits(), true).get("card_id", ""))], ["pickle_imp"], "the enemy plays the card it can afford")


func _test_attack_targeting() -> void:
	var w := _world()
	var state = w.state
	var ai = w.ai
	state.enemy_board.assign([_unit("pickle_imp", 10, 2, 2, {"ready": true}), _unit("dough_golem", 11, 3, 5, {"ready": false})])
	state.player_board.assign([_unit("coal_squire", 1, 1, 2), _unit("pan_paladin", 2, 2, 4, {"guard": true})])
	var action: Dictionary = ai.next_action(state, _limits(), true)
	_eq([String(action.kind), int(action.uid), int(action.target_index)], ["attack", 10, 1], "a ready enemy attacks the guard first")
	_eq(ai.next_action(state, _limits(), false).target_index, 0, "with guards disabled the enemy attacks the unit it can kill")

	# nothing killable and no guard: the attack targets the hero (-1).
	state.player_board.assign([_unit("pan_paladin", 2, 2, 4)])
	_eq(ai.next_action(state, _limits(), true).target_index, -1, "no killable unit means the hero is attacked")

	# not ready / dead units are skipped.
	state.enemy_board.assign([_unit("pickle_imp", 10, 2, 2, {"ready": false}), _unit("dough_golem", 11, 3, 0, {"ready": true})])
	_eq(ai.next_action(state, _limits(), true), {}, "sleeping or dead units do not attack")

	# plays come before attacks.
	state.enemy_hand.assign([_card("pickle_imp")])
	state.enemy_mana = 1
	state.enemy_board.assign([_unit("pickle_imp", 10, 2, 2, {"ready": true})])
	_eq(String(ai.next_action(state, _limits(), true).kind), "play", "the enemy plays cards before attacking")


func _test_full_turn_sequence() -> void:
	var w := _world()
	var state = w.state
	var ai = w.ai
	state.enemy_max_mana = 2
	state.enemy_hand.assign([_card("pickle_imp"), _card("moldling")])
	state.enemy_deck.assign([_card("cellar_rat")])
	state.enemy_board.assign([_unit("dough_golem", 11, 3, 5)])
	state.player_board.assign([_unit("coal_squire", 1, 1, 2)])
	ai.begin_turn(state, w.run, _limits({"mana_per_turn": 1, "cards_per_turn": 3, "max_board_slots": 4}))
	ai.draw_card(state, 8)
	_eq([state.enemy_max_mana, state.enemy_hand.size()], [3, 3], "the turn starts with 3 mana and a drawn card")
	var kinds: Array = []
	var guard := 0
	while guard < 12:
		guard += 1
		var action: Dictionary = ai.next_action(state, _limits({"mana_per_turn": 1, "cards_per_turn": 3, "max_board_slots": 4}), true)
		if action.is_empty():
			break
		kinds.append(String(action.kind))
		# simulate the executor's effect on the state
		if String(action.kind) == "play":
			var card: Dictionary = state.enemy_hand.pop_at(int(action.hand_index))
			state.enemy_mana -= int(DB.card(String(card.id)).cost)
			state.enemy_board.append(_unit(String(card.id), 100 + kinds.size(), 2, 2))
		else:
			for unit: Dictionary in state.enemy_board:
				if int(unit.uid) == int(action.uid):
					unit.ready = false
	_eq(kinds, ["play", "play", "attack"], "a full turn plays affordable cards then the units that were already awake attack once (summoned units start asleep)")
	_eq(ai.next_action(state, _limits({"cards_per_turn": 3, "max_board_slots": 4}), true), {}, "the turn is over once nothing is affordable or ready")


func _run() -> void:
	_test_begin_turn()
	_test_draw_card()
	_test_play_selection()
	_test_attack_targeting()
	_test_full_turn_sequence()
	print("[ENEMY_AI] %d checks" % checks)
	if failures.is_empty():
		print("[ENEMY_AI_PASS] turn start, draw/reshuffle, card selection, attack targeting and full-turn sequence validated")
		quit(0)
	else:
		print("[ENEMY_AI_FAIL] %d of %d checks failed" % [failures.size(), checks])
		quit(1)
