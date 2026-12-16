class_name NaidanKitchenView
extends RefCounted

## Kitchen (between-battle) screen component: rewards, recipes and the chef
## panel. It builds the screen on the host's `screen_layer` and writes the
## anchor maps the host uses to animate juice events. All layout helpers and
## state live on the host passed to `render()` (card_game.gd in the game,
## a recording fake in tests).

const DB := preload("res://scripts/card_database.gd")
const L10N := preload("res://scripts/localization.gd")
const TAVERN := preload("res://scripts/tavern_ui.gd")
const COPPER := Color("#C36D32")
const EMBER := Color("#F3A33C")
const TEAL := Color("#55C6A9")
const GOLD := Color("#FFD36A")
const CREAM := Color("#F7E9C8")
const MUTED := Color("#BBAF9A")

var host: Object


func render(host_object: Object) -> void:
	host = host_object
	host.recipe_anchors.clear()
	host.reward_anchors.clear()
	host._clear_ui()
	host._add_background(DB.art("kitchen_break"), Color("#BFFFFFFF"))
	var shade := ColorRect.new()
	shade.color = host._shade_color(Color("#69100A18"))
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.screen_layer.add_child(shade)

	host._plank_on(host.screen_layer, Rect2(24, 18, 1232, 60), "sign", host.banner_color, "KitchenBannerPlank")
	host._heading(host.screen_layer, host.banner_text, 20, host.banner_color.lightened(0.25), Rect2(42, 27, 1196, 42), HORIZONTAL_ALIGNMENT_CENTER)

	host._board_on(host.screen_layer, Rect2(28, 96, 248, 544), COPPER, false, "KitchenChefBoard")
	host._place(host._texture(DB.art("chef_sama")), Rect2(47, 108, 210, 190))
	host._heading(host.screen_layer, host.t("player.chef_sama"), 20, CREAM, Rect2(47, 292, 210, 34), HORIZONTAL_ALIGNMENT_CENTER)
	host._place(host._label(host.t("kitchen.health", {"current": host.player_health, "maximum": host.player_max_health}), 17, TEAL, HORIZONTAL_ALIGNMENT_CENTER), Rect2(47, 326, 210, 27))
	host._place(host._label(host.t("kitchen.pantry"), 16, EMBER, HORIZONTAL_ALIGNMENT_CENTER), Rect2(47, 350, 210, 28))
	host._place(host._texture(DB.art("juice_pantry_jar")), Rect2(49, 382, 48, 83))
	var kitchen_ingredients := ["fungus", "herb", "meat", "ember"]
	for ingredient_index in range(kitchen_ingredients.size()):
		var ingredient_id: String = kitchen_ingredients[ingredient_index]
		var ingredient_y := 385.0 + ingredient_index * 25.0
		host._place(host._texture(DB.art("ingredient_" + ingredient_id)), Rect2(68, ingredient_y, 24, 24))
		host._place(host._label(host.t("kitchen.ingredient_count", {"ingredient": host._ingredient_name(ingredient_id), "count": int(host.pantry[ingredient_id])}), 15, CREAM), Rect2(100, ingredient_y, 125, 24))
	host.pantry_anchor = Vector2(80, 427)
	host._place_plaque_on(host.screen_layer, host._button(host.t("kitchen.view_deck", {"count": host.run_deck.size()}), func(): host.deck_overlay_open = true; host._render_kitchen(), TEAL), Rect2(49, 525, 206, 49), "plate", TEAL, 15)
	var continue_button: Button = host._place_plaque_on(host.screen_layer, host._button(host.t("common.continue"), host._continue_from_kitchen, EMBER), Rect2(49, 583, 206, 44), "plate", GOLD, 16)
	continue_button.add_theme_color_override("font_color", Color("#FFE3A0"))

	host._board_on(host.screen_layer, Rect2(294, 96, 580, 544), COPPER, false, "KitchenCookBoard")
	host._heading(host.screen_layer, host.t("kitchen.cook_heading"), 23, CREAM, Rect2(316, 109, 536, 38), HORIZONTAL_ALIGNMENT_CENTER)
	host._place(host._texture(DB.art("juice_cooking_cauldron")), Rect2(785, 102, 70, 70))
	host._place(host._label(host.t("kitchen.cook_description"), 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(316, 145, 536, 26))
	var recipe_ids := ["mooncap_broth", "braised_bulwark", "dragonpepper_roast", "leftover_stew"]
	for index in range(recipe_ids.size()):
		var recipe_id: String = recipe_ids[index]
		var recipe: Dictionary = DB.RECIPES[recipe_id]
		var definition := DB.card(recipe.card)
		var recipe_y := 185.0 + index * 105.0
		var art: TextureRect = host._texture(DB.art(definition.art))
		host._place(art, Rect2(315, recipe_y + 4, 78, 86))
		var cost_text: String = host._recipe_cost_text(recipe)
		host._place_display_on(host.screen_layer, host._display_label(host.t(recipe.name_key), L10N.NAME_FONT_RESOURCE, 17, CREAM, HORIZONTAL_ALIGNMENT_LEFT, 2), Rect2(405, recipe_y + 4, 260, 25), 12)
		host._place(host._label(host.t("kitchen.recipe_details", {"cost": cost_text, "summary": host.t(recipe.summary_key)}), 13, MUTED), Rect2(405, recipe_y + 31, 260, 54))
		var cook_button: Button = host._button(host.t("kitchen.cook"), func(id := recipe_id): host._cook_recipe(id), EMBER, not host._can_cook(recipe_id))
		cook_button.set_meta("juice_kind", "recipe")
		host._place_plaque_on(host.screen_layer, cook_button, Rect2(702, recipe_y + 18, 145, 56), "plate", EMBER, 17)
		if index < recipe_ids.size() - 1:
			host._place(host._chalk_rule(), Rect2(318, recipe_y + 97, 530, 1))
		host.recipe_anchors[recipe_id] = Vector2(774, recipe_y + 46)

	host._board_on(host.screen_layer, Rect2(892, 96, 364, 544), GOLD, false, "KitchenRewardBoard")
	host._heading(host.screen_layer, host.t("kitchen.reward_heading"), 22, CREAM, Rect2(912, 109, 324, 36), HORIZONTAL_ALIGNMENT_CENTER)
	host._place(host._label(host.t("kitchen.reward_description"), 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(912, 144, 324, 24))
	var compact_rewards: bool = host.reward_options.size() > 3
	for index in range(host.reward_options.size()):
		var card_id: String = host.reward_options[index]
		var definition := DB.card(card_id)
		var revealed := bool(host.reward_revealed.get(card_id, false))
		var column := index % 2 if compact_rewards else 0
		var row := index / 2 if compact_rewards else index
		var y := 182.0 + row * 118.0
		var x := 916.0 + column * 158.0
		var reward_width := 150.0 if compact_rewards else 316.0
		var reward_button: Button = host._button("", func(id := card_id):
			if bool(host.reward_revealed.get(id, false)):
				host._select_reward(id)
			else:
				host._reveal_reward(id)
		, host._rarity_color(definition.rarity) if revealed else GOLD.darkened(0.35), host.reward_done)
		reward_button.set_meta("juice_kind", "reward")
		reward_button.set_meta("reward_revealed", revealed)
		host._plaque(reward_button, "row", host._rarity_color(definition.rarity) if revealed else GOLD, 13)
		host._place(reward_button, Rect2(x, y, reward_width, 102))
		host.reward_anchors[card_id] = Vector2(x + reward_width * 0.5, y + 51)
		if not revealed:
			var back: TextureRect = host._texture(DB.art("juice_card_back"))
			back.position = Vector2(8, 6)
			back.size = Vector2(68, 90)
			reward_button.add_child(back)
			var hidden: Label = host._label(host.t("kitchen.sealed_card"), 11 if compact_rewards else 13, EMBER, HORIZONTAL_ALIGNMENT_CENTER)
			hidden.position = Vector2(76, 18)
			hidden.size = Vector2(reward_width - 82, 66)
			reward_button.add_child(hidden)
			continue
		var art: TextureRect = host._texture(DB.art(definition.art))
		art.position = Vector2(8, 8)
		art.size = Vector2(54, 84) if compact_rewards else Vector2(78, 84)
		reward_button.add_child(art)
		var text_x := 68.0 if compact_rewards else 94.0
		var text_width := reward_width - text_x - 8.0
		var cost_readout: HBoxContainer = host._mana_readout(
			str(int(definition.cost)),
			10 if compact_rewards else 12,
			CREAM,
			15.0 if compact_rewards else 18.0
		)
		cost_readout.name = "LegendaryRewardCost"
		cost_readout.position = Vector2(text_x, 9)
		cost_readout.size = Vector2(38 if compact_rewards else 48, 27)
		cost_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reward_button.add_child(cost_readout)
		var name_x := text_x + (40.0 if compact_rewards else 50.0)
		var reward_name: Label = host._label(host.t(definition.name_key), 9 if compact_rewards else 11, CREAM)
		reward_name.name = "LegendaryRewardName"
		reward_name.position = Vector2(name_x, 5)
		reward_name.size = Vector2(reward_width - name_x - 8.0, 34)
		reward_name.max_lines_visible = 2
		reward_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reward_button.add_child(reward_name)
		var details: Label = host._label(host.t(definition.text_key), 9 if compact_rewards else 12, MUTED)
		details.position = Vector2(text_x, 39)
		details.size = Vector2(text_width, 51)
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reward_button.add_child(details)
	var all_revealed := true
	for reward_id in host.reward_options:
		if not bool(host.reward_revealed.get(reward_id, false)):
			all_revealed = false
			break
	host._place_plaque_on(host.screen_layer, host._button(host.t("kitchen.reveal_all"), host._reveal_all_rewards, TEAL, host.reward_done or all_revealed), Rect2(916, 553, 148, 48), "plate", TEAL, 14)
	host._place_plaque_on(host.screen_layer, host._button(host.t("common.skip"), host._skip_reward, MUTED, host.reward_done), Rect2(1074, 553, 118, 48), "plate", TAVERN.BRASS, 14)

	if host.deck_overlay_open:
		host._render_deck_overlay()
	host._render_pause_overlay()
	host._post_render()
