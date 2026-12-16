extends SceneTree

## Content validator: proves the card data, the effect registry and the
## executor agree before anything reaches a build.
##
## Cross-checks, in order:
##   1. every card effect is registered, and every registered effect has an
##      executable branch in the matching dispatch function of card_game.gd
##   2. every card/recipe/encounter text key resolves in the shipped catalog
##   3. every art and portrait reference resolves to a loaded texture
##   4. required numeric fields exist and are integers, per the registry
##   5. dispatch and target rules match the card type
##   6. recipes point at dish cards and only spend known ingredients
##   7. encounter decks reference existing cards and have an opening unit
##   8. every literal `t("...")` key in card_game.gd resolves
##   9. the catalog itself is well formed (unique keys, non-empty, sane placeholders)

const DB := preload("res://scripts/card_database.gd")
const RULES := preload("res://scripts/battle_rules.gd")
const CATALOG_PATH := "res://localization/zh-CN.json"
const GAME_SCRIPT_PATH := "res://scripts/card_game.gd"
## Effect branches live in the resolver; card_game.gd only delegates to it.
const RESOLVER_SCRIPT_PATH := "res://scripts/card_effect_resolver.gd"

const DISPATCH_FUNCTIONS := {
	"play": "resolve_nontarget_card",
	"targeted": "resolve_targeted_spell",
	"on_play": "resolve_on_play",
}

var failures: Array[String] = []
var catalog: Dictionary = {}
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("[CONTENT_FAIL] " + message)


func _text(key: String, context: String) -> void:
	var value: Variant = catalog.get(key)
	_expect(value is String and not String(value).is_empty(), "%s: text key %s is missing or empty" % [context, key])


## Effects the executor branches on inside `function_name`. The dispatch
## functions use two styles: a top-level `match` whose case labels sit at two
## tabs, or an `effect == "name"` comparison chain. GDScript has no function
## braces, so the body runs until the next top-level `func`.
func _case_labels_in(source: String, function_name: String) -> Dictionary:
	var labels := {}
	var lines := source.split("\n")
	var comparison := RegEx.new()
	comparison.compile("effect\\s*==\\s*\"([a-z_]+)\"")
	var inside := false
	for line: String in lines:
		var stripped := line.strip_edges(false, true)
		if not inside:
			if stripped.begins_with("func %s(" % function_name):
				inside = true
			continue
		if line.begins_with("func "):
			break
		if line.begins_with("\t\t\"") and stripped.ends_with(":"):
			var label := line.strip_edges()
			labels[label.trim_suffix(":").trim_prefix("\"").trim_suffix("\"")] = true
			continue
		var matched := comparison.search(line)
		if matched != null:
			labels[matched.get_string(1)] = true
	return labels


func _validate_effects(game_source: String) -> void:
	var branches := {}
	for dispatch: String in DISPATCH_FUNCTIONS:
		branches[dispatch] = _case_labels_in(game_source, String(DISPATCH_FUNCTIONS[dispatch]))
	for effect: String in RULES.CARD_EFFECTS:
		var meta: Dictionary = RULES.CARD_EFFECTS[effect]
		var dispatch := String(meta.get("dispatch", ""))
		_expect(DISPATCH_FUNCTIONS.has(dispatch), "registry: effect %s has unknown dispatch %s" % [effect, dispatch])
		_expect(bool(branches.get(dispatch, {}).get(effect, false)), "executor has no \"%s\": branch in %s() for registered effect %s" % [effect, DISPATCH_FUNCTIONS.get(dispatch, "?"), effect])


func _validate_card(card_id: String, definition: Dictionary) -> void:
	var context := "card %s" % card_id
	var type := String(definition.get("type", ""))
	_expect(RULES.CARD_TYPES.has(type), "%s: unknown type %s" % [context, type])
	_expect(RULES.CARD_RARITIES.has(String(definition.get("rarity", ""))), "%s: unknown rarity %s" % [context, definition.get("rarity", "")])
	_text(String(definition.get("name_key", "")), context)
	_text(String(definition.get("text_key", "")), context)
	var art_id := String(definition.get("art", ""))
	_expect(not art_id.is_empty() and DB.art(art_id) != null, "%s: art %s does not resolve" % [context, art_id])
	_expect(definition.has("cost") and definition.cost is int and int(definition.cost) >= 0, "%s: cost must be a non-negative int" % context)
	_expect(definition.cost is int and int(definition.cost) <= RULES.MAX_MANA, "%s: cost %s exceeds MAX_MANA %d" % [context, definition.cost, RULES.MAX_MANA])

	if type == "unit":
		for field: String in ["attack", "health"]:
			_expect(definition.get(field) is int and int(definition[field]) >= (0 if field == "attack" else 1), "%s: unit %s must be an int (%s or above)" % [context, field, 0 if field == "attack" else 1])

	var effect := String(definition.get("effect", ""))
	if not effect.is_empty():
		_expect(RULES.CARD_EFFECTS.has(effect), "%s: effect %s is not registered in CARD_EFFECTS" % [context, effect])
		if RULES.CARD_EFFECTS.has(effect):
			var meta: Dictionary = RULES.CARD_EFFECTS[effect]
			var dispatch := String(meta.get("dispatch", ""))
			_expect((dispatch == "on_play") == (type == "unit"), "%s: effect %s is dispatched as %s but the card type is %s" % [context, effect, dispatch, type])
			var targeted := String(meta.get("target", "")) != ""
			_expect(not targeted or type == "spell", "%s: targeted effect %s must be on a spell, not %s" % [context, effect, type])
			for field: String in meta.get("value_fields", []):
				_expect(definition.get(field) is int and int(definition[field]) > 0, "%s: effect %s needs a positive int field %s" % [context, effect, field])

	var aura := String(definition.get("aura", ""))
	_expect(aura.is_empty() or RULES.AURAS.has(aura), "%s: aura %s is not a known aura" % [context, aura])
	var ingredient := String(definition.get("ingredient", ""))
	_expect(ingredient.is_empty() or RULES.INGREDIENTS.has(ingredient), "%s: unknown ingredient %s" % [context, ingredient])
	if type == "dish":
		_expect(definition.get("servings") is int and int(definition.servings) >= 1, "%s: dish needs servings >= 1" % context)


func _validate_recipes() -> void:
	for recipe_id: String in DB.RECIPES:
		var recipe: Dictionary = DB.RECIPES[recipe_id]
		var context := "recipe %s" % recipe_id
		_text(String(recipe.get("name_key", "")), context)
		_text(String(recipe.get("summary_key", "")), context)
		var card_id := String(recipe.get("card", ""))
		_expect(DB.CARDS.has(card_id), "%s: cooks unknown card %s" % [context, card_id])
		if DB.CARDS.has(card_id):
			_expect(String(DB.CARDS[card_id].get("type", "")) == "dish", "%s: cooks %s which is not a dish" % [context, card_id])
		var has_fixed := recipe.has("cost")
		var has_any := recipe.has("cost_any")
		_expect(has_fixed != has_any, "%s: needs exactly one of cost or cost_any" % context)
		if has_fixed:
			_expect(not (recipe.cost as Dictionary).is_empty(), "%s: fixed cost is empty" % context)
			for ingredient: String in recipe.get("cost", {}):
				_expect(RULES.INGREDIENTS.has(ingredient), "%s: spends unknown ingredient %s" % [context, ingredient])
				_expect(int(recipe.cost[ingredient]) > 0, "%s: cost for %s must be positive" % [context, ingredient])
		else:
			_expect(recipe.get("cost_any") is int and int(recipe.cost_any) > 0, "%s: cost_any must be a positive int" % context)


func _validate_encounters() -> void:
	for encounter_id: String in DB.ENCOUNTERS:
		var encounter: Dictionary = DB.ENCOUNTERS[encounter_id]
		var context := "encounter %s" % encounter_id
		for field: String in ["name_key", "subtitle_key", "passive_key"]:
			_text(String(encounter.get(field, "")), context)
		var portrait := String(encounter.get("portrait", ""))
		_expect(not portrait.is_empty() and DB.art(portrait) != null, "%s: portrait %s does not resolve" % [context, portrait])
		_expect(encounter.get("health") is int and int(encounter.health) > 0, "%s: health must be a positive int" % context)
		var deck: Array = encounter.get("deck", [])
		_expect(not deck.is_empty(), "%s: deck is empty" % context)
		for card_id: Variant in deck:
			_expect(DB.CARDS.has(String(card_id)), "%s: deck references unknown card %s" % [context, card_id])
		_expect(not RULES.opening_unit_for(encounter_id).is_empty(), "%s: has no opening unit" % context)


func _validate_script_text_keys(game_source: String) -> void:
	var seen := {}
	var regex := RegEx.new()
## Only a bare `t("key")` call. Without the leading boundary the pattern
## also matches the tail of `.get("uid")`, since `get(` ends in `t(`.
	regex.compile("(?<![A-Za-z0-9_])t\\(\"([a-z0-9_.]+)\"")
	for result: RegExMatch in regex.search_all(game_source):
		var key := result.get_string(1)
		if seen.has(key):
			continue
		seen[key] = true
		_text(key, "card_game.gd")
	_expect(not seen.is_empty(), "card_game.gd: no literal text keys were found; the scan is broken")


func _validate_catalog() -> void:
	_expect(not catalog.is_empty(), "catalog is empty")
	var placeholder := RegEx.new()
	placeholder.compile("\\{([^{}]*)\\}")
	for key: Variant in catalog:
		var value: Variant = catalog[key]
		_expect(value is String and not String(value).is_empty(), "catalog key %s is not a non-empty string" % key)
		if not (value is String):
			continue
		var opens := String(value).count("{")
		var closes := String(value).count("}")
		_expect(opens == closes, "catalog key %s has unbalanced braces" % key)
		_expect(String(value).count("{") == placeholder.search_all(String(value)).size(), "catalog key %s has a malformed placeholder" % key)
		for match_result: RegExMatch in placeholder.search_all(String(value)):
			var name := match_result.get_string(1)
			_expect(name.is_valid_identifier(), "catalog key %s has a placeholder that is not an identifier: {%s}" % [key, name])


func _load_catalog() -> bool:
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return false
	catalog = parsed
	return true


func _run() -> void:
	if not _load_catalog():
		push_error("[CONTENT_FAIL] catalog cannot be read or parsed")
		quit(1)
		return
	var game_file := FileAccess.open(GAME_SCRIPT_PATH, FileAccess.READ)
	var game_source := game_file.get_as_text() if game_file != null else ""
	_expect(not game_source.is_empty(), "card_game.gd can be read")
	var resolver_file := FileAccess.open(RESOLVER_SCRIPT_PATH, FileAccess.READ)
	var resolver_source := resolver_file.get_as_text() if resolver_file != null else ""
	_expect(not resolver_source.is_empty(), "card_effect_resolver.gd can be read")

	_validate_effects(resolver_source)
	for card_id: String in DB.CARDS:
		_validate_card(card_id, DB.CARDS[card_id])
	_validate_recipes()
	_validate_encounters()
	_validate_script_text_keys(game_source)
	_validate_script_text_keys(resolver_source)
	for extra_path: String in ["res://scripts/settings_controller.gd", "res://scripts/kitchen_controller.gd"]:
		var extra_file := FileAccess.open(extra_path, FileAccess.READ)
		var extra_source := extra_file.get_as_text() if extra_file != null else ""
		_expect(not extra_source.is_empty(), "%s can be read" % extra_path)
		_validate_script_text_keys(extra_source)
	_validate_catalog()

	for starter: String in DB.STARTER_DECK:
		_expect(DB.CARDS.has(starter), "starter deck references unknown card %s" % starter)
	for legendary: String in DB.LEGENDARY_REWARDS:
		_expect(DB.CARDS.has(legendary), "legendary rewards reference unknown card %s" % legendary)
		if DB.CARDS.has(legendary):
			_expect(String(DB.CARDS[legendary].get("rarity", "")) == "legendary", "legendary reward %s is not a legendary card" % legendary)

	print("[CONTENT] %d checks across %d cards, %d recipes, %d encounters, %d catalog keys" % [checks, DB.CARDS.size(), DB.RECIPES.size(), DB.ENCOUNTERS.size(), catalog.size()])
	if failures.is_empty():
		print("[CONTENT_PASS] card effects, text keys, art, recipes, encounters and catalog are consistent")
		quit(0)
	else:
		print("[CONTENT_FAIL] %d of %d checks failed" % [failures.size(), checks])
		quit(1)
