class_name NaidanTitleView
extends RefCounted

## Title screen: logo lockup, hanging start sign, secondary plates (local
## scores / settings / continue), quiet footer and the entrance choreography
## hook. Built on the host's `screen_layer`; node names and focus behaviour
## are what the localization and run-save tests rely on.

const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")
const TAVERN := preload("res://scripts/tavern_ui.gd")
const BATTLE_LAYOUT := preload("res://scripts/battle_layout.gd")
const JUICE_PROFILES := preload("res://scripts/card_battle_juice_profiles.gd")
const OpenSourceLicenses := preload("res://scripts/manus/open_source_licenses.gd")
const EMBER := Color("#F3A33C")
const TEAL := Color("#55C6A9")
const COPPER := Color("#C36D32")
const INK := Color("#100A18")

var host: Object


func render(host_object: Object) -> void:
	host = host_object
	host._clear_ui()
	var background: Control = host._add_background(DB.art("title_kitchen"), Color("#DFFFFFFF"))
	var entering: bool = host.last_rendered_screen != "title"
	if entering and host._motion_full():
		host._title_entrance_msec = -1
	# Re-renders during the entrance (e.g. a leaderboard sync) continue the choreography instead of skipping it.
	var animate: bool = host._motion_full() and (host._title_entrance_msec == -1 or Time.get_ticks_msec() - host._title_entrance_msec < 1500)
	# The background node is reused across title re-renders (e.g. opening the
	# settings overlay), so the breathing push-in is started only once.
	if host._motion_full() and background != null and not background.has_meta("drift_started"):
		background.pivot_offset = BATTLE_LAYOUT.DESIGN_SIZE * 0.5
		var drift := background.create_tween().set_loops()
		drift.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		drift.tween_property(background, "scale", Vector2(1.035, 1.035), 9.0)
		drift.tween_property(background, "scale", Vector2.ONE, 9.0)
		background.set_meta("drift_started", true)
	host._ensure_shade(Color("#85100A18"))
	# Candle and hearth light pools painted back over the shade.
	if host._persistent_node("lights") == null:
		for light: Array in [
			[Rect2(470, 60, 310, 190), Color("#FFB45A"), 0.34],
			[Rect2(1030, 170, 150, 170), Color("#FFB04A"), 0.42],
			[Rect2(90, 300, 260, 230), Color("#FF8A2E"), 0.5],
			[Rect2(220, 360, 190, 130), Color("#FF9A3C"), 0.38],
		]:
			var glow := TAVERN.CandleGlow.new()
			glow.color = light[1]
			glow.intensity = light[2]
			glow.animate = host._motion_full()
			host._tag_persistent(glow, "lights")
			host._place(glow, light[0])
	# Soft top and bottom scrims keep the lockup and the footer legible over busy kitchen art.
	host._place(host._vertical_scrim(Color(INK, 0.72), Color(INK, 0.0)), Rect2(0, 0, 1280, 300))
	host._place(host._vertical_scrim(Color(INK, 0.0), Color(INK, 0.78)), Rect2(0, 560, 1280, 160))
	if not host.reduce_motion and host.motion_mode != JUICE_PROFILES.MOTION_MINIMAL and host.particle_density > 0.0 and host._persistent_node("embers") == null:
		var embers := TAVERN.make_embers(Rect2(150, 400, 250, 50), maxi(4, roundi(22 * host.particle_density)))
		host._tag_persistent(embers, "embers")
		host.screen_layer.add_child(embers)
		var motes := TAVERN.make_embers(Rect2(440, 180, 420, 300), maxi(3, roundi(14 * host.particle_density)), Color("#E9D7FF"), 7.0, Vector2(4, 12), Vector2(0.25, 0.6), -1.0)
		motes.spread = 180.0
		host._tag_persistent(motes, "embers")
		host.screen_layer.add_child(motes)

	# Hanging START sign; its chains are a separate node placed before the lockup so they disappear
	# behind the logo while the sign itself stays in front.
	var start_button: Button = host._button(host.t("title.start"), host.start_new_run, EMBER)
	start_button.name = "TitleStartButton"
	start_button.set_meta("juice_preserve_position", true)
	host._plaque(start_button, "sign", TAVERN.BRASS, 26)
	start_button.add_theme_color_override("font_color", Color("#FFE3A0"))
	start_button.position = Vector2(470, 262)
	start_button.size = Vector2(340, 86)
	var chains := TAVERN.SignChains.new()
	chains.target = start_button
	chains.chain_height = 150.0
	host._place(chains, Rect2(start_button.position, start_button.size))
	var sway := TAVERN.SwayDriver.new()
	sway.amplitude = 0.012 if host._motion_full() else 0.0
	sway.initial_swing = 0.05 if animate else 0.0
	start_button.add_child(sway)

	var title: Label = host._label(host.t("title.heading"), 74, Color("#FFE8B4"), HORIZONTAL_ALIGNMENT_CENTER)
	title.name = "TitleHeading"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	host._set_font(title, L10N.TITLE_FONT_RESOURCE)
	title.add_theme_color_override("font_outline_color", Color("#1A0A12"))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.62))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 6)
	title.add_theme_constant_override("shadow_outline_size", 14)
	host._fit_label_width(title, 1040.0, 52)
	host._place(title, Rect2(120, 58, 1040, 104))
	if host._motion_full():
		title.material = TAVERN.shine_material(title.size, 5.5)
	var ribbon_start_index: int = host.screen_layer.get_child_count()
	host._place_title_subtitle(host.t("title.subtitle"), 172.0)
	var ribbon_parts: Array = host.screen_layer.get_children().slice(ribbon_start_index)
	host._place(start_button, Rect2(470, 262, 340, 86))
	host._fit_plaque_text(start_button, 26, 16, 34.0)
	start_button.pivot_offset = Vector2(170, -150)

	# Secondary actions: wooden plates nailed to the front of the counter.
	var plates: Array[Button] = []
	var leaderboard_button: Button = host._button(host.t("title.leaderboard"), host._open_leaderboard, TEAL)
	leaderboard_button.name = "TitleLeaderboardButton"
	plates.append(leaderboard_button)
	var settings_button: Button = host._button(host.t("title.settings"), func(): host.settings_open = true; host._render_current_screen(), COPPER)
	settings_button.name = "TitleSettingsButton"
	plates.append(settings_button)
	for plate_index in range(plates.size()):
		var plate := plates[plate_index]
		host._plaque(plate, "plate", TAVERN.BRASS, 16)
		host._place(plate, Rect2(427 + plate_index * 222, 612, 204, 48))
		host._fit_plaque_text(plate, 16, 11, 26.0)

	# A suspended run adds a wide plate above the two small ones; without a
	# valid save the title screen is unchanged.
	var continue_button: Button = null
	if host.has_resumable_run():
		continue_button = host._button(host.t("title.continue"), host.continue_run, EMBER)
		continue_button.name = "TitleContinueButton"
		host._plaque(continue_button, "plate", TAVERN.BRASS, 16)
		host._place(continue_button, Rect2(427, 556, 426, 48))
		host._fit_plaque_text(continue_button, 16, 12, 28.0)
		continue_button.pivot_offset = Vector2(213, 24)

	var licenses: Button = host._button(host.t("ui.open_source_licenses"), OpenSourceLicenses.open.bind(host), COPPER)
	licenses.name = "OpenSourceLicensesButton"
	licenses.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	host._style_title_quiet(licenses, 12, 6, false)
	host._place(licenses, Rect2(16, 684, 200, 28))
	var hints: Control = host._place_input_hints(Rect2(440, 678, 400, 30))

	var menu_items: Array[Button] = [start_button]
	if continue_button != null:
		menu_items.append(continue_button)
	menu_items.append_array(plates)
	var cursor := TAVERN.SelectionBrackets.new()
	cursor.reduce_motion = not host._motion_full()
	host.screen_layer.add_child(cursor)
	var focus_target: Button = continue_button if continue_button != null else start_button
	cursor.snap_to(focus_target)
	host._title_cursor = cursor
	for item: Button in menu_items:
		item.focus_entered.connect(func():
			if is_instance_valid(cursor):
				cursor.target = item
		)
		item.mouse_entered.connect(func():
			if not item.has_focus() and not (host.leaderboard_open or host.settings_open or host.rules_open):
				item.grab_focus()
		)
	cursor.visible = not (host.leaderboard_open or host.settings_open or host.rules_open)

	if animate:
		host._title_entrance(title, ribbon_parts, start_button, plates, [licenses, hints])

	if host.leaderboard_open:
		host._render_leaderboard_overlay()
	elif host.rules_open:
		host._render_rules_overlay()
	elif host.settings_open:
		host._render_settings_overlay()
	else:
		host._defer_focus(focus_target)
	host._post_render()


## Staggered title entrance: logo drops and settles, the sign swings down on its chains, plates rise.
