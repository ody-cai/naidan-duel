class_name NaidanOverlayView
extends RefCounted

## Battle-side modal overlays: the service history dialog and the pause menu.
## Nodes are added to the host's `screen_layer` exactly as before; state and
## callbacks stay on the host passed to render methods.

const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")
const LEADERBOARD_CLIENT := preload("res://scripts/leaderboard_client.gd")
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

var host: Object


func render_service_history(host_object: Object) -> void:
	host = host_object
	var overlay: Control = Control.new()
	overlay.name = "ServiceHistoryDialog"
	overlay.z_index = 150
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.screen_layer.add_child(overlay)

	host._modal_backdrop(overlay, Color(MODAL_MASK, 0.35), "history")
	if host._presented_modal != "history" and not host.debug_fast:
		overlay.modulate.a = 0.0
		overlay.create_tween().tween_property(overlay, "modulate:a", 1.0, 0.2)

	var dialog_rect: Rect2 = host._centered_safe_modal_rect(Vector2(780, 580))
	host._board_on(overlay, dialog_rect, COPPER, true, "ServiceHistoryBoard")
	host._heading(overlay, host.t("history.heading"), 30, CREAM, Rect2(dialog_rect.position + Vector2(50, 21), Vector2(680, 44)), HORIZONTAL_ALIGNMENT_CENTER)
	host._place_on(overlay, host._label(host.t("history.dialog_summary", {"count": host.history_events.size()}), 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(dialog_rect.position + Vector2(50, 62), Vector2(680, 24)))

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	host._place_on(overlay, header, Rect2(dialog_rect.position + Vector2(42, 94), Vector2(696, 26)))
	var number_header: Label = host._label(host.t("history.column.number"), 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	number_header.custom_minimum_size.x = 34.0
	header.add_child(number_header)
	var source_header: Label = host._label(host.t("history.column.source"), 10, MUTED)
	source_header.custom_minimum_size.x = 150.0
	header.add_child(source_header)
	var event_header: Label = host._label(host.t("history.column.result"), 10, MUTED)
	event_header.custom_minimum_size.x = 176.0
	header.add_child(event_header)
	var target_header: Label = host._label(host.t("history.column.target"), 10, MUTED)
	target_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(target_header)
	var value_header: Label = host._label(host.t("history.column.value"), 10, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	value_header.custom_minimum_size.x = 64.0
	header.add_child(value_header)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "ServiceHistoryScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	host._place_on(overlay, scroll, Rect2(dialog_rect.position + Vector2(42, 122), Vector2(696, 370)))

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "ServiceHistoryRows"
	rows.custom_minimum_size.x = 676.0
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)

	if host.history_events.is_empty():
		var empty: Label = host._label(host.t("history.empty"), 14, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		empty.custom_minimum_size = Vector2(676, 110)
		rows.add_child(empty)
	else:
		for index in range(host.history_events.size()):
			var item: Dictionary = host.history_events[index]
			var item_color: Color = item.get("color", MUTED)
			var row: PanelContainer = PanelContainer.new()
			row.custom_minimum_size = Vector2(676, 54)
			row.tooltip_text = String(item.get("detail", ""))
			row.add_theme_stylebox_override("panel", host._style(Color(0.10, 0.055, 0.13, 0.96), Color(item_color, 0.55), 1, 9))
			rows.add_child(row)

			var columns: HBoxContainer = HBoxContainer.new()
			columns.add_theme_constant_override("separation", 10)
			row.add_child(columns)
			var number: Label = host._label("%02d" % (index + 1), 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
			number.custom_minimum_size.x = 34.0
			columns.add_child(number)
			var source: Label = host._label(String(item.get("source", "")), 12, item_color)
			source.custom_minimum_size.x = 150.0
			source.autowrap_mode = TextServer.AUTOWRAP_OFF
			source.clip_text = true
			source.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			columns.add_child(source)
			var result: Label = host._label(String(item.get("event", "")), 12, item_color)
			result.custom_minimum_size.x = 176.0
			result.autowrap_mode = TextServer.AUTOWRAP_OFF
			result.clip_text = true
			result.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			columns.add_child(result)
			var target: Label = host._label(String(item.get("target", "")), 12, CREAM)
			target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			target.autowrap_mode = TextServer.AUTOWRAP_OFF
			target.clip_text = true
			target.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			columns.add_child(target)
			var amount := int(item.get("value", 0))
			var value: Label = host._label("%+d" % amount if amount != 0 else "—", 12, item_color, HORIZONTAL_ALIGNMENT_RIGHT)
			value.custom_minimum_size.x = 64.0
			columns.add_child(value)
		scroll.set_deferred("scroll_vertical", 1000000)

	var close_button: Button = host._button(host.t("common.done_escape"), host._close_service_history, TEAL)
	close_button.name = "CloseServiceHistoryButton"
	host._place_plaque_on(overlay, close_button, Rect2(dialog_rect.position + Vector2(180, 512), Vector2(420, 48)), "plate", TEAL, 17)
	close_button.call_deferred("grab_focus")


func render_pause(host_object: Object) -> void:
	host = host_object
	if not host.pause_open:
		return
	var overlay: Control = Control.new()
	overlay.name = "PauseOverlay"
	overlay.z_index = PAUSE_MODAL_Z_INDEX
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.screen_layer.add_child(overlay)
	if host.settings_open:
		host._render_settings_overlay(overlay)
		return

	host._modal_backdrop(overlay, Color(MODAL_MASK, 0.45), "pause")
	var start_index: int = overlay.get_child_count()
	var pause_rect: Rect2 = host._centered_safe_modal_rect(Vector2(500, 372))
	host._modal_panel_on(overlay, pause_rect, COPPER)
	host._heading(overlay, host.t("pause.heading"), 38, CREAM, Rect2(pause_rect.position + Vector2(40, 36), Vector2(420, 58)), HORIZONTAL_ALIGNMENT_CENTER)
	host._place_on(overlay, host._label(host.t("pause.resume_hint"), 14, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(pause_rect.position + Vector2(40, 96), Vector2(420, 28)))
	var resign_button: Button = host._button(host.t("pause.resign"), host._resign_run, CRIMSON)
	resign_button.name = "PauseResignButton"
	host._place_plaque_on(overlay, resign_button, Rect2(pause_rect.position + Vector2(70, 168), Vector2(360, 56)), "plate", CRIMSON, 18)
	var pause_settings_button: Button = host._button(host.t("title.settings"), host._open_pause_settings, COPPER)
	pause_settings_button.name = "PauseSettingsButton"
	host._place_plaque_on(overlay, pause_settings_button, Rect2(pause_rect.position + Vector2(70, 240), Vector2(360, 56)), "plate", TAVERN.BRASS, 18)
	host._present_modal(overlay, start_index, "pause")
	host._defer_focus(pause_settings_button)

func render_deck_overlay(host_object: Object) -> void:
	host = host_object
	var overlay: Control = Control.new()
	overlay.name = "DeckOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.screen_layer.add_child(overlay)

	var backdrop: Control = host._modal_backdrop(overlay, Color(0.0, 0.0, 0.0, 0.62), "deck")
	backdrop.name = "DeckOverlayBackdrop"
	if host._presented_modal != "deck" and not host.debug_fast:
		overlay.modulate.a = 0.0
		overlay.create_tween().tween_property(overlay, "modulate:a", 1.0, 0.2)

	var dialog: Panel = host._panel_on(overlay, Rect2(140, 30, 1000, 660), Color(0.035, 0.02, 0.05, 1.0), TEAL, 3, 18)
	dialog.name = "DeckDialogPanel"
	var dialog_board := TAVERN.Board.new()
	dialog_board.accent = TEAL
	dialog_board.hanging = true
	dialog_board.outset = 0.0
	dialog_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.add_child(dialog_board)
	host._heading(overlay, host.t("deck.heading", {"count": host.run_deck.size()}), 27, CREAM, Rect2(176, 45, 928, 42), HORIZONTAL_ALIGNMENT_CENTER)

	var card_scroll: ScrollContainer = ScrollContainer.new()
	card_scroll.name = "DeckCardScroll"
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.follow_focus = true
	card_scroll.clip_contents = true
	host._place_on(overlay, card_scroll, Rect2(174, 92, 932, 218))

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
	for card_index in range(host.run_deck.size()):
		var runtime_card: Dictionary = host.run_deck[card_index]
		var card: Button = host._card_button(runtime_card, card_index, card_width, card_height, true, true)
		card.name = "DeckCard%d" % card_index
		card.custom_minimum_size = Vector2(card_width, card_height)
		card.pivot_offset = Vector2(card_width, card_height) * 0.5
		card_row.add_child(card)

	var counts := {}
	var servings := {}
	for runtime_card in host.run_deck:
		counts[runtime_card.id] = int(counts.get(runtime_card.id, 0)) + 1
		if runtime_card.servings > 0:
			servings[runtime_card.id] = int(servings.get(runtime_card.id, 0)) + runtime_card.servings
	var entries: Array[Dictionary] = []
	for card_id in counts:
		var definition: Dictionary = DB.card(card_id)
		var extra: String = host.t("deck.total_servings", {"count": int(servings[card_id])}) if servings.has(card_id) else ""
		entries.append({
			"sort": host.t(definition.name_key),
			"count": int(counts[card_id]),
			"cost": int(definition.cost),
			"name": host.t(definition.name_key),
			"servings": extra,
			"rules": host.t(definition.text_key),
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary): return String(a.sort) < String(b.sort))
	var summary_scroll: ScrollContainer = ScrollContainer.new()
	summary_scroll.name = "DeckSummaryScroll"
	summary_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	summary_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	summary_scroll.follow_focus = true
	host._place_on(overlay, summary_scroll, Rect2(174, 326, 932, 246))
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
			var heading: HBoxContainer = host._mana_readout(
				str(int(entry_data.cost)), 13, CREAM, 19.0,
				"%d×" % int(entry_data.count),
				" · %s%s" % [String(entry_data.name), String(entry_data.servings)]
			)
			heading.alignment = BoxContainer.ALIGNMENT_BEGIN
			heading.custom_minimum_size = Vector2(444, 25)
			entry.add_child(heading)
			var rules: Label = host._label(String(entry_data.rules), 12, MUTED)
			rules.custom_minimum_size = Vector2(444, 30)
			entry.add_child(rules)
	var close_button: Button = host._button(host.t("deck.back"), func(): host.deck_overlay_open = false; host._render_kitchen(), TEAL)
	close_button.name = "CloseDeckOverlayButton"
	host._place_plaque_on(overlay, close_button, Rect2(430, 596, 420, 50), "plate", TEAL, 17)
	close_button.call_deferred("grab_focus")


func render_settings(host_object: Object, parent: Control = null) -> void:
	host = host_object
	if parent == null:
		parent = host.screen_layer
	var key: String = "pause_settings" if host.pause_open else "settings"
	host._modal_backdrop(parent, Color(MODAL_MASK, 0.3), key)
	var start_index: int = parent.get_child_count()

	var panel_rect: Rect2 = host._centered_safe_modal_rect(Vector2(790, 570))
	host._modal_panel_on(parent, panel_rect, COPPER)
	host._heading(parent, host.t("settings.heading"), 29, CREAM, Rect2(panel_rect.position + Vector2(45, 20), Vector2(700, 44)), HORIZONTAL_ALIGNMENT_CENTER)
	host._place_on(parent, host._label(host.t("settings.description"), 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(panel_rect.position + Vector2(45, 62), Vector2(700, 28)))
	var left_x: float = panel_rect.position.x + 49.0
	var right_x: float = panel_rect.position.x + 411.0
	var width: float = 330.0
	var rows: Array = [
		[left_x, 106, "settings.motion", host.t("settings.motion.%s" % host.motion_mode), host._toggle_motion],
		[left_x, 166, "settings.shake", host._intensity_name(host.shake_intensity), host._cycle_shake],
		[left_x, 226, "settings.flash", host._intensity_name(host.flash_intensity), host._cycle_flash],
		[left_x, 286, "settings.particles", host._intensity_name(host.particle_density), host._cycle_particles],
		[right_x, 106, "settings.sound", host.t("common.off" if host._effective_sound_muted() else "common.on"), host._toggle_sound],
		[right_x, 166, "settings.animation_speed", "%.1f" % host.animation_speed, host._cycle_animation_speed],
		[right_x, 226, "settings.acceleration", host.t("common.on" if host.auto_accelerate else "common.off"), host._toggle_acceleration],
		[right_x, 286, "settings.captions", host.t("common.on" if host.captions_enabled else "common.off"), host._toggle_captions],
	]
	for row: Array in rows:
		host._settings_row(parent, Rect2(row[0], panel_rect.position.y + row[1], width, 49), row[2], row[3], row[4])
	host._place_on(parent, host._label(host.t("settings.minimal_motion_note"), 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(panel_rect.position + Vector2(65, 362), Vector2(660, 48)))
	var done: Button = host._place_plaque_on(parent, host._button(host.t("common.done_escape"), host._close_settings, TEAL), Rect2(panel_rect.position + Vector2(205, 446), Vector2(380, 54)), "plate", TEAL, 18)
	done.name = "CloseSettingsButton"
	host._present_modal(parent, start_index, key)


func render_rules_overlay(host_object: Object) -> void:
	host = host_object
	host._modal_backdrop(host.screen_layer, Color(MODAL_MASK, 0.4), "rules")
	var start_index: int = host.screen_layer.get_child_count()
	host._board_on(host.screen_layer, Rect2(170, 86, 940, 548), TEAL, true, "RulesBoard")
	host._heading(host.screen_layer, host.t("rules.heading"), 30, CREAM, Rect2(210, 108, 860, 46), HORIZONTAL_ALIGNMENT_CENTER)
	var rules: String = host.t("rules.body")
	host._place(host._label(rules, 17, MUTED), Rect2(224, 166, 832, 374))
	host._place_plaque_on(host.screen_layer, host._button(host.t("rules.understood"), func(): host.rules_open = false; host._render_title(), TEAL), Rect2(430, 560, 420, 50), "plate", TEAL, 17)
	host._present_modal(host.screen_layer, start_index, "rules")


func render_leaderboard_overlay(host_object: Object) -> void:
	host = host_object
	host._modal_backdrop(host.screen_layer, Color(MODAL_MASK, 0.62), "leaderboard")
	var start_index: int = host.screen_layer.get_child_count()
	_render_leaderboards(Rect2(150, 50, 980, 610), true, true)
	var done: Button = host._place_plaque_on(host.screen_layer, host._button(host.t("common.done_escape"), host._close_leaderboard, COPPER), Rect2(440, 592, 400, 48), "plate", TAVERN.BRASS, 17)
	done.name = "CloseLeaderboardButton"
	host._present_modal(host.screen_layer, start_index, "leaderboard")


func _render_leaderboards(rect: Rect2, _show_refresh: bool, show_name_edit := false) -> void:
	host._board_on(host.screen_layer, rect, EMBER, host.screen_name == "title", "LeaderboardBoard")
	host._place(host._texture(DB.art("leaderboard_crest")), Rect2(rect.position + Vector2(16, 10), Vector2(78, 78)))
	var heading_width: float = rect.size.x - (500.0 if show_name_edit else 120.0)
	host._heading(host.screen_layer, host.t("leaderboard.heading"), 24, CREAM, Rect2(rect.position + Vector2(102, 18), Vector2(heading_width, 34)), HORIZONTAL_ALIGNMENT_LEFT)
	host._place(host._label(host.t("leaderboard.subheading"), 12, EMBER), Rect2(rect.position + Vector2(104, 50), Vector2(heading_width - 2.0, 22)))
	if show_name_edit:
		host._place(host._label(host.t("leaderboard.chef_name"), 12, TEAL, HORIZONTAL_ALIGNMENT_CENTER), Rect2(rect.position + Vector2(rect.size.x - 320, 12), Vector2(280, 22)))
		var name_input: LineEdit = host._line_edit(host.player_name, host.t("leaderboard.chef_placeholder"))
		name_input.text_submitted.connect(func(value: String):
			host._commit_player_name(value)
			name_input.text = host.player_name
			name_input.release_focus()
		)
		name_input.focus_exited.connect(func():
			host._commit_player_name(name_input.text)
			if is_instance_valid(name_input):
				name_input.text = host.player_name
		)
		host._place(name_input, Rect2(rect.position + Vector2(rect.size.x - 320, 38), Vector2(280, 44)))
		host.chef_name_input = name_input

	var local_rect: Rect2 = Rect2(rect.position + Vector2(24, 94), Vector2(rect.size.x - 48, 270))
	_render_leaderboard_column(host.t("leaderboard.local"), host.local_scores, local_rect, true)
	host._place(host._label(host.t("leaderboard.status.offline"), 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(rect.position + Vector2(18, 378), Vector2(rect.size.x - 36, 24)))
	var rules_note: String = host.t("leaderboard.rules_note")
	if host.screen_name == "end":
		var submission_note_break: int = rules_note.find("\n")
		rules_note = rules_note.substr(submission_note_break + 1) if submission_note_break >= 0 else ""
	if not rules_note.is_empty():
		host._place(host._label(rules_note, 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(rect.position + Vector2(28, 403), Vector2(rect.size.x - 56, 40)))


func _render_leaderboard_column(heading: String, records: Array[Dictionary], rect: Rect2, is_local: bool) -> void:
	host._heading(host.screen_layer, heading, 15, TEAL if is_local else EMBER, Rect2(rect.position, Vector2(rect.size.x, 26)), HORIZONTAL_ALIGNMENT_CENTER)
	host._place(host._label(host.t("leaderboard.columns"), 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(rect.position + Vector2(2, 27), Vector2(rect.size.x - 4, 18)))
	if records.is_empty():
		host._place(host._label(host.t("leaderboard.empty.local"), 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(rect.position + Vector2(8, 82), Vector2(rect.size.x - 16, 82)))
	for index in range(LEADERBOARD_CLIENT.DISPLAY_LIMIT):
		var row_rect: Rect2 = Rect2(rect.position + Vector2(0, 50 + index * 43), Vector2(rect.size.x, 38))
		if index >= records.size():
			host._place(host._label("%d     —" % (index + 1), 12, Color("#6E665A")), row_rect)
			host._place(host._chalk_rule(), Rect2(row_rect.position + Vector2(0, row_rect.size.y + 1), Vector2(row_rect.size.x, 1)))
			continue
		var record: Dictionary = records[index]
		var highlighted: bool = is_local and String(record.get("submission_id", "")) == host.last_run_submission_id
		var local_only: bool = is_local and not bool(record.get("ranked_eligible", true))
		var row_plate: Panel = host._panel(row_rect, Color(0.07, 0.04, 0.05, 0.55) if not highlighted else Color(0.05, 0.16, 0.14, 0.7), TEAL if highlighted else Color(0, 0, 0, 0), 2 if highlighted else 0, 6)
		if highlighted:
			var glow_style := row_plate.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
			glow_style.shadow_color = Color(TEAL, 0.35)
			glow_style.shadow_size = 8
			row_plate.add_theme_stylebox_override("panel", glow_style)
		host._place(host._chalk_rule(), Rect2(row_rect.position + Vector2(0, row_rect.size.y + 1), Vector2(row_rect.size.x, 1)))
		var medal_colors := [GOLD, Color("#DCDCE6"), Color("#D98B4E")]
		var rank_color: Color = medal_colors[index] if index < 3 else EMBER
		host._place(host._set_font(host._label(str(index + 1), 16, rank_color, HORIZONTAL_ALIGNMENT_CENTER), L10N.NUMBER_FONT_RESOURCE), Rect2(row_rect.position + Vector2(4, 1), Vector2(24, 36)))
		var chef_name: String = String(record.get("name", host.t("leaderboard.chef_fallback")))
		if chef_name.length() > 12:
			chef_name = chef_name.substr(0, 11) + "…"
		if local_only:
			chef_name += " *"
		host._place(host._label(chef_name, 12, EMBER if local_only else CREAM), Rect2(row_rect.position + Vector2(32, 1), Vector2(row_rect.size.x - 94, 36)))
		host._place(host._set_font(host._label(str(int(record.get("score", 0))), 15, TEAL if highlighted else CREAM, HORIZONTAL_ALIGNMENT_RIGHT), L10N.NUMBER_FONT_RESOURCE), Rect2(row_rect.position + Vector2(row_rect.size.x - 68, 1), Vector2(62, 36)))


func render_leaderboards(rect: Rect2, show_refresh: bool, show_name_edit := false) -> void:
	_render_leaderboards(rect, show_refresh, show_name_edit)


func render_leaderboard_column(heading: String, records: Array[Dictionary], rect: Rect2, is_local: bool) -> void:
	_render_leaderboard_column(heading, records, rect, is_local)


func show_card_preview(host_object: Object, card_id: String, servings: int, source: Control = null) -> void:
	host = host_object
	if card_id.is_empty() or host.juice == null:
		return
	hide_card_preview(host)
	var definition: Dictionary = DB.card(card_id)
	if definition.is_empty():
		return
	var preview: Panel = Panel.new()
	var preview_screen_rect: Rect2 = host._card_preview_screen_rect(source)
	var preview_rect: Rect2 = host._rect_between_canvas_items(host.screen_layer, host.juice, preview_screen_rect)
	preview.position = preview_rect.position
	preview.size = preview_rect.size
	preview.set_meta("screen_rect", preview_screen_rect)
	preview.pivot_offset = preview.size * 0.5
	var preview_scale: float = host._tweak_float(&"ui.card_preview_scale", 1.0)
	preview.scale = Vector2.ONE * 0.92 * preview_scale
	preview.modulate = Color.WHITE
	preview.z_as_relative = false
	preview.z_index = CARD_PREVIEW_Z_INDEX
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_theme_stylebox_override("panel", host._style(Color(CONTENT_BG, 1.0), host._rarity_color(definition.get("rarity", "common")), 3, 16))
	var preview_trim := TAVERN.CardTrim.new()
	preview_trim.accent = host._rarity_color(definition.get("rarity", "common"))
	preview_trim.rarity = String(definition.get("rarity", "common"))
	preview_trim.art_rect = Rect2(17, 14, 212, 178)
	preview_trim.name_rect = Rect2(12, 219, 222, 32)
	preview_trim.show_jewel = false
	preview_trim.size = preview.size
	var art: TextureRect = host._texture(DB.art(definition.art))
	art.position = Vector2(17, 14)
	art.size = Vector2(212, 178)
	# The trim rides on the art node behind it (show_behind_parent), so it draws over the panel but under
	# the art, cost, name and rules while the preview keeps its art/cost/name child order.
	preview.add_child(art)
	preview_trim.position = -art.position
	preview_trim.show_behind_parent = true
	art.add_child(preview_trim)
	var cost: HBoxContainer = host._mana_readout(str(int(definition.cost)), 20, MANA_BLUE, 26.0)
	cost.position = Vector2(18, 194)
	cost.size = Vector2(210, 24)
	preview.add_child(cost)
	var title: Label = host._display_label(host.t(definition.name_key), L10N.NAME_FONT_RESOURCE, 21, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 2)
	title.position = Vector2(15, 218)
	title.size = Vector2(216, 34)
	preview.add_child(title)
	host._fit_label_width(title, 240.0, 13)
	var rules: Label = host._card_description_label(host.t(definition.text_key), 14)
	rules.position = Vector2(22, 252)
	rules.size = Vector2(202, 63)
	preview.add_child(rules)
	if definition.type == "unit":
		var stats: Control = host._card_stats_footer(int(definition.attack), int(definition.health), host._rarity_color(definition.get("rarity", "common")), 20.0, 13)
		stats.position = Vector2(15, 316)
		stats.size = Vector2(216, 24)
		preview.add_child(stats)
	else:
		var footer_text: String = host.t("card.servings", {"count": servings}) if definition.type == "dish" else host.t("card.type.%s" % String(definition.type))
		var footer: Label = host._label(footer_text, 13, host._rarity_color(definition.get("rarity", "common")), HORIZONTAL_ALIGNMENT_CENTER)
		footer.add_theme_font_override("font", L10N.BUTTON_FONT_RESOURCE)
		footer.position = Vector2(15, 316)
		footer.size = Vector2(216, 24)
		preview.add_child(footer)
	host.juice.add_child(preview)
	host.card_preview = preview
	var tween: Tween = host.create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(preview, "scale", Vector2.ONE * preview_scale, 0.14)


func hide_card_preview(host_object: Object) -> void:
	host = host_object
	if host.card_preview == null or not is_instance_valid(host.card_preview):
		host.card_preview = null
		return
	host.card_preview.queue_free()
	host.card_preview = null


func render_tutorial(host_object: Object) -> void:
	host = host_object
	if host.tutorial_callout == null:
		return
	var step: Dictionary = host._tutorial_current_step()
	if host.screen_name != "battle" or host.pause_open or host.service_history_open or step.is_empty() or String(step.get("advance", "")) == "wait":
		host.tutorial_callout.dismiss()
		return
	var target: String = String(step.get("target", "none"))
	var focus_rect: Rect2 = host._tutorial_focus_rect(target)
	host.tutorial_callout.present(step, focus_rect, host._tweak_float(&"ui.font_scale", 1.0), host._tutorial_spotlight_rect(target, focus_rect))
