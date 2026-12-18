class_name NaidanViewBinding
extends RefCounted

## State/action binding between the game and the screen components.
## Components receive only this object (no game reference): it exposes the
## state fields they read/write and forwards their action requests to the
## game. Built from the members the six components actually use.

var _game: Object


func attach(game: Object) -> void:
	_game = game


const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")
const TAVERN := preload("res://scripts/tavern_ui.gd")
const LEADERBOARD_CLIENT := preload("res://scripts/leaderboard_client.gd")
const CONTENT_BG := Color(0.0, 0.0, 0.0, 0.75)
const COPPER := Color("#C36D32")
const CREAM := Color("#F7E9C8")
const EMBER := Color("#F3A33C")
const GOLD := Color("#FFD36A")
const HUD_DETAIL_BG := Color(0.02, 0.01, 0.03, 0.86)
const MUTED := Color("#BBAF9A")
const TEAL := Color("#55C6A9")

var presented_modal:
	get: return _game._presented_modal
	set(value): _game._presented_modal = value


var title_cursor:
	get: return _game._title_cursor
	set(value): _game._title_cursor = value


var title_entrance_msec:
	get: return _game._title_entrance_msec
	set(value): _game._title_entrance_msec = value


var active_layout_profile:
	get: return _game.active_layout_profile
	set(value): _game.active_layout_profile = value


var animation_speed:
	get: return _game.animation_speed
	set(value): _game.animation_speed = value


var auto_accelerate:
	get: return _game.auto_accelerate
	set(value): _game.auto_accelerate = value


var banner_color:
	get: return _game.banner_color
	set(value): _game.banner_color = value


var banner_text:
	get: return _game.banner_text
	set(value): _game.banner_text = value


var captions_enabled:
	get: return _game.captions_enabled
	set(value): _game.captions_enabled = value


var card_nodes_by_uid:
	get: return _game.card_nodes_by_uid
	set(value): _game.card_nodes_by_uid = value


var card_preview:
	get: return _game.card_preview
	set(value): _game.card_preview = value


var chef_name_input:
	get: return _game.chef_name_input
	set(value): _game.chef_name_input = value


var difficulty:
	get: return _game.difficulty
	set(value): _game.difficulty = value


var claimed_legendary_ids:
	get: return _game.claimed_legendary_ids
	set(value): _game.claimed_legendary_ids = value


var current_encounter_id:
	get: return _game.current_encounter_id
	set(value): _game.current_encounter_id = value


var debug_fast:
	get: return _game.debug_fast
	set(value): _game.debug_fast = value


var deck_overlay_open:
	get: return _game.deck_overlay_open
	set(value): _game.deck_overlay_open = value


var dishes_cooked:
	get: return _game.dishes_cooked
	set(value): _game.dishes_cooked = value


var enemy_armor:
	get: return _game.enemy_armor
	set(value): _game.enemy_armor = value


var enemy_board:
	get: return _game.enemy_board
	set(value): _game.enemy_board = value


var enemy_deck:
	get: return _game.enemy_deck
	set(value): _game.enemy_deck = value


var enemy_hand:
	get: return _game.enemy_hand
	set(value): _game.enemy_hand = value


var enemy_health:
	get: return _game.enemy_health
	set(value): _game.enemy_health = value


var enemy_hero_anchor:
	get: return _game.enemy_hero_anchor
	set(value): _game.enemy_hero_anchor = value


var enemy_hero_button:
	get: return _game.enemy_hero_button
	set(value): _game.enemy_hero_button = value


var enemy_mana:
	get: return _game.enemy_mana
	set(value): _game.enemy_mana = value


var enemy_max_health:
	get: return _game.enemy_max_health
	set(value): _game.enemy_max_health = value


var enemy_max_mana:
	get: return _game.enemy_max_mana
	set(value): _game.enemy_max_mana = value


var enemy_name:
	get: return _game.enemy_name
	set(value): _game.enemy_name = value


var enemy_passive:
	get: return _game.enemy_passive
	set(value): _game.enemy_passive = value


var enemy_subtitle:
	get: return _game.enemy_subtitle
	set(value): _game.enemy_subtitle = value


var flash_intensity:
	get: return _game.flash_intensity
	set(value): _game.flash_intensity = value


var hero_power_used:
	get: return _game.hero_power_used
	set(value): _game.hero_power_used = value


var history_events:
	get: return _game.history_events
	set(value): _game.history_events = value


var juice:
	get: return _game.juice
	set(value): _game.juice = value


var last_rendered_screen:
	get: return _game.last_rendered_screen
	set(value): _game.last_rendered_screen = value


var last_run_score:
	get: return _game.last_run_score
	set(value): _game.last_run_score = value


var last_run_submission_id:
	get: return _game.last_run_submission_id
	set(value): _game.last_run_submission_id = value


var leaderboard_open:
	get: return _game.leaderboard_open
	set(value): _game.leaderboard_open = value


var lifetime:
	get: return _game.lifetime
	set(value): _game.lifetime = value


var local_scores:
	get: return _game.local_scores
	set(value): _game.local_scores = value


var motion_mode:
	get: return _game.motion_mode
	set(value): _game.motion_mode = value


var overkills:
	get: return _game.overkills
	set(value): _game.overkills = value


var pantry:
	get: return _game.pantry
	set(value): _game.pantry = value


var pantry_anchor:
	get: return _game.pantry_anchor
	set(value): _game.pantry_anchor = value


var pantry_ingredient_anchors:
	get: return _game.pantry_ingredient_anchors
	set(value): _game.pantry_ingredient_anchors = value


var particle_density:
	get: return _game.particle_density
	set(value): _game.particle_density = value


var pause_open:
	get: return _game.pause_open
	set(value): _game.pause_open = value


var pending_action:
	get: return _game.pending_action
	set(value): _game.pending_action = value


var pending_draw_reveals:
	get: return _game.pending_draw_reveals
	set(value): _game.pending_draw_reveals = value


var player_armor:
	get: return _game.player_armor
	set(value): _game.player_armor = value


var player_deck:
	get: return _game.player_deck
	set(value): _game.player_deck = value


var player_discard:
	get: return _game.player_discard
	set(value): _game.player_discard = value


var player_hand:
	get: return _game.player_hand
	set(value): _game.player_hand = value


var player_health:
	get: return _game.player_health
	set(value): _game.player_health = value


var player_hero_anchor:
	get: return _game.player_hero_anchor
	set(value): _game.player_hero_anchor = value


var player_hero_control:
	get: return _game.player_hero_control
	set(value): _game.player_hero_control = value


var player_mana:
	get: return _game.player_mana
	set(value): _game.player_mana = value


var player_max_health:
	get: return _game.player_max_health
	set(value): _game.player_max_health = value


var player_max_mana:
	get: return _game.player_max_mana
	set(value): _game.player_max_mana = value


var player_name:
	get: return _game.player_name
	set(value): _game.player_name = value


var precise_kills:
	get: return _game.precise_kills
	set(value): _game.precise_kills = value


var prior_hand_positions:
	get: return _game.prior_hand_positions
	set(value): _game.prior_hand_positions = value


var prior_unit_rects:
	get: return _game.prior_unit_rects
	set(value): _game.prior_unit_rects = value


var recipe_anchors:
	get: return _game.recipe_anchors
	set(value): _game.recipe_anchors = value


var reduce_motion:
	get: return _game.reduce_motion
	set(value): _game.reduce_motion = value


var reward_anchors:
	get: return _game.reward_anchors
	set(value): _game.reward_anchors = value


var reward_done:
	get: return _game.reward_done
	set(value): _game.reward_done = value


var reward_options:
	get: return _game.reward_options
	set(value): _game.reward_options = value


var reward_revealed:
	get: return _game.reward_revealed
	set(value): _game.reward_revealed = value


var rules_open:
	get: return _game.rules_open
	set(value): _game.rules_open = value


var run_deck:
	get: return _game.run_deck
	set(value): _game.run_deck = value


var run_result:
	get: return _game.run_result
	set(value): _game.run_result = value


var screen_layer:
	get: return _game.screen_layer
	set(value): _game.screen_layer = value


var screen_name:
	get: return _game.screen_name
	set(value): _game.screen_name = value


var selected_route:
	get: return _game.selected_route
	set(value): _game.selected_route = value


var service_history_open:
	get: return _game.service_history_open
	set(value): _game.service_history_open = value


var settings_open:
	get: return _game.settings_open
	set(value): _game.settings_open = value


var shake_intensity:
	get: return _game.shake_intensity
	set(value): _game.shake_intensity = value


var tutorial_callout:
	get: return _game.tutorial_callout
	set(value): _game.tutorial_callout = value


var unit_nodes_by_uid:
	get: return _game.unit_nodes_by_uid
	set(value): _game.unit_nodes_by_uid = value


var visual_hand_positions:
	get: return _game.visual_hand_positions
	set(value): _game.visual_hand_positions = value


var visual_unit_rects:
	get: return _game.visual_unit_rects
	set(value): _game.visual_unit_rects = value


func add_background(texture: Texture2D, tint := Color(1, 1, 1, 1)) -> Control:
	return _game._add_background(texture, tint)


func add_draw_card_cover(card_button: Button, width: float, height: float) -> void:
	_game._add_draw_card_cover(card_button, width, height)


func animate_reflow(control: Control, previous_rect: Rect2, target_rect: Rect2, entry_anchor: Vector2) -> void:
	_game._animate_reflow(control, previous_rect, target_rect, entry_anchor)


func apply_card_name_layout(card: Control, use_strip: bool) -> void:
	_game._apply_card_name_layout(card, use_strip)


func apply_end_turn_glow(button: Button) -> void:
	_game._apply_end_turn_glow(button)


func banner_mana_context() -> Dictionary:
	return _game._banner_mana_context()


func battles_cleared(_victory: bool) -> int:
	return _game._battles_cleared(_victory)


func board_slot_rects(friendly: bool, slot_count: int) -> Array[Rect2]:
	return _game._board_slot_rects(friendly, slot_count)


func can_cook(recipe_id: String) -> bool:
	return _game._can_cook(recipe_id)


func can_take_player_action() -> bool:
	return _game._can_take_player_action()


func card_button(runtime_card: Dictionary, index: int, width: float, height: float, interactive: bool, inspection_only := false) -> Button:
	return _game._card_button(runtime_card, index, width, height, interactive, inspection_only)


func card_description_label(text: String, font_size: int) -> Label:
	return _game._card_description_label(text, font_size)


func card_preview_screen_rect(_source: Control = null) -> Rect2:
	return _game._card_preview_screen_rect(_source)


func card_stats_footer(attack: int, health: int, color: Color, icon_size: float, font_size: int) -> HBoxContainer:
	return _game._card_stats_footer(attack, health, color, icon_size, font_size)


func centered_safe_modal_rect(preferred_size: Vector2) -> Rect2:
	return _game._centered_safe_modal_rect(preferred_size)


func choose_route(encounter_id: String) -> void:
	_game._choose_route(encounter_id)


func clear_ui() -> void:
	_game._clear_ui()


func close_leaderboard() -> void:
	_game._close_leaderboard()


func close_service_history() -> void:
	_game._close_service_history()


func close_settings() -> void:
	_game._close_settings()


func commit_player_name(value: String) -> void:
	_game._commit_player_name(value)


func continue_from_kitchen() -> void:
	_game._continue_from_kitchen()


func control_rect_in_layer(control: Control, destination: CanvasItem) -> Rect2:
	return _game._control_rect_in_layer(control, destination)


func cook_recipe(recipe_id: String) -> void:
	_game._cook_recipe(recipe_id)


func cycle_animation_speed() -> void:
	_game._cycle_animation_speed()


func cycle_flash() -> void:
	_game._cycle_flash()


func cycle_particles() -> void:
	_game._cycle_particles()


func cycle_shake() -> void:
	_game._cycle_shake()


func defer_focus(control: Control) -> void:
	_game._defer_focus(control)


func effective_sound_muted() -> bool:
	return _game._effective_sound_muted()


func ensure_shade(shade_tint: Color) -> ColorRect:
	return _game._ensure_shade(shade_tint)


func first_guard_index(board: Array[Dictionary]) -> int:
	return _game._first_guard_index(board)


func free_persistent_group(group: String) -> void:
	_game._free_persistent_group(group)


func hand_layout_rects(card_count: int) -> Array[Rect2]:
	return _game._hand_layout_rects(card_count)


func has_pending_spell() -> bool:
	return _game._has_pending_spell()


func has_remaining_player_action() -> bool:
	return _game._has_remaining_player_action()


func hero_power_button(cost: int, armor: int, disabled: bool, available_width := 144.0) -> Button:
	return _game._hero_power_button(cost, armor, disabled, available_width)


func ingredient_name(ingredient: String) -> String:
	return _game._ingredient_name(ingredient)


func intensity_name(value: float) -> String:
	return _game._intensity_name(value)


func is_legal_unit_target(index: int, friendly: bool) -> bool:
	return _game._is_legal_unit_target(index, friendly)


func line_edit(value: String, placeholder: String) -> LineEdit:
	return _game._line_edit(value, placeholder)


func modal_backdrop(parent: Control, color: Color, key: String) -> ColorRect:
	return _game._modal_backdrop(parent, color, key)


func modal_panel_on(parent: Control, rect: Rect2, accent: Color) -> Panel:
	return _game._modal_panel_on(parent, rect, accent)


func motion_full() -> bool:
	return _game._motion_full()


func noop() -> void:
	_game._noop()


func on_enemy_hero_pressed() -> void:
	_game._on_enemy_hero_pressed()


func open_leaderboard() -> void:
	_game.request_open_leaderboard()


func open_pause_settings() -> void:
	_game._open_pause_settings()


func open_service_history() -> void:
	_game._open_service_history()


func persistent_node(node_name: String) -> Node:
	return _game._persistent_node(node_name)


func place_deck_face_cover(parent: Control, deck_origin: Vector2, name_prefix: String) -> TextureRect:
	return _game._place_deck_face_cover(parent, deck_origin, name_prefix)


func place_hero_neutral_covers(parent: Control) -> void:
	_game._place_hero_neutral_covers(parent)


func place_hero_portrait_backdrop(parent: Control) -> Panel:
	return _game._place_hero_portrait_backdrop(parent)


func place_input_hints(rect: Rect2) -> Control:
	return _game._place_input_hints(rect)


func place_mana_readout_on(parent: Control, value_text: String, font_size: int, color: Color, icon_size: float, prefix_text: String, rect: Rect2, node_name: String) -> HBoxContainer:
	return _game._place_mana_readout_on(parent, value_text, font_size, color, icon_size, prefix_text, rect, node_name)


func place_portrait_backdrop(parent: Control, rect: Rect2, node_name: String) -> ColorRect:
	return _game._place_portrait_backdrop(parent, rect, node_name)


func place_title_subtitle(text: String, y: float) -> void:
	_game._place_title_subtitle(text, y)


func post_render() -> void:
	_game._post_render()


func prediction_kind(unit: Dictionary, friendly: bool) -> String:
	return _game._prediction_kind(unit, friendly)


func present_modal(parent: Control, start_index: int, key: String) -> Control:
	return _game._present_modal(parent, start_index, key)


func rarity_color(rarity: String) -> Color:
	return _game._rarity_color(rarity)


func recipe_cost_text(recipe: Dictionary) -> String:
	return _game._recipe_cost_text(recipe)


func rect_between_canvas_items(source: CanvasItem, destination: CanvasItem, rect: Rect2) -> Rect2:
	return _game._rect_between_canvas_items(source, destination, rect)


func render_current_screen() -> void:
	_game._render_current_screen()


func render_deck_overlay() -> void:
	_game._render_deck_overlay()


func render_end_summary_table(summary: String, rect: Rect2) -> void:
	_game._render_end_summary_table(summary, rect)


func render_kitchen() -> void:
	_game._render_kitchen()


func render_leaderboard_overlay() -> void:
	_game._render_leaderboard_overlay()


func render_leaderboards(rect: Rect2, _show_refresh: bool, show_name_edit := false) -> void:
	_game._render_leaderboards(rect, _show_refresh, show_name_edit)


func render_pause_overlay() -> void:
	_game._render_pause_overlay()


func render_player_mana_pool() -> void:
	_game._render_player_mana_pool()


func render_resource_pips_on(parent: Control, start: Vector2, value: int, maximum: int, color: Color, diameter := 12.0) -> void:
	_game._render_resource_pips_on(parent, start, value, maximum, color, diameter)


func render_route_card(encounter_id: String, rect: Rect2, route_name: String, description: String) -> void:
	_game._render_route_card(encounter_id, rect, route_name, description)


func render_rules_overlay() -> void:
	_game._render_rules_overlay()


func render_settings_overlay(parent: Control = null) -> void:
	_game._render_settings_overlay(parent)


func render_title() -> void:
	_game._render_title()


func render_victory_legendary_showcase() -> void:
	_game._render_victory_legendary_showcase()


func reorder_persistent_group(group: String) -> void:
	_game._reorder_persistent_group(group)


func resign_run() -> void:
	_game._resign_run()


func reveal_all_rewards() -> void:
	_game._reveal_all_rewards()


func reveal_reward(card_id: String) -> void:
	_game._reveal_reward(card_id)


func reveal_run_result(score_label: Label, stars: Control) -> void:
	_game._reveal_run_result(score_label, stars)


func select_reward(card_id: String) -> void:
	_game._select_reward(card_id)


func settings_row(parent: Control, rect: Rect2, key: String, value_text: String, callback: Callable) -> Button:
	return _game._settings_row(parent, rect, key, value_text, callback)


func skip_reward() -> void:
	_game._skip_reward()


func style_title_quiet(button: Button, font_size: int, radius: int, bordered: bool) -> void:
	_game._style_title_quiet(button, font_size, radius, bordered)


func tag_persistent(node: Node, node_name: String) -> Node:
	return _game._tag_persistent(node, node_name)


func tag_persistent_since(group: String, signature: String, start_index: int) -> void:
	_game._tag_persistent_since(group, signature, start_index)


func target_battle_zone(identifier: StringName) -> Rect2:
	return _game._target_battle_zone(identifier)


func title_entrance(title: Control, ribbon_parts: Array, sign: Control, plates: Array[Button], extras: Array) -> void:
	_game._title_entrance(title, ribbon_parts, sign, plates, extras)


func toggle_acceleration() -> void:
	_game._toggle_acceleration()


func toggle_captions() -> void:
	_game._toggle_captions()


func toggle_motion() -> void:
	_game._toggle_motion()


func toggle_sound() -> void:
	_game._toggle_sound()


func tutorial_current_step() -> Dictionary:
	return _game._tutorial_current_step()


func tutorial_focus_rect(target: String) -> Rect2:
	return _game._tutorial_focus_rect(target)


func tutorial_spotlight_rect(target: String, focus_rect: Rect2) -> Rect2:
	return _game._tutorial_spotlight_rect(target, focus_rect)


func tweak_bool(identifier: StringName, fallback: bool) -> bool:
	return _game._tweak_bool(identifier, fallback)


func tweak_int(identifier: StringName, fallback: int) -> int:
	return _game._tweak_int(identifier, fallback)


func unit_button(unit: Dictionary, friendly: bool, index: int, accent: Color, token_size: float) -> Button:
	return _game._unit_button(unit, friendly, index, accent, token_size)


func continue_run() -> bool:
	return _game.request_continue_run()


func pack_status_text() -> String:
	return _game.pack_status_text()


func end_player_turn() -> void:
	_game.end_player_turn()


func has_resumable_run() -> bool:
	return _game.has_resumable_run()


func show_title() -> void:
	_game.show_title()


func start_new_run(seed_value: int = -1) -> void:
	_game.request_start_new_run(seed_value)


func set_difficulty(id: String) -> void:
	_game.set_difficulty(id)


func opening_hand_size() -> int:
	return _game.opening_hand_size()


func t(key: String, placeholder_value: Variant = {}) -> String:
	return _game.t(key, placeholder_value)


func create_tween():
	return _game.create_tween()
