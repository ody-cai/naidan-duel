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
	var shade: ColorRect = ColorRect.new()
	shade.color = host._shade_color(Color("#8A100A18"))
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.screen_layer.add_child(shade)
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
	var shade: ColorRect = ColorRect.new()
	shade.color = host._shade_color(Color("#7F100A18"))
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.screen_layer.add_child(shade)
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
