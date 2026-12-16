class_name NaidanBattleHud
extends Node

## Battle top HUD component: opponent hand/deck, both hero stations, the turn
## banner, the mana racks and the passive medallion. Builds nodes directly on
## the host's `screen_layer` (node names and parenting are what battle_layout
## tests and juice anchors rely on) and writes the hero anchors back to the
## host is no longer used here; state and actions go through the binding. the host passed to
## `render_top_status()`.

const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")
const TAVERN := preload("res://scripts/tavern_ui.gd")
const MAX_HAND := 8
const COPPER := Color("#C36D32")
const EMBER := Color("#F3A33C")
const CREAM := Color("#F7E9C8")
const TEAL := Color("#55C6A9")
const CRIMSON := Color("#D95757")
const MUTED := Color("#BBAF9A")
const MANA_BLUE := Color("#4AD9FF")
const HUD_DETAIL_BG := Color(0.02, 0.01, 0.03, 0.86)
const DECK_CARD_OVERSCAN_RECT := Rect2(23.8, 9.5, 73.4, 124.0)
const OPPONENT_HAND_CARD_SIZE := Vector2(44.0, 66.0)
const OPPONENT_HAND_ARC_RISE := 5.0
const HERO_PORTRAIT_RECT := Rect2(86, 24, 84, 68)
const HERO_NEUTRAL_COVER_LEFT_RECT := Rect2(56, 67, 45, 50)
const HERO_NEUTRAL_COVER_RIGHT_RECT := Rect2(156, 67, 45, 50)
const PASSIVE_PORTRAIT_BACKDROP_RECT := Rect2(16, 15, 38, 40)
const GOLD := Color("#FFD36A")
const HISTORY_PLAYER_DAMAGE_TEXT := Color("#FF3B30")
const PANTRY_INGREDIENT_ICON_SIZE := 34.0
const PANTRY_EMBER_ICON_SIZE := 38.0
const PANTRY_EMBER_ICON_OFFSET := Vector2(-2, -2)
const HISTORY_TICKET_WIDTH_SCALE := 1.75
const HISTORY_TICKET_TEXT_NUMBER_GAP := 0.0

var binding: Object
var kit: Object


## Signature of everything the top HUD draws. When it matches the previous
## render, the HUD nodes are kept as-is (incremental update); any difference
## frees the old HUD nodes and rebuilds them.
func _top_status_signature() -> String:
	var parts: Array = [
		String(binding.current_encounter_id), String(binding.enemy_name), String(binding.enemy_subtitle), String(binding.enemy_passive),
		int(binding.enemy_health), int(binding.enemy_max_health), int(binding.enemy_armor), int(binding.enemy_mana), int(binding.enemy_max_mana),
		int(binding.player_health), int(binding.player_max_health), int(binding.player_armor),
		String(binding.banner_text), str(binding.banner_color),
		int(binding.enemy_hand.size()), int(binding.enemy_deck.size()),
		str(binding.active_layout_profile), str(binding.pending_action),
		str(binding.first_guard_index(binding.enemy_board)),
	]
	return var_to_str(parts)


func _free_hud_nodes() -> void:
	for child in binding.screen_layer.get_children():
		if child.has_meta("persist_name") and String(child.get_meta("persist_name")) == "hud":
			binding.screen_layer.remove_child(child)
			child.queue_free()


func render_top_status(host_object: Object) -> void:
	binding = host_object
	var signature := _top_status_signature()
	var existing: Node = binding.persistent_node("hud")
	if existing != null and String(existing.get_meta("hud_signature", "")) == signature:
		# Nothing the HUD shows has changed: keep the existing nodes and only
		# restore the host references that _clear_ui() resets.
		binding.enemy_hero_button = binding.screen_layer.find_child("EnemyHeroStation", true, false)
		binding.player_hero_control = binding.screen_layer.find_child("PlayerStatusPanel", true, false)
		return
	if existing != null:
		_free_hud_nodes()
	var hud_start_index: int = binding.screen_layer.get_child_count()
	_render_opponent_hand()

	var opponent_station_rect: Rect2 = binding.target_battle_zone(&"opponent_station")
	var hero_legal: bool = not binding.pending_action.is_empty() and binding.first_guard_index(binding.enemy_board) < 0 and (binding.pending_action.get("kind") == "attack" or binding.pending_action.get("effect") == "target_enemy_damage")
	var enemy_station: Button = kit._button("", binding.on_enemy_hero_pressed, EMBER if hero_legal else CRIMSON)
	enemy_station.name = "EnemyHeroStation"
	enemy_station.clip_contents = true
	enemy_station.z_index = 6
	enemy_station.set_meta("juice_kind", "hero")
	enemy_station.set_meta("hero_side", "enemy")
	enemy_station.set_meta("legal_target", hero_legal)
	kit._make_button_chromeless(enemy_station)
	kit._place(enemy_station, opponent_station_rect)
	_add_hero_station_contents(enemy_station, DB.art(DB.encounter(binding.current_encounter_id).portrait), binding.enemy_name, binding.enemy_health, binding.enemy_max_health, binding.enemy_armor, CRIMSON, true)
	binding.enemy_hero_button = enemy_station
	binding.enemy_hero_anchor = binding.control_rect_in_layer(enemy_station, binding.screen_layer).get_center()

	var passive_rect: Rect2 = binding.target_battle_zone(&"passive")
	var passive_button: Button = kit._button("", binding.noop, COPPER)
	passive_button.name = "EnemyPassiveButton"
	passive_button.tooltip_text = binding.t("battle.enemy_skill", {"skill": binding.enemy_passive})
	passive_button.set_meta("cursor_mode", "inspect")
	kit._make_button_chromeless(passive_button)
	kit._place(passive_button, passive_rect)
	binding.place_portrait_backdrop(passive_button, PASSIVE_PORTRAIT_BACKDROP_RECT, "PassivePortraitBackdrop")
	kit._place_on(passive_button, kit._texture(DB.art("hud_passive_medallion_frame")), Rect2(Vector2.ZERO, passive_rect.size))
	kit._place_on(passive_button, kit._texture(DB.art("juice_encounter_seal")), Rect2(18, 17, 34, 34))

	var turn_rect: Rect2 = binding.target_battle_zone(&"banner")
	var turn_marker := Control.new()
	turn_marker.name = "TurnMarker"
	turn_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_marker.z_index = 14
	kit._place(turn_marker, turn_rect)
	kit._place_on(turn_marker, kit._texture(DB.art("hud_turn_marker")), Rect2(Vector2.ZERO, turn_rect.size))
	var turn_plate: Panel = kit._hud_readability_plate_on(turn_marker, Rect2(29, 2, turn_rect.size.x - 58, 28), binding.banner_color, "TurnBannerPlate", 9)
	var banner_mana: Dictionary = binding.banner_mana_context()
	if banner_mana.is_empty():
		kit._set_font(kit._place_hud_label_on(turn_plate, binding.banner_text, 13, 10, binding.banner_color, Rect2(4, 2, turn_plate.size.x - 8, turn_plate.size.y - 4), "TurnBannerLabel", HORIZONTAL_ALIGNMENT_CENTER, 2), L10N.HEADING_FONT_RESOURCE)
	else:
		binding.place_mana_readout_on(turn_plate, String(banner_mana.get("value", "")), 12, binding.banner_color, 16.0, binding.banner_text, Rect2(4, 2, turn_plate.size.x - 8, turn_plate.size.y - 4), "TurnBannerManaReadout")

	var player_station_rect: Rect2 = binding.target_battle_zone(&"player_station")
	var player_status_panel := Control.new()
	player_status_panel.name = "PlayerStatusPanel"
	player_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_status_panel.clip_contents = true
	player_status_panel.z_index = 12
	kit._place(player_status_panel, player_station_rect)
	_add_hero_station_contents(player_status_panel, DB.art("chef_sama"), binding.t("player.chef_sama"), binding.player_health, binding.player_max_health, binding.player_armor, TEAL, false)
	binding.player_hero_control = player_status_panel
	binding.player_hero_anchor = binding.control_rect_in_layer(player_status_panel, binding.screen_layer).get_center()

	var opponent_mana_rect: Rect2 = binding.target_battle_zone(&"opponent_mana")
	var enemy_mana_pool := Control.new()
	enemy_mana_pool.name = "EnemyManaPool"
	enemy_mana_pool.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_mana_pool.clip_contents = true
	kit._place(enemy_mana_pool, opponent_mana_rect)
	var enemy_mana_rack: TextureRect = kit._texture(DB.art("hud_mana_rack_frame"))
	enemy_mana_rack.name = "EnemyManaRackFrame"
	kit._place_on(enemy_mana_pool, enemy_mana_rack, Rect2(Vector2.ZERO, opponent_mana_rect.size))
	var enemy_mana_crystal: TextureRect = kit._texture(DB.art("juice_mana_burner"))
	enemy_mana_crystal.name = "EnemyManaCrystal"
	kit._place_on(enemy_mana_pool, enemy_mana_crystal, Rect2(14, 19, 34, 34))
	var enemy_mana_readout: Panel = kit._hud_readability_plate_on(enemy_mana_pool, Rect2(28, 25, 106, 30), CRIMSON, "EnemyManaReadoutPlate", 9)
	enemy_mana_readout.add_theme_stylebox_override("panel", kit._style(Color(HUD_DETAIL_BG, 1.0), Color(CRIMSON, 0.58), 1, 9))
	kit._set_font(kit._place_hud_label_on(enemy_mana_readout, binding.t("battle.enemy_mana", {"current": binding.enemy_mana, "maximum": binding.enemy_max_mana}), 15, 9, CREAM, Rect2(0, 3, enemy_mana_readout.size.x, 24), "EnemyManaValue", HORIZONTAL_ALIGNMENT_CENTER, 2), L10N.NUMBER_FONT_RESOURCE)
	var enemy_pip_count := maxi(1, binding.enemy_max_mana)
	var enemy_pip_diameter := 8.0
	var enemy_pip_width := enemy_pip_count * enemy_pip_diameter + maxi(0, enemy_pip_count - 1) * 4.0
	var enemy_pip_y := enemy_mana_readout.position.y + enemy_mana_readout.size.y + 4.0
	binding.render_resource_pips_on(enemy_mana_pool, Vector2((opponent_mana_rect.size.x - enemy_pip_width) * 0.5, enemy_pip_y), binding.enemy_mana, enemy_pip_count, CRIMSON, enemy_pip_diameter)
	_render_opponent_deck()
	for node_index in range(hud_start_index, binding.screen_layer.get_child_count()):
		var hud_node: Node = binding.screen_layer.get_child(node_index)
		binding.tag_persistent(hud_node, "hud")
		hud_node.set_meta("hud_signature", signature)


func _render_opponent_deck() -> void:
	var deck_rect: Rect2 = binding.target_battle_zone(&"opponent_deck")
	var display := Control.new()
	display.name = "EnemyDeckDisplay"
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.set_meta("deck_count", binding.enemy_deck.size())
	display.set_meta("deck_stack_rect", Rect2(deck_rect.position + DECK_CARD_OVERSCAN_RECT.position, DECK_CARD_OVERSCAN_RECT.size))
	kit._place(display, deck_rect)
	var cradle: TextureRect = kit._texture(DB.art("hud_deck_cradle"))
	cradle.name = "EnemyDeckCradle"
	kit._place_on(display, cradle, Rect2(Vector2.ZERO, deck_rect.size))
	if not binding.enemy_deck.is_empty():
		binding.place_deck_face_cover(display, Vector2.ZERO, "EnemyDeck")
	kit._place_on(display, kit._set_font(kit._display_label(str(binding.enemy_deck.size()), L10N.NUMBER_FONT_RESOURCE, 13, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 2), L10N.NUMBER_FONT_RESOURCE), Rect2(49, 92, 32, 20))


func _add_hero_station_contents(parent: Control, portrait_texture: Texture2D, display_name: String, health: int, maximum_health: int, armor: int, accent: Color, portrait_button := false) -> void:
	var hero_frame: TextureRect = kit._texture(DB.art("hud_hero_station_frame"))
	hero_frame.name = "HeroStationFrame"
	kit._place_on(parent, hero_frame, Rect2(Vector2.ZERO, parent.size))
	binding.place_hero_portrait_backdrop(parent)
	binding.place_hero_neutral_covers(parent)
	var portrait: TextureRect = kit._texture(portrait_texture, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	portrait.name = "HeroPortrait"
	kit._place_on(parent, portrait, HERO_PORTRAIT_RECT)
	# The black shield inlays carry the stat glyph of the plate beneath them (Health left, Armor right).
	for inlay: Array in [[HERO_NEUTRAL_COVER_LEFT_RECT, "icon_shield", "HeroHealthGlyph"], [HERO_NEUTRAL_COVER_RIGHT_RECT, "juice_armor_pan", "HeroArmorGlyph"]]:
		var inlay_rect: Rect2 = inlay[0]
		var glyph: TextureRect = kit._texture(DB.art(inlay[1]))
		glyph.name = inlay[2]
		kit._place_on(parent, glyph, Rect2(inlay_rect.position.x + inlay_rect.size.x * 0.5 - 12.0, inlay_rect.position.y + 1.0, 24, 24))

	var name_plate: Panel = kit._hud_readability_plate_on(parent, Rect2(40, 0, 176, 24), accent, "HeroNamePlate", 9)
	kit._set_font(kit._place_hud_label_on(name_plate, display_name, 14, 10, CREAM, Rect2(7, 1, 162, 22), "HeroNameLabel", HORIZONTAL_ALIGNMENT_CENTER, 2), L10N.NAME_FONT_RESOURCE)

	var health_plate: Panel = kit._hud_readability_plate_on(parent, Rect2(8, 92, 112, 28), accent, "HeroHealthPlate", 10)
	kit._set_font(kit._place_hud_label_on(health_plate, binding.t("battle.health", {"current": health, "maximum": maximum_health}), 15, 10, accent.lightened(0.14), Rect2(6, 2, 100, 24), "HeroHealthLabel", HORIZONTAL_ALIGNMENT_CENTER, 2), L10N.NUMBER_FONT_RESOURCE)

	var armor_plate: Panel = kit._hud_readability_plate_on(parent, Rect2(136, 92, 112, 28), MUTED, "HeroArmorPlate", 10)
	kit._set_font(kit._place_hud_label_on(armor_plate, binding.t("battle.armor", {"armor": armor}), 14, 9, CREAM, Rect2(6, 2, 100, 24), "HeroArmorLabel", HORIZONTAL_ALIGNMENT_CENTER, 2), L10N.NUMBER_FONT_RESOURCE)
	if portrait_button:
		parent.tooltip_text = "%s · %s · %s" % [display_name, binding.t("battle.health", {"current": health, "maximum": maximum_health}), binding.t("battle.armor", {"armor": armor})]


func _render_opponent_hand() -> void:
	if binding.enemy_hand.is_empty():
		return
	var hand_rect: Rect2 = binding.target_battle_zone(&"opponent_hand")
	var hand_display := Control.new()
	hand_display.name = "OpponentHandDisplay"
	hand_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_display.z_index = 5
	hand_display.set_meta("hand_count", binding.enemy_hand.size())
	hand_display.set_meta("concealed", true)
	kit._place(hand_display, hand_rect)
	var visible_cards := mini(binding.enemy_hand.size(), MAX_HAND)
	var card_width := OPPONENT_HAND_CARD_SIZE.x
	var card_height := OPPONENT_HAND_CARD_SIZE.y
	var overlap := 24.0
	var total_width := card_width + maxf(0.0, visible_cards - 1) * overlap if visible_cards > 0 else 0.0
	var start_x := (hand_rect.size.x - total_width) * 0.5
	for index in range(visible_cards):
		var normalized := 0.0 if visible_cards <= 1 else (float(index) / float(visible_cards - 1)) * 2.0 - 1.0
		var card_back: TextureRect = kit._texture(DB.art("juice_card_back"), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		card_back.name = "ConcealedCardBack%d" % index
		card_back.set_meta("concealed", true)
		card_back.rotation = normalized * 0.12
		card_back.pivot_offset = Vector2(card_width * 0.5, card_height)
		card_back.z_index = index
		var card_y := -card_height * 0.5 - absf(normalized) * OPPONENT_HAND_ARC_RISE
		kit._place_on(hand_display, card_back, Rect2(start_x + index * overlap, card_y, card_width, card_height))
	kit._place_on(hand_display, kit._label(str(binding.enemy_hand.size()), 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(hand_rect.size.x * 0.5 - 18, hand_rect.size.y - 18, 36, 16))


## Battle control bar: player mana pool, hero power, end turn, pantry tray and
## the service history rail. Node names (EndTurnButton, HeroPowerButton,
## ServiceHistoryButton, BattlePantryPanel) are relied on by layout tests.
func _controls_signature() -> String:
	return var_to_str([
		String(binding.active_layout_profile), int(binding.player_mana), int(binding.player_max_mana), bool(binding.hero_power_used),
		bool(binding.can_take_player_action()), bool(binding.has_pending_spell()), bool(binding.has_remaining_player_action()),
		int(binding.tweak_int(&"player.hero_power_cost", 2)), int(binding.tweak_int(&"player.hero_power_armor", 2)),
		str(binding.pantry), int(binding.player_deck.size()), int(binding.player_discard.size()),
		str(binding.history_events), String(binding.motion_mode), bool(binding.tweak_bool(&"ui.show_damage_predictions", true)),
		str(binding.pending_action),
	])



func render_controls(host_object: Object) -> void:
	binding = host_object
	var signature := _controls_signature()
	var existing: Node = binding.persistent_node("controls")
	if existing != null and String(existing.get_meta("signature", "")) == signature:
		binding.reorder_persistent_group("controls")
		return
	if existing != null:
		binding.free_persistent_group("controls")
	var controls_start_index: int = binding.screen_layer.get_child_count()
	var power_cost: int = binding.tweak_int(&"player.hero_power_cost", 2)
	var power_armor: int = maxi(0, roundi(binding.tweak_int(&"player.hero_power_armor", 2) * kit.tweak_float(&"player.armor_gain_multiplier", 1.0)))
	binding.render_player_mana_pool()
	var hero_power_rect: Rect2 = binding.target_battle_zone(&"hero_power")
	var hero_power_button: Button = binding.hero_power_button(power_cost, power_armor, binding.hero_power_used or binding.player_mana < power_cost or not binding.can_take_player_action() or binding.has_pending_spell(), hero_power_rect.size.x)
	hero_power_button.clip_text = true
	kit._place(hero_power_button, hero_power_rect)
	hero_power_button.z_index = 13
	var end_turn_button: Button = kit._button(binding.t("battle.end_turn"), binding.end_player_turn, EMBER, not binding.can_take_player_action())
	kit._make_button_chromeless(end_turn_button)
	end_turn_button.clip_text = true
	end_turn_button.add_theme_font_size_override("font_size", 1)
	end_turn_button.add_theme_color_override("font_color", Color.TRANSPARENT)
	kit._place(end_turn_button, binding.target_battle_zone(&"turn_control"))
	end_turn_button.name = "EndTurnButton"
	var turn_frame: TextureRect = kit._texture(DB.art("hud_end_turn_frame"), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	turn_frame.name = "EndTurnFrame"
	turn_frame.modulate = Color.WHITE if not end_turn_button.disabled else Color(0.48, 0.44, 0.42, 0.82)
	kit._place_on(end_turn_button, turn_frame, Rect2(Vector2.ZERO, end_turn_button.size))
	var turn_color: Color = GOLD if not end_turn_button.disabled and not binding.has_remaining_player_action() else CREAM if not end_turn_button.disabled else MUTED
	kit._set_font(kit._place_hud_label_on(end_turn_button, binding.t("battle.end_turn"), 15, 10, turn_color, Rect2(19, 34, end_turn_button.size.x - 38, 30), "EndTurnVisibleLabel", HORIZONTAL_ALIGNMENT_CENTER, 2), L10N.HEADING_FONT_RESOURCE)
	end_turn_button.set_meta("end_turn_recommended", not end_turn_button.disabled and not binding.has_remaining_player_action())
	var recommend_end_turn: bool = not end_turn_button.disabled and not binding.has_remaining_player_action()
	if recommend_end_turn:
		binding.apply_end_turn_glow(end_turn_button)

	var pantry_rect: Rect2 = binding.target_battle_zone(&"pantry")
	var pantry_panel: Control = Control.new()
	pantry_panel.name = "BattlePantryPanel"
	pantry_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kit._place(pantry_panel, pantry_rect)
	kit._place_on(pantry_panel, kit._texture(DB.art("hud_pantry_tray_frame")), Rect2(Vector2.ZERO, pantry_rect.size))
	kit._set_font(kit._place_hud_label_on(pantry_panel, binding.t("kitchen.pantry"), 13, 10, CREAM, Rect2(24, 23, pantry_rect.size.x - 48, 22), "PantryTitle", HORIZONTAL_ALIGNMENT_CENTER, 2), L10N.HEADING_FONT_RESOURCE)
	binding.pantry_ingredient_anchors.clear()
	var battle_ingredients := ["fungus", "herb", "meat", "ember"]
	for ingredient_index in range(battle_ingredients.size()):
		var ingredient_id: String = battle_ingredients[ingredient_index]
		var well_center := Vector2(41.0 + ingredient_index * 37.0, 77.0)
		var ingredient_icon: TextureRect = kit._texture(DB.art("ingredient_" + ingredient_id))
		ingredient_icon.name = "PantryIngredient_%s" % ingredient_id
		ingredient_icon.set_meta("ingredient", ingredient_id)
		var ingredient_icon_extent: float = PANTRY_EMBER_ICON_SIZE if ingredient_id == "ember" else PANTRY_INGREDIENT_ICON_SIZE
		var ingredient_icon_size: Vector2 = Vector2.ONE * ingredient_icon_extent
		var ingredient_icon_offset: Vector2 = PANTRY_EMBER_ICON_OFFSET if ingredient_id == "ember" else Vector2.ZERO
		kit._place_on(pantry_panel, ingredient_icon, Rect2(well_center - ingredient_icon_size * 0.5 + ingredient_icon_offset, ingredient_icon_size))
		kit._set_font(kit._place_hud_label_on(pantry_panel, str(int(binding.pantry[ingredient_id])), 12, 8, CREAM, Rect2(well_center + Vector2(6, 7), Vector2(23, 18)), "PantryIngredientCount_%s" % ingredient_id, HORIZONTAL_ALIGNMENT_CENTER, 1), L10N.NUMBER_FONT_RESOURCE)
		binding.pantry_ingredient_anchors[ingredient_id] = pantry_rect.position + well_center
	kit._place_hud_label_on(pantry_panel, binding.t("battle.deck_discard", {"deck": binding.player_deck.size(), "discard": binding.player_discard.size()}), 9, 8, TEAL, Rect2(20, 113, pantry_rect.size.x - 40, 18), "PantryDeckDiscardLabel", HORIZONTAL_ALIGNMENT_CENTER, 1)
	binding.pantry_anchor = pantry_rect.position + Vector2(96, 77)

	var history_rect: Rect2 = binding.target_battle_zone(&"history_rail")
	var history_button: Button = kit._button("%s  ·  %d" % [binding.t("history.heading"), binding.history_events.size()], binding.open_service_history, COPPER)
	history_button.name = "ServiceHistoryButton"
	history_button.tooltip_text = binding.t("history.open_tooltip")
	kit._make_button_chromeless(history_button)
	history_button.text = ""
	history_button.add_theme_color_override("font_color", Color.TRANSPARENT)
	kit._place(history_button, history_rect)
	var ticket_width: float = (history_rect.size.x - 9) * HISTORY_TICKET_WIDTH_SCALE
	kit._set_font(kit._place_hud_label_on(history_button, str(binding.history_events.size()), 13, 8, CREAM, Rect2(4.5 + (ticket_width - 34) * 0.5, 0, 34, 20), "ServiceHistoryCount", HORIZONTAL_ALIGNMENT_CENTER, 2), L10N.NUMBER_FONT_RESOURCE)
	var visible_history: int = mini(4, binding.history_events.size())
	for ticket_index in range(visible_history):
		var item: Dictionary = binding.history_events[binding.history_events.size() - 1 - ticket_index]
		var ticket_rect: Rect2 = Rect2(4.5, 19 + ticket_index * 66, ticket_width, 58.5)
		var ticket_frame: TextureRect = kit._texture(DB.art("hud_history_ticket_frame"), TextureRect.STRETCH_SCALE)
		ticket_frame.name = "ServiceHistoryTicket_%d" % ticket_index
		kit._place_on(history_button, ticket_frame, ticket_rect)
		var item_text_color: Color = HISTORY_PLAYER_DAMAGE_TEXT if bool(item.get("highlight_red", item.get("user_took_damage", false))) else Color.WHITE
		var event_label: Label = kit._place_hud_label_on(ticket_frame, String(item.get("event", "")), 9, 8, item_text_color, Rect2(9, 15, ticket_rect.size.x - 18, 18), "ServiceHistoryEvent_%d" % ticket_index, HORIZONTAL_ALIGNMENT_CENTER, 1)
		kit._set_font(event_label, L10N.BUTTON_FONT_RESOURCE)
		var amount: int = int(item.get("value", 0))
		var amount_label: Label = kit._place_hud_label_on(ticket_frame, "%+d" % amount if amount != 0 else "—", 11, 8, Color.WHITE, Rect2(12, 33, ticket_rect.size.x - 24, 18), "ServiceHistoryAmount_%d" % ticket_index, HORIZONTAL_ALIGNMENT_CENTER, 1)
		kit._set_font(amount_label, L10N.NUMBER_FONT_RESOURCE)
		var event_line_height: float = event_label.get_theme_font("font").get_height(event_label.get_theme_font_size("font_size"))
		var amount_line_height: float = amount_label.get_theme_font("font").get_height(amount_label.get_theme_font_size("font_size"))
		var line_center_distance: float = (event_line_height + amount_line_height) * 0.5 + HISTORY_TICKET_TEXT_NUMBER_GAP
		var text_group_center_y: float = 32.0
		event_label.position.y = text_group_center_y - line_center_distance * 0.5 - event_label.size.y * 0.5
		amount_label.position.y = text_group_center_y + line_center_distance * 0.5 - amount_label.size.y * 0.5
	binding.tag_persistent_since("controls", signature, controls_start_index)


func render_resource_pips_on(host_object: Object, parent: Control, start: Vector2, value: int, maximum: int, color: Color, diameter := 12.0) -> void:
	binding = host_object
	for index in range(maximum):
		var pip: Panel = Panel.new()
		pip.name = "ResourcePip%d" % index
		var lit := index < value
		pip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kit._place_on(parent, pip, Rect2(start + Vector2(index * (diameter + 4.0), 0), Vector2(diameter, diameter)))
		var gem := TAVERN.Gem.new()
		gem.color = color
		gem.lit = lit
		gem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pip.add_child(gem)


func render_player_mana_pool(host_object: Object) -> void:
	binding = host_object
	var mana_rect: Rect2 = binding.target_battle_zone(&"player_mana")
	var glowing: bool = binding.player_mana > 1
	var pool: Control = Control.new()
	pool.name = "PlayerManaPool"
	pool.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pool.clip_contents = true
	pool.set_meta("mana_glowing", glowing)
	kit._place(pool, mana_rect)
	var rack: TextureRect = kit._texture(DB.art("hud_mana_rack_frame"), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	rack.name = "PlayerManaRackFrame"
	rack.modulate = Color("#D9FAFF") if glowing else Color.WHITE
	kit._place_on(pool, rack, Rect2(Vector2(0, -5), mana_rect.size))

	var mana_readout_center_x: float = mana_rect.size.x * 0.5
	var mana_value_center_x: float = mana_readout_center_x + 5.5
	var mana_value_plate_size: Vector2 = Vector2(76, 40)
	var mana_value_plate: Panel = kit._hud_readability_plate_on(pool, Rect2(mana_value_center_x - mana_value_plate_size.x * 0.5, 26, mana_value_plate_size.x, mana_value_plate_size.y), MANA_BLUE, "PlayerManaValuePlate", 13)
	mana_value_plate.add_theme_stylebox_override("panel", kit._style(Color(HUD_DETAIL_BG, 1.0), Color(MANA_BLUE, 0.58), 1, 13))
	var value: Label = kit._place_hud_label_on(mana_value_plate, binding.t("battle.mana", {"current": binding.player_mana, "maximum": binding.player_max_mana}), 30, 18, Color.WHITE, Rect2(3, 0, mana_value_plate_size.x - 6, mana_value_plate_size.y), "PlayerManaValue", HORIZONTAL_ALIGNMENT_CENTER, 1)
	kit._set_font(value, L10N.NUMBER_FONT_RESOURCE)
	value.add_theme_color_override("font_outline_color", Color("#D8100A18"))

	var title_plate_size: Vector2 = Vector2(128, 33)
	var title_plate: Panel = kit._hud_readability_plate_on(pool, Rect2(mana_readout_center_x - title_plate_size.x * 0.5, 2, title_plate_size.x, title_plate_size.y), MANA_BLUE, "PlayerManaTitlePlate", 8)
	kit._set_font(kit._place_hud_label_on(title_plate, binding.t("battle.mana_pool"), 16, 14, CREAM, Rect2(6, 2, title_plate_size.x - 12, title_plate_size.y - 4), "PlayerManaPoolTitle", HORIZONTAL_ALIGNMENT_CENTER, 2), L10N.HEADING_FONT_RESOURCE)

	var player_mana_crystal: TextureRect = kit._texture(DB.art("juice_mana_burner"))
	player_mana_crystal.name = "PlayerManaCrystal"
	player_mana_crystal.modulate = Color("#D9FAFF") if glowing else Color.WHITE
	kit._place_on(pool, player_mana_crystal, Rect2(18, 25, 44, 44))

	var pip_count: int = maxi(1, binding.player_max_mana)
	var pip_diameter: float = 10.0
	var pip_width: float = pip_count * pip_diameter + maxi(0, pip_count - 1) * 4.0
	render_resource_pips_on(binding, pool, Vector2((mana_rect.size.x - pip_width) * 0.5, 71), binding.player_mana, pip_count, MANA_BLUE, pip_diameter)
