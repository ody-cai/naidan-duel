class_name NaidanOverlayView
extends Node

## Battle-side modal overlays: the service history dialog and the pause menu.
## Nodes are added to the host's `screen_layer` exactly as before; state and
## callbacks stay on the host passed to render methods.

const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")
const LEADERBOARD_CLIENT := preload("res://scripts/leaderboard_client.gd")
const DIFFICULTY := preload("res://scripts/difficulty.gd")
const TAVERN := preload("res://scripts/tavern_ui.gd")
const COPPER := Color("#C36D32")
const CREAM := Color("#F7E9C8")
const TEAL := Color("#55C6A9")
const CRIMSON := Color("#D95757")
const EMBER := Color("#F3A33C")
const GOLD := Color("#FFD36A")
const MUTED := Color("#BBAF9A")
const MANA_BLUE := Color("#4AD9FF")
const CONTENT_BG := Color(0.0, 0.0, 0.0, 0.75)
const CARD_PREVIEW_Z_INDEX := 2048
const MODAL_MASK := Color("#000000")
const PAUSE_MODAL_Z_INDEX := 4096

var binding: Object
var kit: Object


func render_service_history(host_object: Object) -> void:
	binding = host_object
	var overlay: Control = Control.new()
	overlay.name = "ServiceHistoryDialog"
	overlay.z_index = 150
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	binding.screen_layer.add_child(overlay)

	binding.modal_backdrop(overlay, Color(MODAL_MASK, 0.35), "history")
	if binding.presented_modal != "history" and not binding.debug_fast:
		overlay.modulate.a = 0.0
		overlay.create_tween().tween_property(overlay, "modulate:a", 1.0, 0.2)

	var dialog_rect: Rect2 = binding.centered_safe_modal_rect(Vector2(780, 580))
	kit._board_on(overlay, dialog_rect, COPPER, true, "ServiceHistoryBoard")
	kit._heading(overlay, binding.t("history.heading"), 30, CREAM, Rect2(dialog_rect.position + Vector2(50, 21), Vector2(680, 44)), HORIZONTAL_ALIGNMENT_CENTER)
	kit._place_on(overlay, kit._label(binding.t("history.dialog_summary", {"count": binding.history_events.size()}), 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(dialog_rect.position + Vector2(50, 62), Vector2(680, 24)))

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	kit._place_on(overlay, header, Rect2(dialog_rect.position + Vector2(42, 94), Vector2(696, 26)))
	var number_header: Label = kit._label(binding.t("history.column.number"), 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	number_header.custom_minimum_size.x = 34.0
	header.add_child(number_header)
	var source_header: Label = kit._label(binding.t("history.column.source"), 10, MUTED)
	source_header.custom_minimum_size.x = 150.0
	header.add_child(source_header)
	var event_header: Label = kit._label(binding.t("history.column.result"), 10, MUTED)
	event_header.custom_minimum_size.x = 176.0
	header.add_child(event_header)
	var target_header: Label = kit._label(binding.t("history.column.target"), 10, MUTED)
	target_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(target_header)
	var value_header: Label = kit._label(binding.t("history.column.value"), 10, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	value_header.custom_minimum_size.x = 64.0
	header.add_child(value_header)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "ServiceHistoryScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	kit._place_on(overlay, scroll, Rect2(dialog_rect.position + Vector2(42, 122), Vector2(696, 370)))

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "ServiceHistoryRows"
	rows.custom_minimum_size.x = 676.0
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)

	if binding.history_events.is_empty():
		var empty: Label = kit._label(binding.t("history.empty"), 14, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		empty.custom_minimum_size = Vector2(676, 110)
		rows.add_child(empty)
	else:
		for index in range(binding.history_events.size()):
			var item: Dictionary = binding.history_events[index]
			var item_color: Color = item.get("color", MUTED)
			var row: PanelContainer = PanelContainer.new()
			row.custom_minimum_size = Vector2(676, 54)
			row.tooltip_text = String(item.get("detail", ""))
			row.add_theme_stylebox_override("panel", kit._style(Color(0.10, 0.055, 0.13, 0.96), Color(item_color, 0.55), 1, 9))
			rows.add_child(row)

			var columns: HBoxContainer = HBoxContainer.new()
			columns.add_theme_constant_override("separation", 10)
			row.add_child(columns)
			var number: Label = kit._label("%02d" % (index + 1), 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
			number.custom_minimum_size.x = 34.0
			columns.add_child(number)
			var source: Label = kit._label(String(item.get("source", "")), 12, item_color)
			source.custom_minimum_size.x = 150.0
			source.autowrap_mode = TextServer.AUTOWRAP_OFF
			source.clip_text = true
			source.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			columns.add_child(source)
			var result: Label = kit._label(String(item.get("event", "")), 12, item_color)
			result.custom_minimum_size.x = 176.0
			result.autowrap_mode = TextServer.AUTOWRAP_OFF
			result.clip_text = true
			result.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			columns.add_child(result)
			var target: Label = kit._label(String(item.get("target", "")), 12, CREAM)
			target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			target.autowrap_mode = TextServer.AUTOWRAP_OFF
			target.clip_text = true
			target.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			columns.add_child(target)
			var amount := int(item.get("value", 0))
			var value: Label = kit._label("%+d" % amount if amount != 0 else "—", 12, item_color, HORIZONTAL_ALIGNMENT_RIGHT)
			value.custom_minimum_size.x = 64.0
			columns.add_child(value)
		scroll.set_deferred("scroll_vertical", 1000000)

	var close_button: Button = kit._button(binding.t("common.done_escape"), binding.close_service_history, TEAL)
	close_button.name = "CloseServiceHistoryButton"
	kit._place_plaque_on(overlay, close_button, Rect2(dialog_rect.position + Vector2(180, 512), Vector2(420, 48)), "plate", TEAL, 17)
	close_button.call_deferred("grab_focus")


func render_pause(host_object: Object) -> void:
	binding = host_object
	if not binding.pause_open:
		return
	var overlay: Control = Control.new()
	overlay.name = "PauseOverlay"
	overlay.z_index = PAUSE_MODAL_Z_INDEX
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	binding.screen_layer.add_child(overlay)
	if binding.settings_open:
		binding.render_settings_overlay(overlay)
		return

	binding.modal_backdrop(overlay, Color(MODAL_MASK, 0.45), "pause")
	var start_index: int = overlay.get_child_count()
	var pause_rect: Rect2 = binding.centered_safe_modal_rect(Vector2(500, 372))
	binding.modal_panel_on(overlay, pause_rect, COPPER)
	kit._heading(overlay, binding.t("pause.heading"), 38, CREAM, Rect2(pause_rect.position + Vector2(40, 36), Vector2(420, 58)), HORIZONTAL_ALIGNMENT_CENTER)
	var pause_hint := "%s · %s" % [
		binding.t("pause.resume_hint"),
		binding.t("difficulty.current", {"mode": binding.t(DIFFICULTY.label_key(binding.difficulty))}),
	]
	kit._place_on(overlay, kit._label(pause_hint, 14, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(pause_rect.position + Vector2(40, 96), Vector2(420, 28)))
	var resign_button: Button = kit._button(binding.t("pause.resign"), binding.resign_run, CRIMSON)
	resign_button.name = "PauseResignButton"
	kit._place_plaque_on(overlay, resign_button, Rect2(pause_rect.position + Vector2(70, 168), Vector2(360, 56)), "plate", CRIMSON, 18)
	var pause_settings_button: Button = kit._button(binding.t("title.settings"), binding.open_pause_settings, COPPER)
	pause_settings_button.name = "PauseSettingsButton"
	kit._place_plaque_on(overlay, pause_settings_button, Rect2(pause_rect.position + Vector2(70, 240), Vector2(360, 56)), "plate", TAVERN.BRASS, 18)
	binding.present_modal(overlay, start_index, "pause")
	binding.defer_focus(pause_settings_button)

func render_deck_overlay(host_object: Object) -> void:
	binding = host_object
	var overlay: Control = Control.new()
	overlay.name = "DeckOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	binding.screen_layer.add_child(overlay)

	var backdrop: Control = binding.modal_backdrop(overlay, Color(0.0, 0.0, 0.0, 0.62), "deck")
	backdrop.name = "DeckOverlayBackdrop"
	if binding.presented_modal != "deck" and not binding.debug_fast:
		overlay.modulate.a = 0.0
		overlay.create_tween().tween_property(overlay, "modulate:a", 1.0, 0.2)

	var dialog: Panel = kit._panel_on(overlay, Rect2(140, 30, 1000, 660), Color(0.035, 0.02, 0.05, 1.0), TEAL, 3, 18)
	dialog.name = "DeckDialogPanel"
	var dialog_board := TAVERN.Board.new()
	dialog_board.accent = TEAL
	dialog_board.hanging = true
	dialog_board.outset = 0.0
	dialog_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.add_child(dialog_board)
	kit._heading(overlay, binding.t("deck.heading", {"count": binding.run_deck.size()}), 27, CREAM, Rect2(176, 45, 928, 42), HORIZONTAL_ALIGNMENT_CENTER)

	var card_scroll: ScrollContainer = ScrollContainer.new()
	card_scroll.name = "DeckCardScroll"
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.follow_focus = true
	card_scroll.clip_contents = true
	kit._place_on(overlay, card_scroll, Rect2(174, 92, 932, 218))

	var card_inset: MarginContainer = MarginContainer.new()
	card_inset.name = "DeckCardInset"
	card_inset.add_theme_constant_override("margin_left", 7)
	card_inset.add_theme_constant_override("margin_top", 14)
	card_inset.add_theme_constant_override("margin_right", 7)
	card_scroll.add_child(card_inset)

	var card_row: HBoxContainer = HBoxContainer.new()
	card_row.name = "DeckCardRow"
	card_row.custom_minimum_size.y = 190.0
	card_row.add_theme_constant_override("separation", 14)
	card_inset.add_child(card_row)
	var card_width := 126.0
	var card_height := 190.0
	for card_index in range(binding.run_deck.size()):
		var runtime_card: Dictionary = binding.run_deck[card_index]
		var card: Button = binding.card_button(runtime_card, card_index, card_width, card_height, true, true)
		card.name = "DeckCard%d" % card_index
		card.custom_minimum_size = Vector2(card_width, card_height)
		card.pivot_offset = Vector2(card_width, card_height) * 0.5
		card_row.add_child(card)

	var counts := {}
	var servings := {}
	for runtime_card in binding.run_deck:
		counts[runtime_card.id] = int(counts.get(runtime_card.id, 0)) + 1
		if runtime_card.servings > 0:
			servings[runtime_card.id] = int(servings.get(runtime_card.id, 0)) + runtime_card.servings
	var entries: Array[Dictionary] = []
	for card_id in counts:
		var definition: Dictionary = DB.card(card_id)
		var extra: String = binding.t("deck.total_servings", {"count": int(servings[card_id])}) if servings.has(card_id) else ""
		entries.append({
			"sort": binding.t(definition.name_key),
			"count": int(counts[card_id]),
			"cost": int(definition.cost),
			"name": binding.t(definition.name_key),
			"servings": extra,
			"rules": binding.t(definition.text_key),
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary): return String(a.sort) < String(b.sort))
	var summary_scroll: ScrollContainer = ScrollContainer.new()
	summary_scroll.name = "DeckSummaryScroll"
	summary_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	summary_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	summary_scroll.follow_focus = true
	kit._place_on(overlay, summary_scroll, Rect2(174, 326, 932, 246))
	var columns: HBoxContainer = HBoxContainer.new()
	columns.name = "DeckSummaryColumns"
	columns.custom_minimum_size.x = 912.0
	columns.add_theme_constant_override("separation", 24)
	summary_scroll.add_child(columns)
	for column_index in range(2):
		var column: VBoxContainer = VBoxContainer.new()
		column.custom_minimum_size = Vector2(444, 0)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 6)
		columns.add_child(column)
		for entry_index in range(column_index, entries.size(), 2):
			var entry_data: Dictionary = entries[entry_index]
			var entry: VBoxContainer = VBoxContainer.new()
			entry.custom_minimum_size = Vector2(444, 58)
			entry.add_theme_constant_override("separation", 0)
			column.add_child(entry)
			var heading: HBoxContainer = kit._mana_readout(
				str(int(entry_data.cost)), 13, CREAM, 19.0,
				"%d×" % int(entry_data.count),
				" · %s%s" % [String(entry_data.name), String(entry_data.servings)]
			)
			heading.alignment = BoxContainer.ALIGNMENT_BEGIN
			heading.custom_minimum_size = Vector2(444, 25)
			entry.add_child(heading)
			var rules: Label = kit._label(String(entry_data.rules), 12, MUTED)
			rules.custom_minimum_size = Vector2(444, 30)
			entry.add_child(rules)
	var close_button: Button = kit._button(binding.t("deck.back"), func(): binding.deck_overlay_open = false; binding.render_kitchen(), TEAL)
	close_button.name = "CloseDeckOverlayButton"
	kit._place_plaque_on(overlay, close_button, Rect2(430, 596, 420, 50), "plate", TEAL, 17)
	close_button.call_deferred("grab_focus")


func render_settings(host_object: Object, parent: Control = null) -> void:
	binding = host_object
	if parent == null:
		parent = binding.screen_layer
	var key: String = "pause_settings" if binding.pause_open else "settings"
	binding.modal_backdrop(parent, Color(MODAL_MASK, 0.3), key)
	var start_index: int = parent.get_child_count()

	var panel_rect: Rect2 = binding.centered_safe_modal_rect(Vector2(790, 570))
	binding.modal_panel_on(parent, panel_rect, COPPER)
	kit._heading(parent, binding.t("settings.heading"), 29, CREAM, Rect2(panel_rect.position + Vector2(45, 20), Vector2(700, 44)), HORIZONTAL_ALIGNMENT_CENTER)
	kit._place_on(parent, kit._label(binding.t("settings.description"), 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(panel_rect.position + Vector2(45, 62), Vector2(700, 28)))
	var left_x: float = panel_rect.position.x + 49.0
	var right_x: float = panel_rect.position.x + 411.0
	var width: float = 330.0
	var rows: Array = [
		[left_x, 106, "settings.motion", binding.t("settings.motion.%s" % binding.motion_mode), binding.toggle_motion],
		[left_x, 166, "settings.shake", binding.intensity_name(binding.shake_intensity), binding.cycle_shake],
		[left_x, 226, "settings.flash", binding.intensity_name(binding.flash_intensity), binding.cycle_flash],
		[left_x, 286, "settings.particles", binding.intensity_name(binding.particle_density), binding.cycle_particles],
		[right_x, 106, "settings.sound", binding.t("common.off" if binding.effective_sound_muted() else "common.on"), binding.toggle_sound],
		[right_x, 166, "settings.animation_speed", "%.1f" % binding.animation_speed, binding.cycle_animation_speed],
		[right_x, 226, "settings.acceleration", binding.t("common.on" if binding.auto_accelerate else "common.off"), binding.toggle_acceleration],
		[right_x, 286, "settings.captions", binding.t("common.on" if binding.captions_enabled else "common.off"), binding.toggle_captions],
	]
	for row: Array in rows:
		binding.settings_row(parent, Rect2(row[0], panel_rect.position.y + row[1], width, 49), row[2], row[3], row[4])
	kit._place_on(parent, kit._label(binding.t("settings.minimal_motion_note"), 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(panel_rect.position + Vector2(65, 362), Vector2(660, 48)))
	var done: Button = kit._place_plaque_on(parent, kit._button(binding.t("common.done_escape"), binding.close_settings, TEAL), Rect2(panel_rect.position + Vector2(205, 446), Vector2(380, 54)), "plate", TEAL, 18)
	done.name = "CloseSettingsButton"
	binding.present_modal(parent, start_index, key)


func render_rules_overlay(host_object: Object) -> void:
	binding = host_object
	binding.modal_backdrop(binding.screen_layer, Color(MODAL_MASK, 0.4), "rules")
	var start_index: int = binding.screen_layer.get_child_count()
	kit._board_on(binding.screen_layer, Rect2(170, 86, 940, 548), TEAL, true, "RulesBoard")
	kit._heading(binding.screen_layer, binding.t("rules.heading"), 30, CREAM, Rect2(210, 108, 860, 46), HORIZONTAL_ALIGNMENT_CENTER)
	var rules: String = binding.t("rules.body")
	kit._place(kit._label(rules, 17, MUTED), Rect2(224, 166, 832, 374))
	kit._place_plaque_on(binding.screen_layer, kit._button(binding.t("rules.understood"), func(): binding.rules_open = false; binding.render_title(), TEAL), Rect2(430, 560, 420, 50), "plate", TEAL, 17)
	binding.present_modal(binding.screen_layer, start_index, "rules")


func render_leaderboard_overlay(host_object: Object) -> void:
	binding = host_object
	binding.modal_backdrop(binding.screen_layer, Color(MODAL_MASK, 0.62), "leaderboard")
	var start_index: int = binding.screen_layer.get_child_count()
	_render_leaderboards(Rect2(150, 50, 980, 610), true, true)
	var done: Button = kit._place_plaque_on(binding.screen_layer, kit._button(binding.t("common.done_escape"), binding.close_leaderboard, COPPER), Rect2(440, 592, 400, 48), "plate", TAVERN.BRASS, 17)
	done.name = "CloseLeaderboardButton"
	binding.present_modal(binding.screen_layer, start_index, "leaderboard")


func _render_leaderboards(rect: Rect2, _show_refresh: bool, show_name_edit := false) -> void:
	kit._board_on(binding.screen_layer, rect, EMBER, binding.screen_name == "title", "LeaderboardBoard")
	kit._place(kit._texture(DB.art("leaderboard_crest")), Rect2(rect.position + Vector2(16, 10), Vector2(78, 78)))
	var heading_width: float = rect.size.x - (500.0 if show_name_edit else 120.0)
	kit._heading(binding.screen_layer, binding.t("leaderboard.heading"), 24, CREAM, Rect2(rect.position + Vector2(102, 18), Vector2(heading_width, 34)), HORIZONTAL_ALIGNMENT_LEFT)
	kit._place(kit._label(binding.t("leaderboard.subheading"), 12, EMBER), Rect2(rect.position + Vector2(104, 50), Vector2(heading_width - 2.0, 22)))
	if show_name_edit:
		kit._place(kit._label(binding.t("leaderboard.chef_name"), 12, TEAL, HORIZONTAL_ALIGNMENT_CENTER), Rect2(rect.position + Vector2(rect.size.x - 320, 12), Vector2(280, 22)))
		var name_input: LineEdit = binding.line_edit(binding.player_name, binding.t("leaderboard.chef_placeholder"))
		name_input.text_submitted.connect(func(value: String):
			binding.commit_player_name(value)
			name_input.text = binding.player_name
			name_input.release_focus()
		)
		name_input.focus_exited.connect(func():
			binding.commit_player_name(name_input.text)
			if is_instance_valid(name_input):
				name_input.text = binding.player_name
		)
		kit._place(name_input, Rect2(rect.position + Vector2(rect.size.x - 320, 38), Vector2(280, 44)))
		binding.chef_name_input = name_input

	var local_rect: Rect2 = Rect2(rect.position + Vector2(24, 94), Vector2(rect.size.x - 48, 270))
	_render_leaderboard_column(binding.t("leaderboard.local"), binding.local_scores, local_rect, true)
	kit._place(kit._label(binding.t("leaderboard.status.offline"), 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(rect.position + Vector2(18, 378), Vector2(rect.size.x - 36, 24)))
	var rules_note: String = binding.t("leaderboard.rules_note")
	if binding.screen_name == "end":
		var submission_note_break: int = rules_note.find("\n")
		rules_note = rules_note.substr(submission_note_break + 1) if submission_note_break >= 0 else ""
	if not rules_note.is_empty():
		kit._place(kit._label(rules_note, 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(rect.position + Vector2(28, 403), Vector2(rect.size.x - 56, 40)))


func _render_leaderboard_column(heading: String, records: Array[Dictionary], rect: Rect2, is_local: bool) -> void:
	kit._heading(binding.screen_layer, heading, 15, TEAL if is_local else EMBER, Rect2(rect.position, Vector2(rect.size.x, 26)), HORIZONTAL_ALIGNMENT_CENTER)
	kit._place(kit._label(binding.t("leaderboard.columns"), 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(rect.position + Vector2(2, 27), Vector2(rect.size.x - 4, 18)))
	if records.is_empty():
		kit._place(kit._label(binding.t("leaderboard.empty.local"), 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(rect.position + Vector2(8, 82), Vector2(rect.size.x - 16, 82)))
	for index in range(LEADERBOARD_CLIENT.DISPLAY_LIMIT):
		var row_rect: Rect2 = Rect2(rect.position + Vector2(0, 50 + index * 43), Vector2(rect.size.x, 38))
		if index >= records.size():
			kit._place(kit._label("%d     —" % (index + 1), 12, Color("#6E665A")), row_rect)
			kit._place(kit._chalk_rule(), Rect2(row_rect.position + Vector2(0, row_rect.size.y + 1), Vector2(row_rect.size.x, 1)))
			continue
		var record: Dictionary = records[index]
		var highlighted: bool = is_local and String(record.get("submission_id", "")) == binding.last_run_submission_id
		var local_only: bool = is_local and not bool(record.get("ranked_eligible", true))
		var row_plate: Panel = kit._panel(row_rect, Color(0.07, 0.04, 0.05, 0.55) if not highlighted else Color(0.05, 0.16, 0.14, 0.7), TEAL if highlighted else Color(0, 0, 0, 0), 2 if highlighted else 0, 6)
		if highlighted:
			var glow_style := row_plate.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
			glow_style.shadow_color = Color(TEAL, 0.35)
			glow_style.shadow_size = 8
			row_plate.add_theme_stylebox_override("panel", glow_style)
		kit._place(kit._chalk_rule(), Rect2(row_rect.position + Vector2(0, row_rect.size.y + 1), Vector2(row_rect.size.x, 1)))
		var medal_colors := [GOLD, Color("#DCDCE6"), Color("#D98B4E")]
		var rank_color: Color = medal_colors[index] if index < 3 else EMBER
		kit._place(kit._set_font(kit._label(str(index + 1), 16, rank_color, HORIZONTAL_ALIGNMENT_CENTER), L10N.NUMBER_FONT_RESOURCE), Rect2(row_rect.position + Vector2(4, 1), Vector2(24, 36)))
		var chef_name: String = String(record.get("name", binding.t("leaderboard.chef_fallback")))
		if chef_name.length() > 12:
			chef_name = chef_name.substr(0, 11) + "…"
		if local_only:
			chef_name += " *"
		kit._place(kit._label(chef_name, 12, EMBER if local_only else CREAM), Rect2(row_rect.position + Vector2(32, 1), Vector2(row_rect.size.x - 94, 36)))
		kit._place(kit._set_font(kit._label(str(int(record.get("score", 0))), 15, TEAL if highlighted else CREAM, HORIZONTAL_ALIGNMENT_RIGHT), L10N.NUMBER_FONT_RESOURCE), Rect2(row_rect.position + Vector2(row_rect.size.x - 68, 1), Vector2(62, 36)))


func render_leaderboards(rect: Rect2, show_refresh: bool, show_name_edit := false) -> void:
	_render_leaderboards(rect, show_refresh, show_name_edit)


func render_leaderboard_column(heading: String, records: Array[Dictionary], rect: Rect2, is_local: bool) -> void:
	_render_leaderboard_column(heading, records, rect, is_local)


func show_card_preview(host_object: Object, card_id: String, servings: int, source: Control = null) -> void:
	binding = host_object
	if card_id.is_empty() or binding.juice == null:
		return
	hide_card_preview(binding)
	var definition: Dictionary = DB.card(card_id)
	if definition.is_empty():
		return
	var preview: Panel = Panel.new()
	var preview_screen_rect: Rect2 = binding.card_preview_screen_rect(source)
	var preview_rect: Rect2 = binding.rect_between_canvas_items(binding.screen_layer, binding.juice, preview_screen_rect)
	preview.position = preview_rect.position
	preview.size = preview_rect.size
	preview.set_meta("screen_rect", preview_screen_rect)
	preview.pivot_offset = preview.size * 0.5
	var preview_scale: float = kit.tweak_float(&"ui.card_preview_scale", 1.0)
	preview.scale = Vector2.ONE * 0.92 * preview_scale
	preview.modulate = Color.WHITE
	preview.z_as_relative = false
	preview.z_index = CARD_PREVIEW_Z_INDEX
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_theme_stylebox_override("panel", kit._style(Color(CONTENT_BG, 1.0), binding.rarity_color(definition.get("rarity", "common")), 3, 16))
	var preview_trim := TAVERN.CardTrim.new()
	preview_trim.accent = binding.rarity_color(definition.get("rarity", "common"))
	preview_trim.rarity = String(definition.get("rarity", "common"))
	preview_trim.art_rect = Rect2(17, 14, 212, 178)
	preview_trim.name_rect = Rect2(12, 219, 222, 32)
	preview_trim.show_jewel = false
	preview_trim.size = preview.size
	var art: TextureRect = kit._texture(DB.art(definition.art))
	art.position = Vector2(17, 14)
	art.size = Vector2(212, 178)
	# The trim rides on the art node behind it (show_behind_parent), so it draws over the panel but under
	# the art, cost, name and rules while the preview keeps its art/cost/name child order.
	preview.add_child(art)
	preview_trim.position = -art.position
	preview_trim.show_behind_parent = true
	art.add_child(preview_trim)
	var cost: HBoxContainer = kit._mana_readout(str(int(definition.cost)), 20, MANA_BLUE, 26.0)
	cost.position = Vector2(18, 194)
	cost.size = Vector2(210, 24)
	preview.add_child(cost)
	var title: Label = kit._display_label(binding.t(definition.name_key), L10N.NAME_FONT_RESOURCE, 21, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 2)
	title.position = Vector2(15, 218)
	title.size = Vector2(216, 34)
	preview.add_child(title)
	kit._fit_label_width(title, 240.0, 13)
	var rules: Label = binding.card_description_label(binding.t(definition.text_key), 14)
	rules.position = Vector2(22, 252)
	rules.size = Vector2(202, 63)
	preview.add_child(rules)
	if definition.type == "unit":
		var stats: Control = binding.card_stats_footer(int(definition.attack), int(definition.health), binding.rarity_color(definition.get("rarity", "common")), 20.0, 13)
		stats.position = Vector2(15, 316)
		stats.size = Vector2(216, 24)
		preview.add_child(stats)
	else:
		var footer_text: String = binding.t("card.servings", {"count": servings}) if definition.type == "dish" else binding.t("card.type.%s" % String(definition.type))
		var footer: Label = kit._label(footer_text, 13, binding.rarity_color(definition.get("rarity", "common")), HORIZONTAL_ALIGNMENT_CENTER)
		footer.add_theme_font_override("font", L10N.BUTTON_FONT_RESOURCE)
		footer.position = Vector2(15, 316)
		footer.size = Vector2(216, 24)
		preview.add_child(footer)
	binding.juice.add_child(preview)
	binding.card_preview = preview
	var tween: Tween = binding.create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(preview, "scale", Vector2.ONE * preview_scale, 0.14)


func hide_card_preview(host_object: Object) -> void:
	binding = host_object
	if binding.card_preview == null or not is_instance_valid(binding.card_preview):
		binding.card_preview = null
		return
	binding.card_preview.queue_free()
	binding.card_preview = null


func render_tutorial(host_object: Object) -> void:
	binding = host_object
	if binding.tutorial_callout == null:
		return
	var step: Dictionary = binding.tutorial_current_step()
	if binding.screen_name != "battle" or binding.pause_open or binding.service_history_open or step.is_empty() or String(step.get("advance", "")) == "wait":
		binding.tutorial_callout.dismiss()
		return
	var target: String = String(step.get("target", "none"))
	var focus_rect: Rect2 = binding.tutorial_focus_rect(target)
	binding.tutorial_callout.present(step, focus_rect, kit.tweak_float(&"ui.font_scale", 1.0), binding.tutorial_spotlight_rect(target, focus_rect))
