extends SceneTree

## Node-reuse regression: backdrop nodes (background, shade, candle glows,
## drifting title art) survive repeated renders of the same screen as the
## same instances, while gameplay nodes are rebuilt; switching screens frees
## the previous screen's backdrop.

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("[SCREEN_REUSE_FAIL] " + message)


func _persistent_children(game: Node, node_name: String) -> Array:
	var out: Array = []
	for child in game.screen_layer.get_children():
		if String(child.get_meta("persist_name", "")) == node_name and is_instance_valid(child):
			out.append(child)
	return out


func _by_persist_name(game: Node, node_name: String) -> Node:
	for child in game.screen_layer.get_children():
		if String(child.get_meta("persist_name", "")) == node_name:
			return child
	return null


func _child_ids(nodes: Array) -> Array:
	var ids: Array = []
	for node in nodes:
		ids.append(node.get_instance_id())
	return ids


func _run() -> void:
	var packed_scene := load("res://scenes/card_game.tscn") as PackedScene
	if packed_scene == null:
		push_error("[SCREEN_REUSE_FAIL] card game scene did not load")
		quit(1)
		return
	var game := packed_scene.instantiate()
	root.add_child(game)
	await process_frame
	game.debug_fast = true
	game.sound_muted = true
	# Screen components are scene-instanced child nodes of the game.
	var view_names := ["KitchenView", "BattleHud", "BattleFieldView", "OverlayView", "ScreensView", "TitleView"]
	var mounted := 0
	for view_name: String in view_names:
		var view_node: Node = game.get_node_or_null(view_name)
		if view_node != null and view_node is Node and view_node.get_parent() == game:
			mounted += 1
	_expect(mounted == view_names.size(), "all six screen components are mounted as scene child nodes of the game")
	_expect(game.get_node_or_null("BattleHud") == game._battle_hud, "the battle HUD comes from its .tscn scene instance")

	# --- title screen: repeated renders reuse the backdrop and its lights ---
	var title_background: Node = _by_persist_name(game, "background")
	_expect(title_background != null, "title screen creates a persistent background")
	_expect(_by_persist_name(game, "shade") != null, "title screen creates a persistent shade")
	var title_lights: Array = _persistent_children(game, "lights")
	_expect(title_lights.size() >= 1, "title screen creates persistent light pools")
	var title_light_ids := _child_ids(title_lights)
	var title_children_before: int = game.screen_layer.get_child_count()
	game._render_title()
	await process_frame
	_expect(_by_persist_name(game, "background") == title_background and is_instance_valid(title_background), "title background instance is reused on re-render")
	_expect(_child_ids(_persistent_children(game, "lights")) == title_light_ids, "title light nodes are reused on re-render")
	_expect(_persistent_children(game, "background").size() == 1, "re-render does not duplicate the background")
	_expect(_persistent_children(game, "shade").size() == 1, "re-render does not duplicate the shade")
	_expect(bool(title_background.get_meta("drift_started", false)), "title drift tween is started once")

	# --- battle: backdrop reused, gameplay nodes rebuilt ---
	game.start_new_run(4242)
	await process_frame
	await process_frame
	var battle_background: Node = _by_persist_name(game, "background")
	var battle_shade: Node = _by_persist_name(game, "shade")
	var battle_lights: Array = _persistent_children(game, "lights")
	_expect(battle_background != null and battle_background != title_background, "entering battle creates its own backdrop")
	_expect(not is_instance_valid(title_background), "leaving title frees the title backdrop")
	_expect(battle_lights.size() == 4, "battle creates four candle glows")
	var battle_light_ids := _child_ids(battle_lights)
	var end_turn_before: Node = game.screen_layer.find_child("EndTurnButton", true, false)
	var children_before: int = game.screen_layer.get_child_count()
	_expect(end_turn_before != null, "battle control bar exists")

	var enemy_station_before: Node = game.screen_layer.find_child("EnemyHeroStation", true, false)
	game._render_battle()
	await process_frame
	_expect(game.screen_layer.find_child("EnemyHeroStation", true, false) == enemy_station_before and is_instance_valid(enemy_station_before), "HUD hero station is kept when the top-status state is unchanged")
	_expect(game.enemy_hero_button == enemy_station_before and game.player_hero_control != null, "host hero references are restored after a skipped HUD rebuild")
	_expect(_by_persist_name(game, "background") == battle_background and is_instance_valid(battle_background), "battle background instance is reused on re-render")
	_expect(_by_persist_name(game, "shade") == battle_shade, "battle shade instance is reused on re-render")
	_expect(_child_ids(_persistent_children(game, "lights")) == battle_light_ids, "battle candle glows are reused on re-render")
	var end_turn_after: Node = game.screen_layer.find_child("EndTurnButton", true, false)
	_expect(end_turn_after != null and end_turn_after == end_turn_before, "unchanged control bar nodes are reused on re-render")
	_expect(game.screen_layer.get_child_count() <= children_before + 1, "re-render does not accumulate backdrop nodes")

	# --- HUD incremental update: a state change rebuilds the HUD, then it is reused again ---
	game._damage_enemy_hero(3)
	game._render_battle()
	await process_frame
	var enemy_station_after: Node = game.screen_layer.find_child("EnemyHeroStation", true, false)
	_expect(enemy_station_after != null and enemy_station_after != enemy_station_before, "a top-status state change rebuilds the HUD")
	_expect(not is_instance_valid(enemy_station_before), "the replaced HUD nodes are freed")
	_expect(_persistent_children(game, "hud").size() >= 3, "HUD nodes are tagged persistent for their screen")
	game._render_battle()
	await process_frame
	_expect(game.screen_layer.find_child("EnemyHeroStation", true, false) == enemy_station_after, "a second unchanged render reuses the rebuilt HUD")

	# --- hand / board / controls incremental update ---
	game._render_battle()
	await process_frame
	var hand_uid: int = int(game.player_hand[0].uid)
	var unit_uid: int = int(game.enemy_board[0].uid)
	var hand_node_before: Node = game.card_nodes_by_uid.get(hand_uid)
	var unit_node_before: Node = game.unit_nodes_by_uid.get(unit_uid)
	var controls_before: Node = game.screen_layer.find_child("EndTurnButton", true, false)
	_expect(hand_node_before != null and unit_node_before != null and controls_before != null, "hand, unit and control nodes exist before the reuse checks")
	game._render_battle()
	await process_frame
	_expect(game.card_nodes_by_uid.get(hand_uid) == hand_node_before and is_instance_valid(hand_node_before), "hand card node is reused when the hand is unchanged")
	_expect(game.unit_nodes_by_uid.get(unit_uid) == unit_node_before and is_instance_valid(unit_node_before), "board unit node is reused when its state is unchanged")
	_expect(game.screen_layer.find_child("EndTurnButton", true, false) == controls_before and is_instance_valid(controls_before), "control bar is reused when its state is unchanged")
	_expect(game.visual_hand_positions.has(hand_uid) and game.visual_unit_rects.has(unit_uid), "visual maps are restored for reused hand and board nodes")

	game.player_mana = 0
	game._render_battle()
	await process_frame
	_expect(game.card_nodes_by_uid.get(hand_uid) != hand_node_before, "a mana change rebuilds the hand (affordability frames)")
	_expect(not is_instance_valid(hand_node_before), "old hand nodes are freed after a rebuild")
	_expect(game.screen_layer.find_child("EndTurnButton", true, false) != controls_before, "a mana change rebuilds the control bar")
	_expect(game.unit_nodes_by_uid.get(unit_uid) == unit_node_before, "the board stays reused while units are unchanged")

	game.enemy_board[0].health -= 1
	game._render_battle()
	await process_frame
	_expect(game.unit_nodes_by_uid.get(unit_uid) != unit_node_before and not is_instance_valid(unit_node_before), "a unit stat change rebuilds the board row")

	# --- kitchen: its own backdrop, reused on reward/cook re-renders ---
	game._enter_kitchen()
	await process_frame
	var kitchen_background: Node = _by_persist_name(game, "background")
	_expect(kitchen_background != null and kitchen_background != battle_background, "kitchen creates its own backdrop")
	_expect(not is_instance_valid(battle_background), "leaving battle frees the battle backdrop")
	_expect(_persistent_children(game, "lights").is_empty(), "battle candle glows do not leak into the kitchen")
	game._render_kitchen()
	await process_frame
	_expect(_by_persist_name(game, "background") == kitchen_background and is_instance_valid(kitchen_background), "kitchen background is reused on re-render")
	_expect(_persistent_children(game, "background").size() == 1 and _persistent_children(game, "shade").size() == 1, "kitchen keeps exactly one background and shade")

	game.screen_layer.modulate.a = 1.0
	game.queue_free()
	await process_frame
	print("[SCREEN_REUSE] %d checks" % checks)
	if failures.is_empty():
		print("[SCREEN_REUSE_PASS] backdrop, shade, candle glows and title particles are reused across renders and freed on screen change")
		quit(0)
	else:
		print("[SCREEN_REUSE_FAIL] %d of %d checks failed" % [failures.size(), checks])
		quit(1)
