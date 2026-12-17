extends SceneTree

## Difficulty presets: pure preset math, title-screen selector, enemy setup
## roll-out and run-save persistence.

const DIFFICULTY := preload("res://scripts/difficulty.gd")
const L10N := preload("res://scripts/localization.gd")
const RUN_SAVE := preload("res://scripts/run_save.gd")
const DB := preload("res://scripts/card_database.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("[DIFFICULTY_FAIL] " + message)


func _find_button_named(node: Node, button_name: StringName) -> Button:
	if node is Button and node.name == button_name:
		return node as Button
	for child: Node in node.get_children():
		var found := _find_button_named(child, button_name)
		if found != null:
			return found
	return null


func _test_pure_model() -> void:
	_expect(DIFFICULTY.DEFAULT == "normal", "normal is the default difficulty")
	_expect(DIFFICULTY.ORDER == ["easy", "normal", "hard"], "presets are ordered easy / normal / hard")
	_expect(DIFFICULTY.normalize("easy") == "easy" and DIFFICULTY.normalize("hard") == "hard", "known difficulties pass through")
	_expect(DIFFICULTY.normalize("nightmare") == "normal" and DIFFICULTY.normalize("") == "normal", "unknown difficulties fall back to normal")
	_expect(is_equal_approx(DIFFICULTY.enemy_health_multiplier("easy"), 0.8), "easy lowers enemy health to 80%")
	_expect(is_equal_approx(DIFFICULTY.enemy_health_multiplier("normal"), 1.0), "normal keeps enemy health at 100%")
	_expect(is_equal_approx(DIFFICULTY.enemy_health_multiplier("hard"), 1.3), "hard raises enemy health to 130%")
	_expect(DIFFICULTY.starting_units_delta("easy") == -1 and DIFFICULTY.starting_units_delta("normal") == 0 and DIFFICULTY.starting_units_delta("hard") == 1, "opening enemy units shift by preset")
	for mode: String in DIFFICULTY.ORDER:
		_expect(not DIFFICULTY.PRESETS[mode].has("cards_per_turn_delta"), "difficulty %s does not change any per-turn play limit" % mode)
	_expect(DIFFICULTY.adjusted_opening_hand(5) == 8, "the five-card opening hand grows by 50% to eight cards")
	_expect(DIFFICULTY.adjusted_opening_hand() == DIFFICULTY.adjusted_opening_hand(5), "default opening hand uses the five-card base")
	for mode: String in DIFFICULTY.ORDER:
		var label_key := DIFFICULTY.label_key(mode)
		_expect(L10N.t(label_key) != label_key, "difficulty label %s resolves" % label_key)
		var hint_key := DIFFICULTY.hint_key(mode)
		_expect(L10N.t(hint_key) != hint_key, "difficulty hint %s resolves" % hint_key)
	_expect(L10N.t("difficulty.current", {"mode": L10N.t("difficulty.normal")}) == "难度：正常", "difficulty caption renders the chosen mode")


func _test_runtime(game: Node) -> void:
	_expect(game.difficulty == "normal", "a fresh session selects normal")
	_expect(game.tweaks.get_value(&"gameplay.opening_hand_size") == 8, "the opening-hand tuning default is eight cards")
	_expect(game.opening_hand_size() == 8, "the next battle advertises an eight-card opening hand")

	var caption := game.screen_layer.find_child("TitleDifficultyCaption", true, false) as Label
	_expect(caption != null and caption.text == "难度：正常", "title screen shows the selected difficulty")
	var hint := game.screen_layer.find_child("TitleDifficultyHint", true, false) as Label
	_expect(hint != null and hint.text.contains("起始手牌 8 张"), "title hint includes the enlarged opening hand")

	var easy_button := _find_button_named(game.screen_layer, &"TitleDifficultyEasyButton")
	var normal_button := _find_button_named(game.screen_layer, &"TitleDifficultyNormalButton")
	var hard_button := _find_button_named(game.screen_layer, &"TitleDifficultyHardButton")
	_expect(easy_button != null and normal_button != null and hard_button != null, "title offers easy, normal and hard chips")
	if easy_button == null or normal_button == null or hard_button == null:
		return
	_expect(bool(normal_button.get_meta("difficulty_selected", false)), "normal chip is marked selected initially")
	_expect(not bool(easy_button.get_meta("difficulty_selected", true)) and not bool(hard_button.get_meta("difficulty_selected", true)), "other chips are unselected initially")

	easy_button.pressed.emit()
	var refreshed_caption := game.screen_layer.find_child("TitleDifficultyCaption", true, false) as Label
	var refreshed_hint := game.screen_layer.find_child("TitleDifficultyHint", true, false) as Label
	_expect(game.difficulty == "easy", "pressing the easy chip selects easy")
	_expect(bool(easy_button.get_meta("difficulty_selected", false)) and not bool(normal_button.get_meta("difficulty_selected", true)), "selection flags follow the pressed chip")
	_expect(refreshed_caption != null and refreshed_caption.text == "难度：简单", "the caption repaints in place after selecting easy")
	_expect(refreshed_hint != null and refreshed_hint.text.contains("敌方生命 ×0.8"), "the hint repaints with the easy preset rules")

	game.difficulty = "nightmare"
	_expect(game.difficulty == "normal", "assigning an unknown difficulty is normalised")

	easy_button.pressed.emit()
	_expect(game.difficulty == "easy", "difficulty persists across repeated selections")

	# Easy: 20-health first encounter rolls to 16, no pre-plated unit, 2 plays.
	game.debug_fast = true
	game.sound_muted = true
	game.start_new_run(1001)
	_expect(game.difficulty == "easy", "starting a run keeps the selected difficulty")
	_expect(game.enemy_max_health == 16 and game.enemy_health == 16, "easy scales the first enemy hero to 16 health")
	_expect(game.enemy_board.is_empty(), "easy starts the first battle without a pre-plated enemy unit")
	_expect(game.player_hand.size() == 8, "the opening hand is dealt 8 cards")
	_expect(int(game._enemy_turn_limits().cards_per_turn) == 3, "easy keeps the standard three enemy plays per turn")
	_expect(bool(game.run_ranked_eligible), "choosing a difficulty is a normal run, not a tweak")

	# Normal: exactly the original balance apart from the larger hand.
	game.set_difficulty("normal")
	game.start_new_run(1002)
	_expect(game.enemy_max_health == 20 and game.enemy_health == 20, "normal keeps the first enemy hero at 20 health")
	_expect(game.enemy_board.size() == 1, "normal starts the first battle with one pre-plated enemy unit")
	_expect(game.player_hand.size() == 8, "normal also deals the enlarged 8-card opening hand")
	_expect(int(game._enemy_turn_limits().cards_per_turn) == 3, "normal keeps the standard three enemy plays per turn")

	# Hard: 20-health first encounter rolls to 26, two pre-plated units, 4 plays.
	game.set_difficulty("hard")
	game.start_new_run(1003)
	_expect(game.enemy_max_health == 26 and game.enemy_health == 26, "hard scales the first enemy hero to 26 health")
	_expect(game.enemy_board.size() == 2, "hard starts the first battle with two pre-plated enemy units")
	_expect(game.player_hand.size() == 8, "hard also deals the enlarged 8-card opening hand")
	_expect(int(game._enemy_turn_limits().cards_per_turn) == 3, "hard keeps the standard three enemy plays per turn")

	# Snapshot carries the run's difficulty; resuming restores it.
	var snapshot: Dictionary = game._run_snapshot()
	_expect(String(snapshot.get("difficulty", "")) == "hard", "the run snapshot records its difficulty")
	var restored: Dictionary = RUN_SAVE.restore(RUN_SAVE.capture(snapshot), DB.CARDS, DB.ENCOUNTERS)
	_expect(not restored.is_empty() and String(restored.get("difficulty", "")) == "hard", "the saved difficulty survives the save model")
	game.set_difficulty("easy")
	game._apply_run_snapshot(restored)
	_expect(game.difficulty == "hard", "resuming a snapshot restores the difficulty the run was played on")


func _run() -> void:
	_test_pure_model()
	var packed_scene := load("res://scenes/card_game.tscn") as PackedScene
	_expect(packed_scene != null, "card game scene loads")
	if packed_scene != null:
		var game := packed_scene.instantiate()
		root.add_child(game)
		await process_frame
		_test_runtime(game)
		game.queue_free()
		await process_frame
	print("[DIFFICULTY] %d checks" % checks)
	if failures.is_empty():
		print("[DIFFICULTY_PASS] presets, title selector, enemy setup and save persistence validated")
		quit(0)
	else:
		print("[DIFFICULTY_FAIL] %d of %d checks failed" % [failures.size(), checks])
		quit(1)
