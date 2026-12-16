class_name NaidanBattleFieldView
extends RefCounted

## Battle field components: the player's hand, both board rows and the player
## deck pile. Nodes are added straight onto the host's `screen_layer` (names,
## z-order and anchors are relied on by input handling and juice), and the
## node/anchor maps (`card_nodes_by_uid`, `unit_nodes_by_uid`,
## `visual_hand_positions`, `visual_unit_rects`) are written back to the host.

const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")
const JUICE_PROFILES := preload("res://scripts/card_battle_juice_profiles.gd")
const MAX_BOARD := 4
const TEAL := Color("#55C6A9")
const CRIMSON := Color("#D95757")
const EMBER := Color("#F3A33C")
const CREAM := Color("#F7E9C8")
const MUTED := Color("#BBAF9A")
const DECK_CARD_OVERSCAN_RECT := Rect2(23.8, 9.5, 73.4, 124.0)
const DECK_CRADLE_APERTURE_RECT := Rect2(37.5, 28.0, 54.5, 97.5)
const PLAYER_DECK_LAYER_OFFSET := Vector2(3.0, 4.0)

var host: Object


func _hand_signature() -> String:
	var cards: Array = []
	for runtime_card: Dictionary in host.player_hand:
		var definition: Dictionary = DB.card(String(runtime_card.get("id", "")))
		cards.append([int(runtime_card.get("uid", -1)), String(runtime_card.get("id", "")), int(runtime_card.get("servings", 0)), int(definition.get("cost", 0)) <= int(host.player_mana)])
	var reveals: Array = []
	for uid: Variant in host.pending_draw_reveals:
		reveals.append(int(uid))
	reveals.sort()
	return var_to_str([cards, reveals, bool(host._has_pending_spell()), String(host._tutorial_current_step().get("id", "")), String(host.motion_mode), String(host.active_layout_profile)])


func _restore_hand_refs() -> void:
	for child in host.screen_layer.get_children():
		if not child.has_meta("persist_name") or String(child.get_meta("persist_name")) != "hand":
			continue
		var uid := int(child.get_meta("card_uid", -1))
		if uid >= 0:
			host.card_nodes_by_uid[uid] = child
			host.visual_hand_positions[uid] = Rect2(child.position, child.size)



func render_hand(host_object: Object) -> void:
	host = host_object
	var signature := _hand_signature()
	var existing: Node = host._persistent_node("hand")
	if existing != null and String(existing.get_meta("signature", "")) == signature:
		_restore_hand_refs()
		host._reorder_persistent_group("hand")
		return
	if existing != null:
		host._free_persistent_group("hand")
	var hand_start_index: int = host.screen_layer.get_child_count()
	var hand_rects: Array[Rect2] = host._hand_layout_rects(host.player_hand.size())
	var tutorial_stabilizes_hand: bool = String(host._tutorial_current_step().get("id", "")) == "play_precise_chop"
	for index in range(host.player_hand.size()):
		var runtime_card: Dictionary = host.player_hand[index]
		var target_rect: Rect2 = hand_rects[index]
		var card_width := target_rect.size.x
		var card_height := target_rect.size.y
		var card_button: Button = host._card_button(runtime_card, index, card_width, card_height, not host._has_pending_spell())
		var normalized := 0.0 if host.player_hand.size() <= 1 else (float(index) / float(host.player_hand.size() - 1)) * 2.0 - 1.0
		var rest_rotation := normalized * (0.075 if host.player_hand.size() <= 7 else 0.045) if host.motion_mode == JUICE_PROFILES.MOTION_FULL else 0.0
		host._place(card_button, target_rect)
		card_button.z_index = index
		card_button.rotation = rest_rotation
		card_button.set_meta("juice_rest_rotation", rest_rotation)
		var uid := int(runtime_card.uid)
		host.card_nodes_by_uid[uid] = card_button
		host.visual_hand_positions[uid] = target_rect
		# Overlapped cards keep their name inside the strip that stays visible beside the next card.
		var visible_width := card_width
		if index + 1 < host.player_hand.size():
			var next_gap: float = (hand_rects[index + 1] as Rect2).position.x - target_rect.position.x
			if next_gap > 0.0 and next_gap < card_width:
				visible_width = next_gap
		card_button.set_meta("visible_strip", visible_width)
		host._apply_card_name_layout(card_button, true)
		if host.pending_draw_reveals.has(uid):
			host._add_draw_card_cover(card_button, card_width, 164.0)
			card_button.visible = false
			card_button.disabled = true
		elif not tutorial_stabilizes_hand:
			host._animate_reflow(card_button, host.prior_hand_positions.get(uid, Rect2()), target_rect, host._target_battle_zone(&"player_deck").get_center())
	host._tag_persistent_since("hand", signature, hand_start_index)



func _board_signature(board: Array[Dictionary], friendly: bool) -> String:
	var slots: Array = []
	for index in range(board.size()):
		var unit: Dictionary = board[index]
		var legal_target: bool = host._is_legal_unit_target(index, friendly)
		var selected: bool = friendly and host.pending_action.get("kind") == "attack" and int(host.pending_action.get("board_index", -1)) == index
		var prediction: String = host._prediction_kind(unit, friendly) if legal_target else ""
		slots.append([int(unit.get("uid", -1)), String(unit.get("id", "")), int(unit.get("attack", 0)), int(unit.get("health", 0)), int(unit.get("max_health", 0)), bool(unit.get("guard", false)), bool(unit.get("ready", false)), String(unit.get("art", "")), legal_target, selected, prediction])
	var slot_count: int = maxi(host._tweak_int(&"gameplay.max_board_slots", MAX_BOARD), board.size())
	return var_to_str([friendly, slot_count, slots, String(host.active_layout_profile), bool(host._tweak_bool(&"ui.show_damage_predictions", true))])


func _restore_board_refs(group: String) -> void:
	for child in host.screen_layer.get_children():
		if not child.has_meta("persist_name") or String(child.get_meta("persist_name")) != group:
			continue
		var uid := int(child.get_meta("unit_uid", -1))
		if uid >= 0:
			host.unit_nodes_by_uid[uid] = child
			host.visual_unit_rects[uid] = Rect2(child.position, child.size)



func render_board_row(host_object: Object, board: Array[Dictionary], friendly: bool) -> void:
	host = host_object
	var group := "board_friendly" if friendly else "board_enemy"
	var signature := _board_signature(board, friendly)
	var existing: Node = host._persistent_node(group)
	if existing != null and String(existing.get_meta("signature", "")) == signature:
		_restore_board_refs(group)
		host._reorder_persistent_group(group)
		return
	if existing != null:
		host._free_persistent_group(group)
	var board_start_index: int = host.screen_layer.get_child_count()
	var slot_count := maxi(host._tweak_int(&"gameplay.max_board_slots", MAX_BOARD), board.size())
	var slot_rects: Array[Rect2] = host._board_slot_rects(friendly, slot_count)
	for slot in range(slot_count):
		if slot < board.size():
			var unit: Dictionary = board[slot]
			var legal_target: bool = host._is_legal_unit_target(slot, friendly)
			var selected: bool = friendly and host.pending_action.get("kind") == "attack" and host.pending_action.get("board_index") == slot
			var accent: Color = TEAL if friendly else CRIMSON
			if legal_target:
				var prediction: String = host._prediction_kind(unit, friendly)
				accent = TEAL if prediction == "precise" else CRIMSON if prediction == "overkill" else EMBER
			if selected:
				accent = Color.WHITE
			var target_rect: Rect2 = slot_rects[slot]
			var button: Button = host._unit_button(unit, friendly, slot, accent, target_rect.size.x)
			host._place(button, target_rect)
			var uid := int(unit.get("uid", -1))
			if uid >= 0:
				host.unit_nodes_by_uid[uid] = button
				host.visual_unit_rects[uid] = target_rect
				host._animate_reflow(button, host.prior_unit_rects.get(uid, Rect2()), target_rect, host._target_battle_zone(&"opponent_station" if not friendly else "player_station").get_center())
	host._tag_persistent_since(group, signature, board_start_index)



func render_player_deck(host_object: Object) -> void:
	host = host_object
	var signature := var_to_str([int(host.player_deck.size()), String(host.active_layout_profile)])
	var existing: Node = host._persistent_node("deck")
	if existing != null and String(existing.get_meta("signature", "")) == signature:
		host._reorder_persistent_group("deck")
		return
	if existing != null:
		host._free_persistent_group("deck")
	var deck_start_index: int = host.screen_layer.get_child_count()
	var deck_rect: Rect2 = host._target_battle_zone(&"player_deck")
	var display := Control.new()
	display.name = "PlayerDeckDisplay"
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.set_meta("deck_count", host.player_deck.size())
	var card_rect := Rect2(deck_rect.position + DECK_CARD_OVERSCAN_RECT.position, DECK_CARD_OVERSCAN_RECT.size)
	display.set_meta("deck_stack_rect", card_rect)
	host._place(display, Rect2(0, 0, 1280, 720))
	host._heading(display, host.t("battle.your_deck"), 12, CREAM, Rect2(deck_rect.position + Vector2(0, -22), Vector2(deck_rect.size.x, 20)), HORIZONTAL_ALIGNMENT_CENTER)
	if host.player_deck.is_empty():
		var empty_label: Label = host._label(host.t("battle.empty_deck"), 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		empty_label.name = "EmptyDeckSlot"
		host._place_on(display, empty_label, Rect2(deck_rect.position + DECK_CRADLE_APERTURE_RECT.position, DECK_CRADLE_APERTURE_RECT.size))
	else:
		var visible_layers := mini(4, host.player_deck.size())
		for layer in range(visible_layers - 1, 0, -1):
			var card_back: TextureRect = host._texture(DB.art("juice_card_back"), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
			card_back.name = "DeckCardBack%d" % layer
			card_back.modulate = Color(0.78, 0.72, 0.72, 1.0) if layer > 0 else Color.WHITE
			var layer_rect := Rect2(card_rect.position + PLAYER_DECK_LAYER_OFFSET * layer, card_rect.size)
			host._place_on(display, card_back, layer_rect)
	var cradle: TextureRect = host._texture(DB.art("hud_deck_cradle"))
	cradle.name = "PlayerDeckCradle"
	host._place_on(display, cradle, deck_rect)
	if not host.player_deck.is_empty():
		host._place_deck_face_cover(display, deck_rect.position, "Deck")

	var count_badge := Panel.new()
	count_badge.name = "DeckCountBadge"
	count_badge.add_theme_stylebox_override("panel", host._style(Color("#F2100A18"), TEAL if not host.player_deck.is_empty() else MUTED, 2, 18))
	var count_rect := Rect2(deck_rect.position + Vector2(48, 116), Vector2(34, 26))
	host._place_on(display, count_badge, count_rect)
	host._place_on(display, host._display_label(str(host.player_deck.size()), L10N.NUMBER_FONT_RESOURCE, 18, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 2), count_rect)
	host._tag_persistent_since("deck", signature, deck_start_index)

