class_name NaidanCardEffectResolver
extends RefCounted

## Battle resolution: card effects, combat damage, healing, summoning,
## harvesting, the legendary engine and end-of-action cleanup.
##
## Pure state mutations live here; everything presentational goes through
## `host`, which is `card_game.gd` in the game and a recording fake in the
## unit tests (no Control, no scene tree). `host` must provide:
##   methods: t, _log, _queue_juice_event, _consume_tweak_int/float,
##            _tweak_int/float, _unit_visual_rect, _card_visual_rect,
##            _ingredient_name, _shuffle_gameplay, _target_battle_zone,
##            _update_run_dish_servings, _render_battle, _check_end_state,
##            _tutorial_complete_action, _pending_spell_hand_index
##   members: banner_text, banner_color, screen_name, debug_fast,
##            suppress_juice, juice, pending_action, pending_draw_reveals,
##            enemy_hero_anchor

const DB := preload("res://scripts/card_database.gd")
const RULES := preload("res://scripts/battle_rules.gd")

const TEAL := Color("#55C6A9")
const CRIMSON := Color("#D95757")
const EMBER := Color("#F3A33C")

var state: NaidanBattleState
var run: NaidanRunState
var host: Object


func _init(battle_state: NaidanBattleState, run_state: NaidanRunState, host_object: Object) -> void:
	state = battle_state
	run = run_state
	host = host_object


# ---------------------------------------------------------------- card play --

func pay_and_remove_hand_card(hand_index: int) -> bool:
	if hand_index < 0 or hand_index >= state.player_hand.size():
		return false
	var definition := DB.card(state.player_hand[hand_index].id)
	if int(definition.cost) > state.player_mana:
		return false
	state.player_mana = state.player_mana - int(definition.cost)
	state.player_hand.pop_at(hand_index)
	return true


func resolve_nontarget_card(hand_index: int) -> void:
	if hand_index < 0 or hand_index >= state.player_hand.size():
		return
	var runtime_card := state.player_hand[hand_index]
	var definition := DB.card(runtime_card.id)
	var source_rect: Rect2 = host._card_visual_rect(runtime_card)
	if not pay_and_remove_hand_card(hand_index):
		return
	host._queue_juice_event({"kind": "card_played", "card_id": runtime_card.id, "from_rect": source_rect, "destination": Vector2(640, 330), "cost": int(definition.cost)})
	host._log(host.t("log.chef_plays", {"card": host.t(definition.name_key)}))
	match definition.effect:
		"enemy_area_damage":
			for unit in state.enemy_board.duplicate():
				damage_unit(unit, definition.value, true)
			remove_dead_units()
		"draw":
			for draw_index in range(definition.value):
				if not draw_player_card():
					break
		"armor":
			gain_player_armor(int(definition.value))
		"mooncap_broth":
			heal_player(2)
			if draw_player_card():
				draw_player_card()
		"braised_bulwark":
			gain_player_armor(5)
			if state.player_board.size() < host._consume_tweak_int(&"gameplay.max_board_slots", 4):
				var guardian_attack := maxi(0, roundi(2.0 * host._consume_tweak_float(&"player.unit_attack_multiplier", 1.0)))
				var guardian_health := maxi(1, roundi(3.0 * host._consume_tweak_float(&"player.unit_health_multiplier", 1.0)))
				var guardian := {"id": "pan_token", "uid": state.next_unit_uid, "name_key": "unit.braised_guardian.name", "attack": guardian_attack, "health": guardian_health, "max_health": guardian_health, "guard": true, "ready": false, "art": "braised_bulwark"}
				state.player_board.append(guardian)
				state.next_unit_uid += 1
				host._queue_juice_event({"kind": "summon", "uid": int(guardian.uid), "friendly": true})
		"dragonpepper_roast":
			damage_enemy_hero(6)
		"leftover_stew":
			heal_player(4)
			draw_player_card()
		"sovereign_cleaver":
			host._queue_juice_event({"kind": "legendary_cleave", "position": Vector2(640, 330), "amount": int(definition.value)})
			for unit in state.enemy_board.duplicate():
				damage_unit(unit, int(definition.value), true, true)
			remove_dead_units()
			damage_enemy_hero(int(definition.value))
			host._log(host.t("log.legendary_cleave"))
		"bell_last_service":
			var bell_bonus := int(definition.value)
			heal_player(int(definition.heal))
			host._queue_juice_event({"kind": "legendary_bell", "position": Vector2(640, 430), "amount": bell_bonus})
			for unit in state.player_board:
				unit.attack += bell_bonus
				unit.health += bell_bonus
				unit.max_health += bell_bonus
				unit.ready = true
				host._queue_juice_event({"kind": "buff", "uid": int(unit.uid), "amount": bell_bonus})
			host._log(host.t("log.legendary_bell"))
	finish_played_card(runtime_card, definition)
	trigger_mise_engine(definition)
	host._render_battle()
	host._check_end_state()


func resolve_targeted_spell(target_index: int, friendly: bool, enemy_hero: bool) -> void:
	var hand_index: int = host._pending_spell_hand_index()
	if hand_index < 0 or hand_index >= state.player_hand.size():
		host.pending_action.clear()
		return
	var runtime_card := state.player_hand[hand_index]
	var definition := DB.card(runtime_card.id)
	var effect := String(definition.get("effect", ""))
	var valid_target := (
		(effect == "target_enemy_damage" and not friendly and (enemy_hero or (target_index >= 0 and target_index < state.enemy_board.size())))
		or (effect == "target_friend_buff" and friendly and not enemy_hero and target_index >= 0 and target_index < state.player_board.size())
	)
	if not valid_target:
		return
	if int(definition.cost) > state.player_mana:
		host.pending_action.clear()
		host.banner_text = host.t("battle.not_enough_mana")
		host.banner_color = CRIMSON
		var card_rect: Rect2 = host._card_visual_rect(runtime_card)
		host._queue_juice_event({"kind": "invalid", "position": card_rect.get_center(), "message": host.t("battle.not_enough_mana")})
		host._render_battle()
		return
	var banner_before: String = host.banner_text
	var target_position: Vector2 = host.enemy_hero_anchor if enemy_hero else Vector2(640, 330)
	if friendly and target_index >= 0 and target_index < state.player_board.size():
		var friendly_rect: Rect2 = host._unit_visual_rect(state.player_board[target_index])
		target_position = friendly_rect.position + friendly_rect.size * 0.5
	elif not enemy_hero and target_index >= 0 and target_index < state.enemy_board.size():
		var enemy_rect: Rect2 = host._unit_visual_rect(state.enemy_board[target_index])
		target_position = enemy_rect.position + enemy_rect.size * 0.5
	var source_rect: Rect2 = host._card_visual_rect(runtime_card)
	if not pay_and_remove_hand_card(hand_index):
		host.pending_action.clear()
		return
	host._queue_juice_event({"kind": "card_played", "card_id": runtime_card.id, "from_rect": source_rect, "destination": target_position, "cost": int(definition.cost)})
	if definition.effect == "target_enemy_damage":
		if enemy_hero:
			damage_enemy_hero(definition.value)
			host._log(host.t("log.deals_damage", {"source": host.t(definition.name_key), "damage": int(definition.value), "target": state.enemy_name}))
		elif target_index >= 0 and target_index < state.enemy_board.size():
			var target: Dictionary = state.enemy_board[target_index]
			host._log(host.t("log.deals_damage", {"source": host.t(definition.name_key), "damage": int(definition.value), "target": host.t(target.name_key)}))
			damage_unit(target, definition.value, true)
	elif definition.effect == "target_friend_buff" and friendly and target_index >= 0 and target_index < state.player_board.size():
		var target: Dictionary = state.player_board[target_index]
		target.attack += definition.value
		target.health += definition.value
		target.max_health += definition.value
		host._queue_juice_event({"kind": "buff", "uid": int(target.uid), "position": target_position, "amount": int(definition.value)})
		host._log(host.t("log.seasons", {"source": host.t(definition.name_key), "target": host.t(target.name_key), "value": int(definition.value)}))
	state.player_discard.append(runtime_card)
	trigger_mise_engine(definition)
	host.pending_action.clear()
	if definition.effect == "target_enemy_damage" and not friendly and not enemy_hero:
		host._tutorial_complete_action("target_enemy")
	if host.banner_text == banner_before:
		host.banner_text = host.t("battle.your_turn_mana", {"mana": state.player_mana})
		host.banner_color = TEAL
	remove_dead_units()
	host._render_battle()
	host._check_end_state()


func finish_played_card(runtime_card: Dictionary, definition: Dictionary) -> void:
	if definition.type == "dish":
		var servings := RULES.dish_servings_after_play(runtime_card, definition)
		var remaining := int(servings.remaining)
		host._queue_juice_event({"kind": "serving_spent", "position": Vector2(640, 520), "remaining": remaining, "card_id": String(runtime_card.id)})
		host._update_run_dish_servings(runtime_card.uid, remaining)
		if remaining > 0:
			runtime_card.servings = remaining
			state.player_discard.append(runtime_card)
			host._log(host.t("log.servings_left", {"card": host.t(definition.name_key), "count": remaining}))
		else:
			host._log(host.t("log.final_serving", {"card": host.t(definition.name_key)}))
	else:
		state.player_discard.append(runtime_card)


# ------------------------------------------------------------------- units --

func summon_unit(card_id: String, friendly: bool, trigger_on_play: bool) -> Dictionary:
	var definition := DB.card(card_id)
	var attack_multiplier: float
	var health_multiplier: float
	if friendly:
		attack_multiplier = host._consume_tweak_float(&"player.unit_attack_multiplier", 1.0)
		health_multiplier = host._consume_tweak_float(&"player.unit_health_multiplier", 1.0)
	else:
		attack_multiplier = host._consume_tweak_float(&"enemy.unit_attack_multiplier", 1.0)
		health_multiplier = host._consume_tweak_float(&"enemy.unit_health_multiplier", 1.0)
	var built := RULES.build_unit(
		card_id,
		definition,
		friendly,
		state.next_unit_uid,
		attack_multiplier,
		health_multiplier,
		state.next_summon_attack_bonus,
		run.current_encounter_id,
		state.enemy_first_summon,
		roundi(host._consume_tweak_float(&"enemy.passive_strength_multiplier", 1.0)) if not friendly else 0
	)
	var unit: Dictionary = built.unit
	state.next_unit_uid += 1
	if built.bonus_consumed:
		state.next_summon_attack_bonus = 0
	if not friendly:
		state.enemy_first_summon = false
	if friendly:
		state.player_board.append(unit)
	else:
		state.enemy_board.append(unit)
	host._queue_juice_event({
		"kind": "summon",
		"uid": int(unit.uid),
		"friendly": friendly,
		"card_id": card_id,
		"rarity": String(definition.get("rarity", "common")),
	})
	if trigger_on_play:
		resolve_on_play(definition, friendly, unit)
	return unit


func resolve_on_play(definition: Dictionary, friendly: bool, source_unit: Dictionary = {}) -> void:
	if not String(definition.get("effect", "")).is_empty():
		host._queue_juice_event({"kind": "trigger", "uid": int(source_unit.get("uid", -1)), "friendly": friendly, "name": host.t(String(definition.get("name_key", "juice.trigger")))})
	match definition.get("effect", ""):
		"armor_on_play":
			gain_player_armor(int(definition.value))
		"hero_damage_on_play":
			damage_enemy_hero(definition.value)
		"broth_on_play":
			if draw_player_card():
				heal_player(1)
		"enemy_on_play_damage":
			var enemy_before := state.enemy_health
			state.enemy_health = maxi(0, state.enemy_health - int(definition.value))
			if state.enemy_health < enemy_before:
				host._queue_juice_event({"kind": "hero_damage", "side": "enemy", "amount": enemy_before - state.enemy_health})
		"enemy_heal_on_play":
			var enemy_heal_before := state.enemy_health
			state.enemy_health = mini(state.enemy_max_health, state.enemy_health + int(definition.value))
			if state.enemy_health > enemy_heal_before:
				host._queue_juice_event({"kind": "heal", "side": "enemy", "amount": state.enemy_health - enemy_heal_before})


func resolve_unit_combat(attacker: Dictionary, defender: Dictionary, player_attacks: bool) -> void:
	var damage := RULES.combat_damage(attacker, defender)
	var attacker_rect: Rect2 = host._unit_visual_rect(attacker)
	var defender_rect: Rect2 = host._unit_visual_rect(defender)
	host._queue_juice_event({
		"kind": "attack",
		"uid": int(attacker.uid),
		"from_rect": attacker_rect,
		"destination": defender_rect.position + defender_rect.size * 0.5,
		"art": String(attacker.art),
		"enemy": not player_attacks,
	})
	damage_unit(defender, int(damage.to_defender), player_attacks)
	damage_unit(attacker, int(damage.to_attacker), false)


func damage_unit(unit: Dictionary, amount: int, enemy_target: bool, force_precise_harvest := false) -> void:
	amount = consume_player_damage_amount(amount) if enemy_target else enemy_damage_amount(amount)
	var result := RULES.unit_damage(unit, amount)
	var before: int = int(result.health_before)
	var rect: Rect2 = host._unit_visual_rect(unit)
	var friendly := state.player_board.has(unit)
	unit.health = result.health_after
	var dead: bool = result.dead
	host._queue_juice_event({
		"kind": "unit_damage",
		"uid": int(unit.get("uid", -1)),
		"position": rect.position + rect.size * 0.5,
		"rect": rect,
		"amount": amount,
		"excess_damage": result.excess,
		"health_before": before,
		"max_health": int(unit.get("max_health", before)),
		"art": String(unit.get("art", "")),
		"friendly": friendly,
		"dead": dead,
	})
	if enemy_target and int(unit.health) <= 0:
		record_harvest(unit, amount, before, force_precise_harvest)
	if dead:
		host._queue_juice_event({
			"kind": "death",
			"uid": int(unit.get("uid", -1)),
			"position": rect.position + rect.size * 0.5,
			"friendly": friendly,
			"side": "player" if friendly else "enemy",
		})


func record_harvest(unit: Dictionary, amount: int, health_before: int, force_precise := false) -> void:
	var ingredient := String(unit.get("ingredient", ""))
	if ingredient.is_empty():
		return
	var tolerance: int = host._consume_tweak_int(&"gameplay.precise_cut_tolerance", 0)
	var kind := RULES.harvest_kind(amount, health_before, tolerance, force_precise)
	if kind == "precise":
		run.add_ingredient(ingredient)
		run.precise_kills += 1
		host.banner_text = host.t("battle.precise_harvest", {"ingredient": host._ingredient_name(ingredient).to_upper()})
		host.banner_color = TEAL
		var precise_rect: Rect2 = host._unit_visual_rect(unit)
		host._queue_juice_event({"kind": "precise_cut", "position": precise_rect.position + precise_rect.size * 0.5, "ingredient": ingredient})
		host._log(host.t("log.precise_harvest", {"ingredient": host._ingredient_name(ingredient)}))
	elif kind == "overkill":
		run.overkills += 1
		host.banner_text = host.t("battle.overkill_ruined")
		host.banner_color = CRIMSON
		var overkill_rect: Rect2 = host._unit_visual_rect(unit)
		host._queue_juice_event({"kind": "overkill", "position": overkill_rect.position + overkill_rect.size * 0.5, "ingredient": ingredient})
		host._log(host.t("log.overkill_ruined", {"unit": host.t(unit.name_key)}))


func trigger_mise_engine(played_definition: Dictionary) -> void:
	if not RULES.mise_engine_triggers(int(played_definition.get("cost", 9)), state.player_board):
		return
	var mana_before := state.player_mana
	state.player_mana = mini(state.player_max_mana, state.player_mana + 1)
	var mana_restored := state.player_mana - mana_before
	for unit in state.player_board:
		if String(unit.get("id", "")) == "mise_the_thousand_handed" and int(unit.get("health", 0)) > 0:
			host._queue_juice_event({
				"kind": "legendary_engine",
				"uid": int(unit.uid),
				"position": host._unit_visual_rect(unit).get_center(),
				"amount": mana_restored,
			})
			break
	draw_player_card()
	host._log(host.t("log.legendary_engine"))


func remove_dead_units() -> void:
	var living_player: Array[Dictionary] = []
	for unit in state.player_board:
		if unit.health > 0:
			living_player.append(unit)
	state.player_board = living_player
	var living_enemy: Array[Dictionary] = []
	for unit in state.enemy_board:
		if unit.health > 0:
			living_enemy.append(unit)
	state.enemy_board = living_enemy


# -------------------------------------------------------------------- heroes --

func damage_player(amount: int, enemy_source := false) -> void:
	if enemy_source:
		amount = enemy_damage_amount(amount)
	var result := RULES.hero_damage(state.player_health, state.player_armor, amount)
	if result.absorbed > 0:
		host._queue_juice_event({"kind": "armor_absorb", "side": "player", "amount": result.absorbed})
	if state.player_armor > 0 and result.armor == 0:
		host._queue_juice_event({"kind": "armor_break", "side": "player", "amount": state.player_armor})
	state.player_armor = result.armor
	state.player_health = result.health
	if result.dealt > 0:
		host._queue_juice_event({"kind": "hero_damage", "side": "player", "amount": result.dealt})


func damage_enemy_hero(amount: int) -> void:
	amount = consume_player_damage_amount(amount)
	var result := RULES.hero_damage(state.enemy_health, state.enemy_armor, amount)
	if result.absorbed > 0:
		host._queue_juice_event({"kind": "armor_absorb", "side": "enemy", "amount": result.absorbed})
	state.enemy_armor = result.armor
	var before := state.enemy_health
	state.enemy_health = result.health
	if state.enemy_health < before:
		host._queue_juice_event({"kind": "hero_damage", "side": "enemy", "amount": before - state.enemy_health})
	var enrage_threshold: float = host._consume_tweak_float(&"enemy.enrage_threshold", 0.5)
	if run.current_encounter_id == "banquet_tyrant" and not state.boss_enraged and state.enemy_health <= roundi(state.enemy_max_health * enrage_threshold):
		state.boss_enraged = true
		var enrage_bonus: int = host._consume_tweak_int(&"enemy.enrage_stat_bonus", 1)
		for unit in state.enemy_board:
			unit.attack += enrage_bonus
			unit.health += enrage_bonus
			unit.max_health += enrage_bonus
		host._queue_juice_event({"kind": "boss_enrage"})
		host._log(host.t("log.tyrant_enrage", {"value": enrage_bonus}))


func consume_player_damage_amount(amount: int) -> int:
	host._consume_tweak_float(&"player.outgoing_damage_multiplier", 1.0)
	host._consume_tweak_float(&"enemy.incoming_damage_multiplier", 1.0)
	return player_damage_amount(amount)


func player_damage_amount(amount: int) -> int:
	var multiplier: float = host._tweak_float(&"player.outgoing_damage_multiplier", 1.0) * host._tweak_float(&"enemy.incoming_damage_multiplier", 1.0)
	return RULES.scaled_damage(amount, multiplier)


func enemy_damage_amount(amount: int) -> int:
	return RULES.scaled_damage(amount, host._consume_tweak_float(&"enemy.outgoing_damage_multiplier", 1.0))


func gain_player_armor(base_amount: int) -> int:
	var result := RULES.gain_armor(state.player_armor, base_amount, host._consume_tweak_float(&"player.armor_gain_multiplier", 1.0))
	state.player_armor = result.armor
	if result.gained > 0:
		host._queue_juice_event({"kind": "armor", "side": "player", "amount": result.gained})
	return result.gained


func heal_player(base_amount: int) -> int:
	var requested := maxi(0, roundi(float(base_amount) * host._consume_tweak_float(&"player.healing_multiplier", 1.0)))
	var result := RULES.heal(state.player_health, state.player_max_health, requested)
	state.player_health = result.health
	if result.healed > 0:
		host._queue_juice_event({"kind": "heal", "side": "player", "amount": result.healed})
	return result.healed


# --------------------------------------------------------------------- draw --

func draw_player_card() -> bool:
	var step := RULES.draw_step(
		state.player_deck,
		state.player_hand,
		state.player_discard,
		host._consume_tweak_int(&"gameplay.max_hand_size", 8),
		state.fatigue,
		host._consume_tweak_int(&"gameplay.fatigue_base_damage", 1),
		state.player_health,
		host._shuffle_gameplay
	)
	state.fatigue = int(step.fatigue)
	match String(step.outcome):
		"burned":
			var burned: Dictionary = step.card
			host._log(host.t("log.card_burned", {"card": host.t(DB.card(burned.id).name_key)}))
			host._queue_juice_event({"kind": "burn", "card_id": String(burned.id), "position": host._target_battle_zone(&"player_deck").get_center()})
			return true
		"fatigue":
			damage_player(int(step.damage))
			host._log(host.t("log.fatigue", {"damage": int(step.damage)}))
			host._queue_juice_event({"kind": "fatigue", "side": "player", "amount": int(step.damage)})
			return state.player_health > 0
		"none":
			return true
	if bool(step.get("reshuffled", false)):
		host._log(host.t("log.reshuffle"))
		host._queue_juice_event({"kind": "shuffle", "position": host._target_battle_zone(&"player_deck").get_center()})
	var drawn: Dictionary = step.card
	var uid := int(drawn.get("uid", -1))
	if uid >= 0 and host.screen_name == "battle" and not host.debug_fast and not host.suppress_juice and host.juice != null:
		host.pending_draw_reveals[uid] = true
	host._queue_juice_event({"kind": "draw", "card_id": String(drawn.id), "uid": uid})
	return true
