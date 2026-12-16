class_name NaidanEnemyAI
extends RefCounted

## Pure enemy-turn planner and turn-start rules.
##
## `next_action()` answers "what does the enemy do next?" from the current
## state and returns {} when there is nothing left. `card_game.gd` owns the
## pacing: it executes each action with its awaits, rendering and juice.
## Decision rules live in `battle_rules.gd`; this module sequences them.
##
## `limits` carries tweak values already read by the caller:
##   max_mana, mana_per_turn, cards_per_turn, max_board_slots,
##   max_hand_size, passive_strength

const RULES := preload("res://scripts/battle_rules.gd")
const DB := preload("res://scripts/card_database.gd")

var plays: int = 0


## Start-of-turn: mana growth, first-summon flag, waking the board and
## mold_monarch's fungus passive. Returns enemy health restored (0 when the
## passive does not apply).
func begin_turn(state: NaidanBattleState, run: NaidanRunState, limits: Dictionary) -> int:
	plays = 0
	state.enemy_max_mana = mini(int(limits.get("max_mana", 8)), state.enemy_max_mana + int(limits.get("mana_per_turn", 1)))
	state.enemy_mana = state.enemy_max_mana
	state.enemy_first_summon = true
	for unit: Dictionary in state.enemy_board:
		unit.ready = true
	var healed := 0
	if String(run.current_encounter_id) == "mold_monarch" and RULES.enemy_has_ingredient(state.enemy_board, "fungus"):
		var passive := int(limits.get("passive_strength", 1))
		var before := state.enemy_health
		state.enemy_health = mini(state.enemy_max_health, state.enemy_health + passive)
		healed = state.enemy_health - before
	return healed


## Draws one enemy card: hand-cap check, reshuffle from discard, then draw.
## `shuffler` is called with the deck after a reshuffle (RNG lives in the host).
func draw_card(state: NaidanBattleState, max_hand: int, shuffler: Callable = Callable()) -> bool:
	if state.enemy_hand.size() >= max_hand:
		return false
	if state.enemy_deck.is_empty():
		if state.enemy_discard.is_empty():
			return false
		state.enemy_deck.append_array(state.enemy_discard)
		state.enemy_discard.clear()
		if shuffler.is_valid():
			shuffler.call(state.enemy_deck)
	if state.enemy_deck.is_empty():
		return false
	state.enemy_hand.append(state.enemy_deck.pop_back())
	return true


## Next step: play the most expensive affordable card while plays and board
## slots remain, otherwise the first ready healthy unit attacks its chosen
## target. {} ends the enemy turn.
func next_action(state: NaidanBattleState, limits: Dictionary, guard_enabled: bool = true) -> Dictionary:
	if plays < int(limits.get("cards_per_turn", 3)) and state.enemy_board.size() < int(limits.get("max_board_slots", 4)):
		var costs: Array = []
		for card: Dictionary in state.enemy_hand:
			costs.append(int(DB.card(String(card.get("id", ""))).get("cost", 0)))
		var hand_index := RULES.best_affordable_card(costs, state.enemy_mana)
		if hand_index >= 0:
			var card_id := String(state.enemy_hand[hand_index].get("id", ""))
			plays += 1
			return {"kind": "play", "hand_index": hand_index, "card_id": card_id}
	for unit: Dictionary in state.enemy_board:
		if bool(unit.get("ready", false)) and int(unit.get("health", 0)) > 0:
			return {
				"kind": "attack",
				"uid": int(unit.get("uid", -1)),
				"target_index": RULES.choose_enemy_attack_target(int(unit.get("attack", 0)), state.player_board, guard_enabled),
			}
	return {}
