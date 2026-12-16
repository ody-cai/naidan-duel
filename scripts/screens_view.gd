class_name NaidanScreensView
extends RefCounted

## Route selection and run summary (end) screens. Built on the host's
## `screen_layer`; layout helpers, state and callbacks stay on the host.

const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")
const TAVERN := preload("res://scripts/tavern_ui.gd")
const TEAL := Color("#55C6A9")
const CRIMSON := Color("#D95757")
const EMBER := Color("#F3A33C")
const GOLD := Color("#FFD36A")
const CREAM := Color("#F7E9C8")
const MUTED := Color("#BBAF9A")

var host: Object


func render_route(host_object: Object) -> void:
	host = host_object
	host._clear_ui()
	host._add_background(DB.art("kitchen_break"), Color("#AFFFFFFF"))
	host._ensure_shade(Color("#8A100A18"))
	var route_seal: TextureRect = host._texture(DB.art("juice_encounter_seal"))
	route_seal.modulate = Color(1, 1, 1, 0.3)
	host._place(route_seal, Rect2(594, 22, 92, 92))
	host._heading(host.screen_layer, host.t("route.choose_second_course"), 37, CREAM, Rect2(220, 38, 840, 56), HORIZONTAL_ALIGNMENT_CENTER)
	host._place(host._label(host.t("route.description"), 16, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(280, 91, 720, 32))
	host._render_route_card("mold_monarch", Rect2(110, 143, 500, 500), host.t("route.cold_cellar.name"), host.t("route.cold_cellar.description"))
	host._render_route_card("ember_butcher", Rect2(670, 143, 500, 500), host.t("route.smokehouse.name"), host.t("route.smokehouse.description"))
	host._render_pause_overlay()
	host._post_render()


func render_end(host_object: Object) -> void:
	host = host_object
	host._clear_ui()
	host._add_background(DB.art("title_kitchen"), Color("#ADFFFFFF"))
	host._ensure_shade(Color("#7F100A18"))
	var victory: bool = host.run_result == "victory"
	var headline: String = host.t("end.victory.headline" if victory else "end.defeat.headline")
	var color: Color = TEAL if victory else CRIMSON
	var headline_label: Label = host._place_display_on(host.screen_layer, host._display_label(headline, L10N.TITLE_FONT_RESOURCE, 44, Color("#FFE8B4"), HORIZONTAL_ALIGNMENT_CENTER, 8), Rect2(180, 26, 920, 64), 28)
	headline_label.add_theme_color_override("font_outline_color", Color("#1A0A12"))
	headline_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	headline_label.add_theme_constant_override("shadow_offset_y", 4)
	headline_label.add_theme_constant_override("shadow_outline_size", 10)
	if host._motion_full():
		headline_label.material = TAVERN.shine_material(headline_label.size, 4.5)
	if victory:
		host._render_victory_legendary_showcase()
	host._board_on(host.screen_layer, Rect2(30, 136, 382, 550), color, false, "RunLedgerBoard")
	host._heading(host.screen_layer, host.t("end.run_ledger"), 24, CREAM, Rect2(54, 148, 334, 32), HORIZONTAL_ALIGNMENT_CENTER)
	var stars: Control = TAVERN.StarRow.new()
	stars.earned = host._battles_cleared(victory)
	stars.total = 3
	host._place(stars, Rect2(151, 184, 140, 24))
	host._place(host._label(host.player_name, 12, TEAL, HORIZONTAL_ALIGNMENT_CENTER), Rect2(54, 207, 334, 17))
	var score_label: Label = host._place_display_on(host.screen_layer, host._display_label("%d" % host.last_run_score, L10N.NUMBER_FONT_RESOURCE, 48, color, HORIZONTAL_ALIGNMENT_CENTER, 4), Rect2(54, 222, 334, 50), 32)
	score_label.add_theme_color_override("font_shadow_color", Color(color, 0.45))
	score_label.add_theme_constant_override("shadow_outline_size", 12)
	score_label.add_theme_constant_override("shadow_offset_y", 0)
	host._place(host._label(host.t("end.final_score"), 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(54, 274, 334, 20))
	host._reveal_run_result(score_label, stars)
	var route_text: String = host.t("route.cold_cellar.name") if host.selected_route == "mold_monarch" else host.t("route.smokehouse.name") if host.selected_route == "ember_butcher" else host.t("end.route_not_reached")
	var summary: String = host.t("end.summary", {"battles": host._battles_cleared(victory), "precise": host.precise_kills, "ruined": host.overkills, "dishes": host.dishes_cooked, "health": host.player_health, "maximum": host.player_max_health, "cards": host.run_deck.size(), "route": route_text, "streak": host.lifetime.best_streak})
	host._render_end_summary_table(summary, Rect2(68, 300, 306, 214))
	host._place(host._label(host.t("end.local_score_saved"), 12, TEAL, HORIZONTAL_ALIGNMENT_CENTER), Rect2(60, 510, 322, 24))
	var again: Button = host._place_plaque_on(host.screen_layer, host._button(host.t("end.run_again"), host.start_new_run, EMBER), Rect2(64, 548, 314, 52), "plate", GOLD, 18)
	again.add_theme_color_override("font_color", Color("#FFE3A0"))
	host._place_plaque_on(host.screen_layer, host._button(host.t("end.return_title"), host.show_title, TEAL), Rect2(64, 612, 314, 44), "plate", TEAL, 16)

	host._render_leaderboards(Rect2(430, 136, 820, 550), true)
	host._post_render()


## Result reveal: the score ticks up from zero and the earned stars pop in one after another.


func render_route_card(host_object: Object, encounter_id: String, rect: Rect2, route_name: String, description: String) -> void:
	host = host_object
	var encounter: Dictionary = DB.encounter(encounter_id)
	var button: Button = host._button("", func(): host._choose_route(encounter_id), EMBER)
	button.set_meta("juice_kind", "route")
	host._plaque(button, "panel", EMBER if encounter_id == "ember_butcher" else TEAL)
	host._place(button, rect)
	var portrait: TextureRect = host._texture(DB.art(encounter.portrait))
	portrait.position = Vector2(44, 20)
	portrait.size = Vector2(rect.size.x - 88, 310)
	button.add_child(portrait)
	var seal: TextureRect = host._texture(DB.art("juice_encounter_seal"))
	seal.position = Vector2(rect.size.x - 88, 18)
	seal.size = Vector2(62, 62)
	button.add_child(seal)
	var knife: TextureRect = host._texture(DB.art("juice_selection_knife"))
	knife.position = Vector2(18, 312)
	knife.size = Vector2(96, 46)
	knife.rotation = -0.16
	button.add_child(knife)
	var route: Label = host._display_label(route_name, L10N.HEADING_FONT_RESOURCE, 25, EMBER, HORIZONTAL_ALIGNMENT_CENTER, 3)
	route.position = Vector2(20, 333)
	route.size = Vector2(rect.size.x - 40, 38)
	route.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(route)
	var title: Label = host._display_label(host.t(encounter.name_key), L10N.NAME_FONT_RESOURCE, 20, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 2)
	title.position = Vector2(20, 372)
	title.size = Vector2(rect.size.x - 40, 32)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(title)
	var desc: Label = host._label(host.t("route.card_description", {"description": description, "passive": host.t(encounter.passive_key)}), 14, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	desc.position = Vector2(42, 404)
	desc.size = Vector2(rect.size.x - 84, 84)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(desc)


func render_end_summary_table(host_object: Object, summary: String, rect: Rect2) -> void:
	host = host_object
	var table: Control = Control.new()
	table.name = "RunSummaryTable"
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._place(table, rect)

	var rows: PackedStringArray = summary.split("\n", false)
	var row_height: float = rect.size.y / maxf(1.0, float(rows.size()))
	var label_width: float = 170.0
	var column_gap: float = 12.0
	var value_x: float = label_width + column_gap
	for index in range(rows.size()):
		var row: String = String(rows[index])
		var separator: int = row.find("  ")
		var label_text: String = row.strip_edges()
		var value_text: String = ""
		if separator >= 0:
			label_text = row.substr(0, separator).strip_edges()
			value_text = row.substr(separator).strip_edges()

		var row_y: float = index * row_height
		var label: Label = host._label(label_text, 15, MUTED)
		label.name = "Label%d" % index
		host._place_on(table, label, Rect2(0, row_y, label_width, row_height))
		var value: Label = host._label(value_text, 15, MUTED)
		value.name = "Value%d" % index
		host._place_on(table, value, Rect2(value_x, row_y, rect.size.x - value_x, row_height))


func render_victory_legendary_showcase(host_object: Object) -> void:
	host = host_object
	var legendary_ids: Array[String] = []
	for card_id in DB.LEGENDARY_REWARDS:
		if host.claimed_legendary_ids.has(card_id):
			legendary_ids.append(card_id)
	if legendary_ids.is_empty():
		return
	var showcase: Control = Control.new()
	showcase.name = "VictoryLegendaryShowcase"
	showcase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._place(showcase, Rect2(172, 92, 936, 36))
	host._heading(showcase, host.t("end.legendary_service"), 14, GOLD, Rect2(0, 4, 180, 28), HORIZONTAL_ALIGNMENT_CENTER)
	var gap: float = 10.0
	var chip_width: float = (showcase.size.x - 190.0 - gap * float(legendary_ids.size() - 1)) / float(legendary_ids.size())
	for index in range(legendary_ids.size()):
		var card_id: String = legendary_ids[index]
		var definition: Dictionary = DB.card(card_id)
		var x: float = 190.0 + index * (chip_width + gap)
		host._panel_on(showcase, Rect2(x, 0, chip_width, 36), Color(0.03, 0.015, 0.045, 0.92), GOLD, 1, 9)
		host._place_on(showcase, host._texture(DB.art(definition.art)), Rect2(x + 5, 3, 27, 30))
		host._place_on(showcase, host._label(host.t(definition.name_key), 12, CREAM, HORIZONTAL_ALIGNMENT_CENTER), Rect2(x + 36, 5, chip_width - 42, 26))
