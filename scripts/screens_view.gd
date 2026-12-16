class_name NaidanScreensView
extends Node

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

var binding: Object
var kit: Object


func render_route(host_object: Object) -> void:
	binding = host_object
	binding.clear_ui()
	binding.add_background(DB.art("kitchen_break"), Color("#AFFFFFFF"))
	binding.ensure_shade(Color("#8A100A18"))
	var route_seal: TextureRect = kit._texture(DB.art("juice_encounter_seal"))
	route_seal.modulate = Color(1, 1, 1, 0.3)
	kit._place(route_seal, Rect2(594, 22, 92, 92))
	kit._heading(binding.screen_layer, binding.t("route.choose_second_course"), 37, CREAM, Rect2(220, 38, 840, 56), HORIZONTAL_ALIGNMENT_CENTER)
	kit._place(kit._label(binding.t("route.description"), 16, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(280, 91, 720, 32))
	binding.render_route_card("mold_monarch", Rect2(110, 143, 500, 500), binding.t("route.cold_cellar.name"), binding.t("route.cold_cellar.description"))
	binding.render_route_card("ember_butcher", Rect2(670, 143, 500, 500), binding.t("route.smokehouse.name"), binding.t("route.smokehouse.description"))
	binding.render_pause_overlay()
	binding.post_render()


func render_end(host_object: Object) -> void:
	binding = host_object
	binding.clear_ui()
	binding.add_background(DB.art("title_kitchen"), Color("#ADFFFFFF"))
	binding.ensure_shade(Color("#7F100A18"))
	var victory: bool = binding.run_result == "victory"
	var headline: String = binding.t("end.victory.headline" if victory else "end.defeat.headline")
	var color: Color = TEAL if victory else CRIMSON
	var headline_label: Label = kit._place_display_on(binding.screen_layer, kit._display_label(headline, L10N.TITLE_FONT_RESOURCE, 44, Color("#FFE8B4"), HORIZONTAL_ALIGNMENT_CENTER, 8), Rect2(180, 26, 920, 64), 28)
	headline_label.add_theme_color_override("font_outline_color", Color("#1A0A12"))
	headline_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	headline_label.add_theme_constant_override("shadow_offset_y", 4)
	headline_label.add_theme_constant_override("shadow_outline_size", 10)
	if binding.motion_full():
		headline_label.material = TAVERN.shine_material(headline_label.size, 4.5)
	if victory:
		binding.render_victory_legendary_showcase()
	kit._board_on(binding.screen_layer, Rect2(30, 136, 382, 550), color, false, "RunLedgerBoard")
	kit._heading(binding.screen_layer, binding.t("end.run_ledger"), 24, CREAM, Rect2(54, 148, 334, 32), HORIZONTAL_ALIGNMENT_CENTER)
	var stars: Control = TAVERN.StarRow.new()
	stars.earned = binding.battles_cleared(victory)
	stars.total = 3
	kit._place(stars, Rect2(151, 184, 140, 24))
	kit._place(kit._label(binding.player_name, 12, TEAL, HORIZONTAL_ALIGNMENT_CENTER), Rect2(54, 207, 334, 17))
	var score_label: Label = kit._place_display_on(binding.screen_layer, kit._display_label("%d" % binding.last_run_score, L10N.NUMBER_FONT_RESOURCE, 48, color, HORIZONTAL_ALIGNMENT_CENTER, 4), Rect2(54, 222, 334, 50), 32)
	score_label.add_theme_color_override("font_shadow_color", Color(color, 0.45))
	score_label.add_theme_constant_override("shadow_outline_size", 12)
	score_label.add_theme_constant_override("shadow_offset_y", 0)
	kit._place(kit._label(binding.t("end.final_score"), 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(54, 274, 334, 20))
	binding.reveal_run_result(score_label, stars)
	var route_text: String = binding.t("route.cold_cellar.name") if binding.selected_route == "mold_monarch" else binding.t("route.smokehouse.name") if binding.selected_route == "ember_butcher" else binding.t("end.route_not_reached")
	var summary: String = binding.t("end.summary", {"battles": binding.battles_cleared(victory), "precise": binding.precise_kills, "ruined": binding.overkills, "dishes": binding.dishes_cooked, "health": binding.player_health, "maximum": binding.player_max_health, "cards": binding.run_deck.size(), "route": route_text, "streak": binding.lifetime.best_streak})
	binding.render_end_summary_table(summary, Rect2(68, 300, 306, 214))
	kit._place(kit._label(binding.t("end.local_score_saved"), 12, TEAL, HORIZONTAL_ALIGNMENT_CENTER), Rect2(60, 510, 322, 24))
	var again: Button = kit._place_plaque_on(binding.screen_layer, kit._button(binding.t("end.run_again"), binding.start_new_run, EMBER), Rect2(64, 548, 314, 52), "plate", GOLD, 18)
	again.add_theme_color_override("font_color", Color("#FFE3A0"))
	kit._place_plaque_on(binding.screen_layer, kit._button(binding.t("end.return_title"), binding.show_title, TEAL), Rect2(64, 612, 314, 44), "plate", TEAL, 16)

	binding.render_leaderboards(Rect2(430, 136, 820, 550), true)
	binding.post_render()


## Result reveal: the score ticks up from zero and the earned stars pop in one after another.


func render_route_card(host_object: Object, encounter_id: String, rect: Rect2, route_name: String, description: String) -> void:
	binding = host_object
	var encounter: Dictionary = DB.encounter(encounter_id)
	var button: Button = kit._button("", func(): binding.choose_route(encounter_id), EMBER)
	button.set_meta("juice_kind", "route")
	kit._plaque(button, "panel", EMBER if encounter_id == "ember_butcher" else TEAL)
	kit._place(button, rect)
	var portrait: TextureRect = kit._texture(DB.art(encounter.portrait))
	portrait.position = Vector2(44, 20)
	portrait.size = Vector2(rect.size.x - 88, 310)
	button.add_child(portrait)
	var seal: TextureRect = kit._texture(DB.art("juice_encounter_seal"))
	seal.position = Vector2(rect.size.x - 88, 18)
	seal.size = Vector2(62, 62)
	button.add_child(seal)
	var knife: TextureRect = kit._texture(DB.art("juice_selection_knife"))
	knife.position = Vector2(18, 312)
	knife.size = Vector2(96, 46)
	knife.rotation = -0.16
	button.add_child(knife)
	var route: Label = kit._display_label(route_name, L10N.HEADING_FONT_RESOURCE, 25, EMBER, HORIZONTAL_ALIGNMENT_CENTER, 3)
	route.position = Vector2(20, 333)
	route.size = Vector2(rect.size.x - 40, 38)
	route.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(route)
	var title: Label = kit._display_label(binding.t(encounter.name_key), L10N.NAME_FONT_RESOURCE, 20, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 2)
	title.position = Vector2(20, 372)
	title.size = Vector2(rect.size.x - 40, 32)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(title)
	var desc: Label = kit._label(binding.t("route.card_description", {"description": description, "passive": binding.t(encounter.passive_key)}), 14, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	desc.position = Vector2(42, 404)
	desc.size = Vector2(rect.size.x - 84, 84)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(desc)


func render_end_summary_table(host_object: Object, summary: String, rect: Rect2) -> void:
	binding = host_object
	var table: Control = Control.new()
	table.name = "RunSummaryTable"
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kit._place(table, rect)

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
		var label: Label = kit._label(label_text, 15, MUTED)
		label.name = "Label%d" % index
		kit._place_on(table, label, Rect2(0, row_y, label_width, row_height))
		var value: Label = kit._label(value_text, 15, MUTED)
		value.name = "Value%d" % index
		kit._place_on(table, value, Rect2(value_x, row_y, rect.size.x - value_x, row_height))


func render_victory_legendary_showcase(host_object: Object) -> void:
	binding = host_object
	var legendary_ids: Array[String] = []
	for card_id in DB.LEGENDARY_REWARDS:
		if binding.claimed_legendary_ids.has(card_id):
			legendary_ids.append(card_id)
	if legendary_ids.is_empty():
		return
	var showcase: Control = Control.new()
	showcase.name = "VictoryLegendaryShowcase"
	showcase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kit._place(showcase, Rect2(172, 92, 936, 36))
	kit._heading(showcase, binding.t("end.legendary_service"), 14, GOLD, Rect2(0, 4, 180, 28), HORIZONTAL_ALIGNMENT_CENTER)
	var gap: float = 10.0
	var chip_width: float = (showcase.size.x - 190.0 - gap * float(legendary_ids.size() - 1)) / float(legendary_ids.size())
	for index in range(legendary_ids.size()):
		var card_id: String = legendary_ids[index]
		var definition: Dictionary = DB.card(card_id)
		var x: float = 190.0 + index * (chip_width + gap)
		kit._panel_on(showcase, Rect2(x, 0, chip_width, 36), Color(0.03, 0.015, 0.045, 0.92), GOLD, 1, 9)
		kit._place_on(showcase, kit._texture(DB.art(definition.art)), Rect2(x + 5, 3, 27, 30))
		kit._place_on(showcase, kit._label(binding.t(definition.name_key), 12, CREAM, HORIZONTAL_ALIGNMENT_CENTER), Rect2(x + 36, 5, chip_width - 42, 26))
