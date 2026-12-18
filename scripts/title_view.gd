class_name NaidanTitleView
extends Node

## Title screen: logo lockup, hanging start sign, secondary plates (local
## scores / settings / continue), quiet footer and the entrance choreography
## hook. Built on the host's `screen_layer`; node names and focus behaviour
## are what the localization and run-save tests rely on.

const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")
const TAVERN := preload("res://scripts/tavern_ui.gd")
const BATTLE_LAYOUT := preload("res://scripts/battle_layout.gd")
const JUICE_PROFILES := preload("res://scripts/card_battle_juice_profiles.gd")
const DIFFICULTY := preload("res://scripts/difficulty.gd")
const OpenSourceLicenses := preload("res://scripts/manus/open_source_licenses.gd")
const EMBER := Color("#F3A33C")
const TEAL := Color("#55C6A9")
const COPPER := Color("#C36D32")
const INK := Color("#100A18")
const MUTED := Color("#BBAF9A")

var binding: Object
var kit: Object
var _difficulty_caption: Label
var _difficulty_hint: Label
var _difficulty_chips := {}


func render(host_object: Object) -> void:
	binding = host_object
	_difficulty_caption = null
	_difficulty_hint = null
	_difficulty_chips.clear()
	binding.clear_ui()
	var background: Control = binding.add_background(DB.art("title_kitchen"), Color("#DFFFFFFF"))
	var entering: bool = binding.last_rendered_screen != "title"
	if entering and binding.motion_full():
		binding.title_entrance_msec = -1
	# Re-renders during the entrance (e.g. a leaderboard sync) continue the choreography instead of skipping it.
	var animate: bool = binding.motion_full() and (binding.title_entrance_msec == -1 or Time.get_ticks_msec() - binding.title_entrance_msec < 1500)
	# The background node is reused across title re-renders (e.g. opening the
	# settings overlay), so the breathing push-in is started only once.
	if binding.motion_full() and background != null and not background.has_meta("drift_started"):
		background.pivot_offset = BATTLE_LAYOUT.DESIGN_SIZE * 0.5
		var drift := background.create_tween().set_loops()
		drift.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		drift.tween_property(background, "scale", Vector2(1.035, 1.035), 9.0)
		drift.tween_property(background, "scale", Vector2.ONE, 9.0)
		background.set_meta("drift_started", true)
	binding.ensure_shade(Color("#85100A18"))
	# Candle and hearth light pools painted back over the shade.
	if binding.persistent_node("lights") == null:
		for light: Array in [
			[Rect2(470, 60, 310, 190), Color("#FFB45A"), 0.34],
			[Rect2(1030, 170, 150, 170), Color("#FFB04A"), 0.42],
			[Rect2(90, 300, 260, 230), Color("#FF8A2E"), 0.5],
			[Rect2(220, 360, 190, 130), Color("#FF9A3C"), 0.38],
		]:
			var glow := TAVERN.CandleGlow.new()
			glow.color = light[1]
			glow.intensity = light[2]
			glow.animate = binding.motion_full()
			binding.tag_persistent(glow, "lights")
			kit._place(glow, light[0])
	# Soft top and bottom scrims keep the lockup and the footer legible over busy kitchen art.
	kit._place(kit._vertical_scrim(Color(INK, 0.72), Color(INK, 0.0)), Rect2(0, 0, 1280, 300))
	kit._place(kit._vertical_scrim(Color(INK, 0.0), Color(INK, 0.78)), Rect2(0, 560, 1280, 160))
	if not binding.reduce_motion and binding.motion_mode != JUICE_PROFILES.MOTION_MINIMAL and binding.particle_density > 0.0 and binding.persistent_node("embers") == null:
		var embers := TAVERN.make_embers(Rect2(150, 400, 250, 50), maxi(4, roundi(22 * binding.particle_density)))
		binding.tag_persistent(embers, "embers")
		binding.screen_layer.add_child(embers)
		var motes := TAVERN.make_embers(Rect2(440, 180, 420, 300), maxi(3, roundi(14 * binding.particle_density)), Color("#E9D7FF"), 7.0, Vector2(4, 12), Vector2(0.25, 0.6), -1.0)
		motes.spread = 180.0
		binding.tag_persistent(motes, "embers")
		binding.screen_layer.add_child(motes)

	# Hanging START sign; its chains are a separate node placed before the lockup so they disappear
	# behind the logo while the sign itself stays in front.
	var start_button: Button = kit._button(binding.t("title.start"), binding.start_new_run, EMBER)
	start_button.name = "TitleStartButton"
	start_button.set_meta("juice_preserve_position", true)
	kit._plaque(start_button, "sign", TAVERN.BRASS, 26)
	start_button.add_theme_color_override("font_color", Color("#FFE3A0"))
	start_button.position = Vector2(470, 262)
	start_button.size = Vector2(340, 86)
	var chains := TAVERN.SignChains.new()
	chains.target = start_button
	chains.chain_height = 150.0
	kit._place(chains, Rect2(start_button.position, start_button.size))
	var sway := TAVERN.SwayDriver.new()
	sway.amplitude = 0.012 if binding.motion_full() else 0.0
	sway.initial_swing = 0.05 if animate else 0.0
	start_button.add_child(sway)

	var title: Label = kit._label(binding.t("title.heading"), 74, Color("#FFE8B4"), HORIZONTAL_ALIGNMENT_CENTER)
	title.name = "TitleHeading"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	kit._set_font(title, L10N.TITLE_FONT_RESOURCE)
	title.add_theme_color_override("font_outline_color", Color("#1A0A12"))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.62))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 6)
	title.add_theme_constant_override("shadow_outline_size", 14)
	kit._fit_label_width(title, 1040.0, 52)
	kit._place(title, Rect2(120, 58, 1040, 104))
	if binding.motion_full():
		title.material = TAVERN.shine_material(title.size, 5.5)
	var ribbon_start_index: int = binding.screen_layer.get_child_count()
	binding.place_title_subtitle(binding.t("title.subtitle"), 172.0)
	var ribbon_parts: Array = binding.screen_layer.get_children().slice(ribbon_start_index)
	kit._place(start_button, Rect2(470, 262, 340, 86))
	kit._fit_plaque_text(start_button, 26, 16, 34.0)
	start_button.pivot_offset = Vector2(170, -150)

	# Difficulty selector hangs in the open space under the START sign:
	# caption, three wooden chips and a one-line summary of the chosen preset.
	var difficulty_chips: Array[Button] = []
	_difficulty_caption = kit._heading(binding.screen_layer, "", 19, Color("#FFE8B4"), Rect2(340, 388, 600, 30), HORIZONTAL_ALIGNMENT_CENTER)
	_difficulty_caption.name = "TitleDifficultyCaption"
	_difficulty_caption.add_theme_color_override("font_outline_color", Color("#160B16"))
	_difficulty_caption.add_theme_constant_override("outline_size", 6)
	var chip_width := 138.0
	var chip_gap := 18.0
	var chip_x := (BATTLE_LAYOUT.DESIGN_SIZE.x - (chip_width * DIFFICULTY.ORDER.size() + chip_gap * (DIFFICULTY.ORDER.size() - 1))) * 0.5
	for difficulty_index in range(DIFFICULTY.ORDER.size()):
		var mode: String = DIFFICULTY.ORDER[difficulty_index]
		var chip: Button = kit._button(binding.t(DIFFICULTY.label_key(mode)), Callable(self, "_select_difficulty").bind(mode), TAVERN.BRASS)
		chip.name = "TitleDifficulty%sButton" % mode.capitalize()
		kit._plaque(chip, "plate", Color("#5E4636"), 16)
		kit._place(chip, Rect2(chip_x + difficulty_index * (chip_width + chip_gap), 426, chip_width, 42))
		kit._fit_plaque_text(chip, 16, 12, 18.0)
		chip.set_meta("difficulty_mode", mode)
		difficulty_chips.append(chip)
		_difficulty_chips[mode] = chip
	kit._panel_on(binding.screen_layer, Rect2(310, 472, 660, 28), Color(0.04, 0.02, 0.05, 0.62), Color(TAVERN.BRASS, 0.4), 1, 12)
	_difficulty_hint = kit._label("", 14, Color("#F3E3C4"), HORIZONTAL_ALIGNMENT_CENTER)
	_difficulty_hint.name = "TitleDifficultyHint"
	_difficulty_hint.add_theme_color_override("font_outline_color", Color("#160B16"))
	_difficulty_hint.add_theme_constant_override("outline_size", 5)
	kit._place(_difficulty_hint, Rect2(240, 474, 800, 24))
	_refresh_difficulty_ui()

	# Secondary actions: wooden plates nailed to the front of the counter.
	var plates: Array[Button] = []
	var leaderboard_button: Button = kit._button(binding.t("title.leaderboard"), binding.open_leaderboard, TEAL)
	leaderboard_button.name = "TitleLeaderboardButton"
	plates.append(leaderboard_button)
	var settings_button: Button = kit._button(binding.t("title.settings"), func(): binding.settings_open = true; binding.render_current_screen(), COPPER)
	settings_button.name = "TitleSettingsButton"
	plates.append(settings_button)
	for plate_index in range(plates.size()):
		var plate := plates[plate_index]
		kit._plaque(plate, "plate", TAVERN.BRASS, 16)
		kit._place(plate, Rect2(427 + plate_index * 222, 612, 204, 48))
		kit._fit_plaque_text(plate, 16, 11, 26.0)

	# A suspended run adds a wide plate above the two small ones; without a
	# valid save the title screen is unchanged.
	var continue_button: Button = null
	if binding.has_resumable_run():
		continue_button = kit._button(binding.t("title.continue"), binding.continue_run, EMBER)
		continue_button.name = "TitleContinueButton"
		kit._plaque(continue_button, "plate", TAVERN.BRASS, 16)
		kit._place(continue_button, Rect2(427, 556, 426, 48))
		kit._fit_plaque_text(continue_button, 16, 12, 28.0)
		continue_button.pivot_offset = Vector2(213, 24)

	var licenses: Button = kit._button(binding.t("ui.open_source_licenses"), OpenSourceLicenses.open.bind(self), COPPER)
	licenses.name = "OpenSourceLicensesButton"
	licenses.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	binding.style_title_quiet(licenses, 12, 6, false)
	kit._place(licenses, Rect2(16, 684, 200, 28))
	var hints: Control = binding.place_input_hints(Rect2(440, 678, 400, 30))
	var pack_status: Label = kit._label(binding.pack_status_text(), 12, Color("#CBB99C"), HORIZONTAL_ALIGNMENT_RIGHT)
	pack_status.name = "TitlePackStatus"
	kit._place(pack_status, Rect2(856, 686, 408, 22))
	if pack_status.text.is_empty():
		pack_status.hide()

	var menu_items: Array[Button] = [start_button]
	if continue_button != null:
		menu_items.append(continue_button)
	menu_items.append_array(difficulty_chips)
	menu_items.append_array(plates)
	var cursor := TAVERN.SelectionBrackets.new()
	cursor.reduce_motion = not binding.motion_full()
	binding.screen_layer.add_child(cursor)
	var focus_target: Button = continue_button if continue_button != null else start_button
	cursor.snap_to(focus_target)
	binding.title_cursor = cursor
	for item: Button in menu_items:
		item.focus_entered.connect(func():
			if is_instance_valid(cursor):
				cursor.target = item
		)
		item.mouse_entered.connect(func():
			if not item.has_focus() and not (binding.leaderboard_open or binding.settings_open or binding.rules_open):
				item.grab_focus()
		)
	cursor.visible = not (binding.leaderboard_open or binding.settings_open or binding.rules_open)

	if animate:
		binding.title_entrance(title, ribbon_parts, start_button, plates, [licenses, hints])

	if binding.leaderboard_open:
		binding.render_leaderboard_overlay()
	elif binding.rules_open:
		binding.render_rules_overlay()
	elif binding.settings_open:
		binding.render_settings_overlay()
	else:
		binding.defer_focus(focus_target)
	binding.post_render()


## Staggered title entrance: logo drops and settles, the sign swings down on its chains, plates rise.


func _select_difficulty(mode: String) -> void:
	binding.set_difficulty(mode)
	_refresh_difficulty_ui()


## Repaints the difficulty row in place so selecting a preset keeps focus on
## the chip that was pressed instead of rebuilding the whole title screen.
func _refresh_difficulty_ui() -> void:
	var current: String = DIFFICULTY.normalize(String(binding.difficulty))
	if _difficulty_caption != null and is_instance_valid(_difficulty_caption):
		_difficulty_caption.text = binding.t("difficulty.current", {"mode": binding.t(DIFFICULTY.label_key(current))})
	if _difficulty_hint != null and is_instance_valid(_difficulty_hint):
		_difficulty_hint.text = "%s · %s" % [
			binding.t(DIFFICULTY.hint_key(current)),
			binding.t("difficulty.opening_hand", {"count": binding.opening_hand_size()}),
		]
	for mode: String in _difficulty_chips:
		var chip: Button = _difficulty_chips[mode]
		if chip == null or not is_instance_valid(chip):
			continue
		var selected: bool = mode == current
		chip.set_meta("difficulty_selected", selected)
		chip.add_theme_color_override("font_color", Color("#FFF0C4") if selected else Color("#E8DAC0"))
		chip.add_theme_color_override("font_hover_color", Color("#FFF0C4"))
		chip.add_theme_color_override("font_focus_color", Color("#FFF0C4"))
		chip.modulate = Color.WHITE if selected else Color(1, 1, 1, 0.9)
		var plaque := chip.get_node_or_null("TavernPlaque")
		if plaque != null:
			plaque.accent = TAVERN.EMBER if selected else Color("#5E4636")
			plaque.queue_redraw()
