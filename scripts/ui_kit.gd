class_name NaidanUiKit
extends RefCounted

## Control-layer toolkit: generic node-construction helpers used by the screen
## components (placement, labels, buttons, panels, boards, plaques, HUD
## plates, mana readouts, focus styling). Components call these through their
## `kit` reference instead of calling back into the game host.
##
## The kit owns no game state. The host injects what the kit cannot know:
##   layer          Control new top-level nodes are placed on (screen layer)
##   tweak_fn       Callable(identifier, fallback) for ui scale/opacity/radius
##   hover_handler  Callable(control, entered) — hover lift/preview/sfx
##   press_handler  Callable(control, pressed) — press squash
##   click_handler  Callable()                — click sfx

const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")
const TAVERN := preload("res://scripts/tavern_ui.gd")

const COPPER := Color("#C36D32")
const EMBER := Color("#F3A33C")
const GOLD := Color("#FFD36A")
const CREAM := Color("#F7E9C8")
const TEAL := Color("#55C6A9")
const MUTED := Color("#BBAF9A")
const CONTENT_BG := Color(0.0, 0.0, 0.0, 0.75)
const HUD_DETAIL_BG := Color(0.02, 0.01, 0.03, 0.86)
const HUD_TEXT_OUTLINE_COLOR := Color(0.02, 0.01, 0.03, 0.94)

var layer: Control
var tweak_fn: Callable = Callable()
var hover_handler: Callable = Callable()
var press_handler: Callable = Callable()
var click_handler: Callable = Callable()


func tweak_float(identifier: StringName, fallback: float) -> float:
	return float(tweak_fn.call(identifier, fallback)) if tweak_fn.is_valid() else fallback


func _emit_hover(control: Control, entered: bool) -> void:
	if hover_handler.is_valid():
		hover_handler.call(control, entered)


func _emit_press(control: Control, pressed: bool) -> void:
	if press_handler.is_valid():
		press_handler.call(control, pressed)


func _place(control: Control, rect: Rect2) -> Control:
	return _place_on(layer, control, rect)


func _place_on(parent: Control, control: Control, rect: Rect2) -> Control:
	control.position = rect.position
	control.size = rect.size
	parent.add_child(control)
	control.pivot_offset = control.size * 0.5
	return control


func _texture(texture: Texture2D, mode := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = mode
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image


# ---------------------------------------------------------------- tavern presentation helpers

## Focus a freshly built control only while it remains visible in the current screen tree.


func _label(text: String, font_size := 20, color := CREAM, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	L10N.apply_font(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", maxi(8, roundi(font_size * tweak_float(&"ui.font_scale", 1.0))))
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _style(color: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.border_width_left = width
	style.border_width_top = width
	style.border_width_right = width
	style.border_width_bottom = width
	var scaled_radius := maxi(0, roundi(radius * tweak_float(&"ui.corner_radius_scale", 1.0)))
	style.corner_radius_top_left = scaled_radius
	style.corner_radius_top_right = scaled_radius
	style.corner_radius_bottom_left = scaled_radius
	style.corner_radius_bottom_right = scaled_radius
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _set_font(control: Control, font: Font) -> Control:
	control.add_theme_font_override("font", font)
	if control is Label and control.has_meta("hud_assigned_size"):
		_fit_hud_label(control as Label)
	return control


func _button(text: String, callback: Callable, accent := COPPER, disabled := false) -> Button:
	var button := Button.new()
	button.text = text
	L10N.apply_font(button)
	button.disabled = disabled
	button.add_theme_font_size_override("font_size", maxi(8, roundi(17 * tweak_float(&"ui.font_scale", 1.0))))
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _style(CONTENT_BG, accent, 2, 10))
	button.add_theme_stylebox_override("hover", _style(CONTENT_BG, EMBER, 3, 10))
	button.add_theme_stylebox_override("pressed", _style(CONTENT_BG, TEAL, 3, 10))
	button.add_theme_stylebox_override("disabled", _style(CONTENT_BG, Color("#665A4C"), 1, 10))
	button.add_theme_stylebox_override("focus", _golden_focus_style(10))
	button.set_meta("juice_kind", "button")
	button.set_meta("juice_accent", accent)
	button.mouse_entered.connect(func(): _emit_hover(button, true))
	button.mouse_exited.connect(func(): _emit_hover(button, false))
	button.focus_entered.connect(func(): _emit_hover(button, true))
	button.focus_exited.connect(func(): _emit_hover(button, false))
	button.button_down.connect(func(): _emit_press(button, true))
	button.button_up.connect(func(): _emit_press(button, false))
	button.pressed.connect(func():
		if click_handler.is_valid():
			click_handler.call()
		callback.call()
	)
	return button


func _heading(parent: Control, text: String, font_size: int, color: Color, rect: Rect2, alignment := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	return _place_display_on(parent, _display_label(text, L10N.HEADING_FONT_RESOURCE, font_size, color, alignment), rect, maxi(10, font_size - 10))


## Swap a label/button onto a display face and re-measure fitted HUD text with the new metrics.


func _display_label(text: String, font: Font, font_size: int, color: Color, alignment := HORIZONTAL_ALIGNMENT_CENTER, outline_size := 3) -> Label:
	var label := _label(text, font_size, color, alignment)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_font_override("font", font)
	if outline_size > 0:
		label.add_theme_color_override("font_outline_color", HUD_TEXT_OUTLINE_COLOR)
		label.add_theme_constant_override("outline_size", outline_size)
	return label


func _place_display_on(parent: Control, label: Label, rect: Rect2, minimum_font_size := 10) -> Label:
	_place_on(parent, label, rect)
	_fit_label_width(label, rect.size.x + 24.0, minimum_font_size)
	return label


func _board_on(parent: Control, rect: Rect2, accent := TAVERN.BRASS, hanging := false, node_name := "TavernBoard") -> Control:
	var board := TAVERN.Board.new()
	board.name = node_name
	board.accent = accent
	board.hanging = hanging
	board.seed_value = TAVERN.seed_from(node_name + str(rect.size))
	_place_on(parent, board, rect)
	return board


## Blurred, vignetted dim behind a modal; fades in only when the modal first appears.


func _plank_on(parent: Control, rect: Rect2, variant := "sign", accent := TAVERN.BRASS, node_name := "TavernPlank") -> Control:
	var plank := TAVERN.Plaque.new()
	plank.name = node_name
	plank.variant = variant
	plank.accent = accent
	plank.notch = 12.0 if variant == "sign" else 8.0
	plank.seed_value = TAVERN.seed_from(node_name)
	plank.show_behind_parent = false
	_place_on(parent, plank, rect)
	plank.set_anchors_preset(Control.PRESET_TOP_LEFT)
	plank.position = rect.position
	plank.size = rect.size
	return plank


func _panel(rect: Rect2, color := CONTENT_BG, border := COPPER, width := 2, radius := 14) -> Panel:
	return _panel_on(layer, rect, color, border, width, radius)


func _panel_on(parent: Control, rect: Rect2, color := CONTENT_BG, border := COPPER, width := 2, radius := 14) -> Panel:
	var panel := Panel.new()
	var panel_color: Color = color
	if panel_color == CONTENT_BG:
		panel_color.a = tweak_float(&"ui.panel_opacity", CONTENT_BG.a)
	panel.add_theme_stylebox_override("panel", _style(panel_color, border, width, radius))
	_place_on(parent, panel, rect)
	return panel


func _plaque(button: Button, variant := "plate", accent := TAVERN.BRASS, font_size := 17, chain_height := 0.0) -> Button:
	_make_button_chromeless(button)
	var plaque := TAVERN.Plaque.new()
	plaque.variant = variant
	plaque.accent = accent
	plaque.chain_height = chain_height
	plaque.notch = 12.0 if variant == "sign" else 6.0 if variant in ["chip", "row"] else 8.0
	plaque.seed_value = TAVERN.seed_from(button.name + button.text + variant)
	button.add_child(plaque)
	button.add_theme_font_override("font", L10N.HEADING_FONT_RESOURCE)
	button.add_theme_font_size_override("font_size", maxi(8, roundi(font_size * tweak_float(&"ui.font_scale", 1.0))))
	button.add_theme_color_override("font_color", CREAM)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color("#FFF0C4"))
	button.add_theme_color_override("font_disabled_color", Color(MUTED, 0.5))
	button.add_theme_color_override("font_outline_color", Color("#120704"))
	button.add_theme_constant_override("outline_size", 5 if variant == "sign" else 4)
	button.set_meta("tavern_plaque", variant)
	return button


func _place_plaque_on(parent: Control, button: Button, rect: Rect2, variant := "plate", accent := TAVERN.BRASS, font_size := 17) -> Button:
	_plaque(button, variant, accent, font_size)
	_place_on(parent, button, rect)
	_fit_plaque_text(button, font_size, maxi(9, font_size - 6))
	return button


## Static wooden plank/banner (not a button) used for headers such as the kitchen banner.


func _hud_readability_plate_on(parent: Control, rect: Rect2, accent: Color, node_name: String, radius := 8) -> Panel:
	var plate := Panel.new()
	plate.name = node_name
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", _style(HUD_DETAIL_BG, Color(accent, 0.58), 1, radius))
	_place_on(parent, plate, rect)
	return plate


func _place_hud_label_on(parent: Control, text: String, preferred_font_size: int, minimum_font_size: int, color: Color, rect: Rect2, node_name: String, alignment := HORIZONTAL_ALIGNMENT_CENTER, outline_size := 2) -> Label:
	var label := _hud_label(text, preferred_font_size, minimum_font_size, color, alignment, outline_size)
	label.name = node_name
	label.set_meta("hud_assigned_size", rect.size)
	_place_on(parent, label, rect)
	_fit_hud_label(label)
	return label


func _mana_readout(value_text: String, font_size: int, color: Color, icon_size: float, prefix_text := "", suffix_text := "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "ManaReadout"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.clip_contents = true
	if not prefix_text.is_empty():
		var prefix := _hud_label(prefix_text, font_size, maxi(9, font_size - 6), color, HORIZONTAL_ALIGNMENT_LEFT, 2)
		prefix.name = "ManaPrefix"
		prefix.add_theme_font_override("font", L10N.HEADING_FONT_RESOURCE)
		_set_hud_intrinsic_minimum(prefix, icon_size)
		row.add_child(prefix)
	var crystal := _texture(DB.art("juice_mana_burner"))
	crystal.name = "ManaCrystalIcon"
	crystal.custom_minimum_size = Vector2.ONE * icon_size
	row.add_child(crystal)
	if not value_text.is_empty():
		var value := _hud_label(value_text, font_size + 2, maxi(9, font_size - 6), color, HORIZONTAL_ALIGNMENT_LEFT, 2)
		value.name = "ManaValue"
		value.add_theme_font_override("font", L10N.NUMBER_FONT_RESOURCE)
		_set_hud_intrinsic_minimum(value, icon_size)
		row.add_child(value)
	if not suffix_text.is_empty():
		var suffix := _hud_label(suffix_text, font_size, maxi(9, font_size - 6), color, HORIZONTAL_ALIGNMENT_LEFT, 2)
		suffix.name = "ManaSuffix"
		_set_hud_intrinsic_minimum(suffix, icon_size)
		row.add_child(suffix)
	return row


func _chalk_rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = Color(CREAM, 0.1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


## Subtitle ribbon: tracked display caps flanked by hairlines and diamond studs (no manual spaces).


func _vertical_scrim(top: Color, bottom: Color) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, top)
	gradient.set_color(1, bottom)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 64
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _hud_label(text: String, preferred_font_size: int, minimum_font_size: int, color: Color, alignment := HORIZONTAL_ALIGNMENT_CENTER, outline_size := 2) -> Label:
	var label := _label(text, preferred_font_size, color, alignment)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.max_lines_visible = 1
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_outline_color", HUD_TEXT_OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", outline_size)
	label.set_meta("hud_preferred_font_size", label.get_theme_font_size("font_size"))
	label.set_meta("hud_minimum_font_size", maxi(8, minimum_font_size))
	label.set_meta("hud_outline_size", outline_size)
	return label


func _fit_hud_label(label: Label) -> void:
	var preferred_size := int(label.get_meta("hud_preferred_font_size", label.get_theme_font_size("font_size")))
	var minimum_size := mini(preferred_size, int(label.get_meta("hud_minimum_font_size", 8)))
	var outline_size := int(label.get_meta("hud_outline_size", 0))
	var assigned_size: Vector2 = label.get_meta("hud_assigned_size", label.size)
	var available_width := maxf(1.0, assigned_size.x - float(outline_size * 2 + 2))
	var available_height := maxf(1.0, assigned_size.y - float(outline_size * 2 + 2))
	var font := label.get_theme_font("font")
	var resolved_size := preferred_size
	while resolved_size > minimum_size:
		var text_size := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, resolved_size)
		if text_size.x <= available_width and font.get_height(resolved_size) <= available_height:
			break
		resolved_size -= 1
	label.add_theme_font_size_override("font_size", resolved_size)
	label.size = assigned_size
	var resolved_text_size := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, resolved_size)
	label.set_meta("hud_resolved_font_size", resolved_size)
	label.set_meta(
		"hud_text_fits",
		resolved_text_size.x <= available_width and font.get_height(resolved_size) <= available_height
	)


func _set_hud_intrinsic_minimum(label: Label, minimum_height := 0.0) -> void:
	var font_size := label.get_theme_font_size("font_size")
	var outline_size := int(label.get_meta("hud_outline_size", 0))
	var text_size := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	label.custom_minimum_size = Vector2(
		ceilf(text_size.x) + float(outline_size * 2 + 2),
		maxf(minimum_height, ceilf(label.get_theme_font("font").get_height(font_size)) + float(outline_size * 2))
	)


func _fit_label_width(label: Label, available_width: float, minimum_font_size: int) -> void:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	while font_size > minimum_font_size and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x > available_width - 24.0:
		font_size -= 1
	label.add_theme_font_size_override("font_size", font_size)


func _fit_plaque_text(button: Button, preferred_font_size: int, minimum_font_size: int, horizontal_padding := 22.0) -> void:
	var font := button.get_theme_font("font")
	var resolved := maxi(8, roundi(preferred_font_size * tweak_float(&"ui.font_scale", 1.0)))
	var available := maxf(1.0, button.size.x - horizontal_padding * 2.0)
	while resolved > minimum_font_size and font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, resolved).x > available:
		resolved -= 1
	button.clip_text = true
	button.add_theme_font_size_override("font_size", resolved)


func _make_button_chromeless(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _golden_focus_style(radius: int, background_opacity := 0.90) -> StyleBoxFlat:
	var style := _style(Color(0.16, 0.105, 0.045, background_opacity), Color.TRANSPARENT, 0, radius)
	style.shadow_color = Color(GOLD, 0.44)
	style.shadow_size = 7
	style.shadow_offset = Vector2.ZERO
	return style
