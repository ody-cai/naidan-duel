class_name NaidanOverlayView
extends RefCounted

## Battle-side modal overlays: the service history dialog and the pause menu.
## Nodes are added to the host's `screen_layer` exactly as before; state and
## callbacks stay on the host passed to render methods.

const L10N := preload("res://scripts/localization.gd")
const TAVERN := preload("res://scripts/tavern_ui.gd")
const COPPER := Color("#C36D32")
const CREAM := Color("#F7E9C8")
const TEAL := Color("#55C6A9")
const CRIMSON := Color("#D95757")
const MUTED := Color("#BBAF9A")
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
