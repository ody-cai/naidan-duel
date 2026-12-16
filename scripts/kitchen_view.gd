class_name NaidanKitchenView
extends Node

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

var binding: Object
var kit: Object


func render(host_object: Object) -> void:
	binding = host_object
	binding.recipe_anchors.clear()
	binding.reward_anchors.clear()
	binding.clear_ui()
	binding.add_background(DB.art("kitchen_break"), Color("#BFFFFFFF"))
	binding.ensure_shade(Color("#69100A18"))

	kit._plank_on(binding.screen_layer, Rect2(24, 18, 1232, 60), "sign", binding.banner_color, "KitchenBannerPlank")
	kit._heading(binding.screen_layer, binding.banner_text, 20, binding.banner_color.lightened(0.25), Rect2(42, 27, 1196, 42), HORIZONTAL_ALIGNMENT_CENTER)

	kit._board_on(binding.screen_layer, Rect2(28, 96, 248, 544), COPPER, false, "KitchenChefBoard")
	kit._place(kit._texture(DB.art("chef_sama")), Rect2(47, 108, 210, 190))
	kit._heading(binding.screen_layer, binding.t("player.chef_sama"), 20, CREAM, Rect2(47, 292, 210, 34), HORIZONTAL_ALIGNMENT_CENTER)
	kit._place(kit._label(binding.t("kitchen.health", {"current": binding.player_health, "maximum": binding.player_max_health}), 17, TEAL, HORIZONTAL_ALIGNMENT_CENTER), Rect2(47, 326, 210, 27))
	kit._place(kit._label(binding.t("kitchen.pantry"), 16, EMBER, HORIZONTAL_ALIGNMENT_CENTER), Rect2(47, 350, 210, 28))
	kit._place(kit._texture(DB.art("juice_pantry_jar")), Rect2(49, 382, 48, 83))
	var kitchen_ingredients := ["fungus", "herb", "meat", "ember"]
	for ingredient_index in range(kitchen_ingredients.size()):
		var ingredient_id: String = kitchen_ingredients[ingredient_index]
		var ingredient_y := 385.0 + ingredient_index * 25.0
		kit._place(kit._texture(DB.art("ingredient_" + ingredient_id)), Rect2(68, ingredient_y, 24, 24))
		kit._place(kit._label(binding.t("kitchen.ingredient_count", {"ingredient": binding.ingredient_name(ingredient_id), "count": int(binding.pantry[ingredient_id])}), 15, CREAM), Rect2(100, ingredient_y, 125, 24))
	binding.pantry_anchor = Vector2(80, 427)
	kit._place_plaque_on(binding.screen_layer, kit._button(binding.t("kitchen.view_deck", {"count": binding.run_deck.size()}), func(): binding.deck_overlay_open = true; binding.render_kitchen(), TEAL), Rect2(49, 525, 206, 49), "plate", TEAL, 15)
	var continue_button: Button = kit._place_plaque_on(binding.screen_layer, kit._button(binding.t("common.continue"), binding.continue_from_kitchen, EMBER), Rect2(49, 583, 206, 44), "plate", GOLD, 16)
	continue_button.add_theme_color_override("font_color", Color("#FFE3A0"))

	kit._board_on(binding.screen_layer, Rect2(294, 96, 580, 544), COPPER, false, "KitchenCookBoard")
	kit._heading(binding.screen_layer, binding.t("kitchen.cook_heading"), 23, CREAM, Rect2(316, 109, 536, 38), HORIZONTAL_ALIGNMENT_CENTER)
	kit._place(kit._texture(DB.art("juice_cooking_cauldron")), Rect2(785, 102, 70, 70))
	kit._place(kit._label(binding.t("kitchen.cook_description"), 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(316, 145, 536, 26))
	var recipe_ids := ["mooncap_broth", "braised_bulwark", "dragonpepper_roast", "leftover_stew"]
	for index in range(recipe_ids.size()):
		var recipe_id: String = recipe_ids[index]
		var recipe: Dictionary = DB.RECIPES[recipe_id]
		var definition := DB.card(recipe.card)
		var recipe_y := 185.0 + index * 105.0
		var art: TextureRect = kit._texture(DB.art(definition.art))
		kit._place(art, Rect2(315, recipe_y + 4, 78, 86))
		var cost_text: String = binding.recipe_cost_text(recipe)
		kit._place_display_on(binding.screen_layer, kit._display_label(binding.t(recipe.name_key), L10N.NAME_FONT_RESOURCE, 17, CREAM, HORIZONTAL_ALIGNMENT_LEFT, 2), Rect2(405, recipe_y + 4, 260, 25), 12)
		kit._place(kit._label(binding.t("kitchen.recipe_details", {"cost": cost_text, "summary": binding.t(recipe.summary_key)}), 13, MUTED), Rect2(405, recipe_y + 31, 260, 54))
		var cook_button: Button = kit._button(binding.t("kitchen.cook"), func(id := recipe_id): binding.cook_recipe(id), EMBER, not binding.can_cook(recipe_id))
		cook_button.set_meta("juice_kind", "recipe")
		kit._place_plaque_on(binding.screen_layer, cook_button, Rect2(702, recipe_y + 18, 145, 56), "plate", EMBER, 17)
		if index < recipe_ids.size() - 1:
			kit._place(kit._chalk_rule(), Rect2(318, recipe_y + 97, 530, 1))
		binding.recipe_anchors[recipe_id] = Vector2(774, recipe_y + 46)

	kit._board_on(binding.screen_layer, Rect2(892, 96, 364, 544), GOLD, false, "KitchenRewardBoard")
	kit._heading(binding.screen_layer, binding.t("kitchen.reward_heading"), 22, CREAM, Rect2(912, 109, 324, 36), HORIZONTAL_ALIGNMENT_CENTER)
	kit._place(kit._label(binding.t("kitchen.reward_description"), 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER), Rect2(912, 144, 324, 24))
	var compact_rewards: bool = binding.reward_options.size() > 3
	for index in range(binding.reward_options.size()):
		var card_id: String = binding.reward_options[index]
		var definition := DB.card(card_id)
		var revealed := bool(binding.reward_revealed.get(card_id, false))
		var column := index % 2 if compact_rewards else 0
		var row := index / 2 if compact_rewards else index
		var y := 182.0 + row * 118.0
		var x := 916.0 + column * 158.0
		var reward_width := 150.0 if compact_rewards else 316.0
		var reward_button: Button = kit._button("", func(id := card_id):
			if bool(binding.reward_revealed.get(id, false)):
				binding.select_reward(id)
			else:
				binding.reveal_reward(id)
		, binding.rarity_color(definition.rarity) if revealed else GOLD.darkened(0.35), binding.reward_done)
		reward_button.set_meta("juice_kind", "reward")
		reward_button.set_meta("reward_revealed", revealed)
		kit._plaque(reward_button, "row", binding.rarity_color(definition.rarity) if revealed else GOLD, 13)
		kit._place(reward_button, Rect2(x, y, reward_width, 102))
		binding.reward_anchors[card_id] = Vector2(x + reward_width * 0.5, y + 51)
		if not revealed:
			var back: TextureRect = kit._texture(DB.art("juice_card_back"))
			back.position = Vector2(8, 6)
			back.size = Vector2(68, 90)
			reward_button.add_child(back)
			var hidden: Label = kit._label(binding.t("kitchen.sealed_card"), 11 if compact_rewards else 13, EMBER, HORIZONTAL_ALIGNMENT_CENTER)
			hidden.position = Vector2(76, 18)
			hidden.size = Vector2(reward_width - 82, 66)
			reward_button.add_child(hidden)
			continue
		var art: TextureRect = kit._texture(DB.art(definition.art))
		art.position = Vector2(8, 8)
		art.size = Vector2(54, 84) if compact_rewards else Vector2(78, 84)
		reward_button.add_child(art)
		var text_x := 68.0 if compact_rewards else 94.0
		var text_width := reward_width - text_x - 8.0
		var cost_readout: HBoxContainer = kit._mana_readout(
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
		var reward_name: Label = kit._label(binding.t(definition.name_key), 9 if compact_rewards else 11, CREAM)
		reward_name.name = "LegendaryRewardName"
		reward_name.position = Vector2(name_x, 5)
		reward_name.size = Vector2(reward_width - name_x - 8.0, 34)
		reward_name.max_lines_visible = 2
		reward_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reward_button.add_child(reward_name)
		var details: Label = kit._label(binding.t(definition.text_key), 9 if compact_rewards else 12, MUTED)
		details.position = Vector2(text_x, 39)
		details.size = Vector2(text_width, 51)
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reward_button.add_child(details)
	var all_revealed := true
	for reward_id in binding.reward_options:
		if not bool(binding.reward_revealed.get(reward_id, false)):
			all_revealed = false
			break
	kit._place_plaque_on(binding.screen_layer, kit._button(binding.t("kitchen.reveal_all"), binding.reveal_all_rewards, TEAL, binding.reward_done or all_revealed), Rect2(916, 553, 148, 48), "plate", TEAL, 14)
	kit._place_plaque_on(binding.screen_layer, kit._button(binding.t("common.skip"), binding.skip_reward, MUTED, binding.reward_done), Rect2(1074, 553, 118, 48), "plate", TAVERN.BRASS, 14)

	if binding.deck_overlay_open:
		binding.render_deck_overlay()
	binding.render_pause_overlay()
	binding.post_render()
