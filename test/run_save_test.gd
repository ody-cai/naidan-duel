extends SceneTree

## Run-save model and end-to-end resume.
## Pure half: envelope, schema versioning, rejection branches, sanitising.
## Scene half: a real game writes a snapshot, a second "session" resumes it,
## and invalid files are refused without being overwritten.

const RUN_SAVE := preload("res://scripts/run_save.gd")
const ATOMIC_JSON := preload("res://scripts/atomic_json_file.gd")
const DB := preload("res://scripts/card_database.gd")
const TEST_PATH := "user://naidan_run_save_test.json"

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("[RUN_SAVE_FAIL] " + message)


func _remove(path: String) -> void:
	for suffix: String in ["", ATOMIC_JSON.BACKUP_SUFFIX, ATOMIC_JSON.TEMPORARY_SUFFIX]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _card(id: String, uid: int) -> Dictionary:
	return {"id": id, "uid": uid, "servings": 0}


func _valid_snapshot() -> Dictionary:
	return {
		"screen_name": "battle",
		"run_deck": [_card("coal_squire", 1), _card("coal_squire", 2), _card("pan_paladin", 3)],
		"next_card_uid": 4, "next_unit_uid": 2,
		"battle_number": 1, "completed_battles": 0,
		"current_encounter_id": "picklemancer", "selected_route": "",
		"pantry": {"fungus": 1, "herb": 2, "meat": 0, "ember": 0},
		"precise_kills": 3, "overkills": 1, "dishes_cooked": 0,
		"reward_options": [], "reward_done": false, "claimed_legendary_ids": [],
		"claimed_reward_ids": [], "reward_rng_state": "1",
		"run_ranked_eligible": true,
		"player_health": 24, "player_max_health": 28, "player_armor": 2,
		"player_max_mana": 3, "player_mana": 3,
		"player_deck": [_card("pan_paladin", 3)],
		"player_hand": [_card("coal_squire", 1), {"id": "coal_squire", "uid": 2, "servings": 0}],
		"player_discard": [],
		"player_board": [{"id": "pan_paladin", "uid": 9, "servings": 0, "attack": 2, "health": 4, "max_health": 4, "guard": true, "ready": true, "name_key": "card.pan_paladin.name", "art": "pan_paladin", "ingredient": ""}],
		"fatigue": 0, "hero_power_used": false, "next_summon_attack_bonus": 0,
		"enemy_health": 18, "enemy_max_health": 20, "enemy_armor": 0,
		"enemy_max_mana": 2, "enemy_mana": 2,
		"enemy_deck": [{"id": "pickle_imp", "uid": 1, "servings": 0}],
		"enemy_hand": [],
		"enemy_discard": [],
		"enemy_board": [{"id": "pickle_imp", "uid": 1, "servings": 0, "attack": 2, "health": 2, "max_health": 2, "guard": false, "ready": true, "name_key": "card.pickle_imp.name", "art": "pickle_imp", "ingredient": "herb"}],
		"enemy_first_summon": true, "boss_enraged": false, "turn_number": 2,
	}


func _test_pure_model() -> void:
	var snapshot := _valid_snapshot()
	var payload := RUN_SAVE.capture(snapshot)
	_expect(int(payload.schema_version) == RUN_SAVE.SCHEMA_VERSION, "capture stamps the current schema version")
	var restored: Dictionary = RUN_SAVE.restore(payload, DB.CARDS, DB.ENCOUNTERS)
	_expect(not restored.is_empty(), "a complete snapshot restores")
	_expect(restored.player_hand.size() == 2 and restored.player_board.size() == 1 and restored.enemy_board.size() == 1, "piles restore their entries")
	_expect(int(restored.player_board[0].attack) == 2 and bool(restored.player_board[0].guard), "unit stats survive the round trip")
	_expect(String(restored.player_board[0].ingredient) == "" and String(restored.enemy_board[0].ingredient) == "herb", "unit ingredients survive the round trip")
	_expect(int(restored.pantry.herb) == 2 and int(restored.precise_kills) == 3, "run counters survive the round trip")
	_expect(restored.player_health == 24 and restored.enemy_health == 18 and restored.turn_number == 2, "hero and turn numbers survive the round trip")
	_expect(restored.difficulty == "normal", "a snapshot without difficulty restores as normal")

	var hard_snapshot := _valid_snapshot()
	hard_snapshot["difficulty"] = "hard"
	_expect(RUN_SAVE.restore(RUN_SAVE.capture(hard_snapshot), DB.CARDS, DB.ENCOUNTERS).get("difficulty", "") == "hard", "a chosen difficulty survives the round trip")
	var bogus_difficulty := _valid_snapshot()
	bogus_difficulty["difficulty"] = "nightmare"
	_expect(RUN_SAVE.restore(RUN_SAVE.capture(bogus_difficulty), DB.CARDS, DB.ENCOUNTERS).get("difficulty", "") == "normal", "an unknown difficulty is sanitised to normal")
	var legacy_payload := {"schema_version": 1, "run": _valid_snapshot()}
	var migrated_legacy: Dictionary = RUN_SAVE.migrate(legacy_payload)
	_expect(int(migrated_legacy.get("schema_version", 0)) == RUN_SAVE.SCHEMA_VERSION, "a v1 payload migrates to the current schema")
	_expect(migrated_legacy.get("run", {}).get("difficulty", "") == "normal", "a v1 payload gains normal difficulty")
	var legacy_restored: Dictionary = RUN_SAVE.restore(legacy_payload, DB.CARDS, DB.ENCOUNTERS)
	_expect(not legacy_restored.is_empty() and legacy_restored.difficulty == "normal", "a v1 save still resumes as normal")
	_expect(legacy_restored.claimed_reward_ids == [], "legacy saves begin with an empty generic reward history when no legendary was claimed")
	_expect(int(legacy_payload.schema_version) == 1 and not legacy_payload.run.has("difficulty"), "migration leaves the caller's v1 payload untouched")
	var v2_payload := RUN_SAVE.capture(_valid_snapshot())
	v2_payload.schema_version = 2
	v2_payload.run.erase("claimed_reward_ids")
	v2_payload.run.erase("reward_rng_state")
	v2_payload.run.claimed_legendary_ids = ["mise_the_thousand_handed"]
	var migrated_v2: Dictionary = RUN_SAVE.restore(v2_payload, DB.CARDS, DB.ENCOUNTERS)
	_expect(migrated_v2.claimed_reward_ids == ["mise_the_thousand_handed"], "v2 legendary claims seed the generic reward history")
	_expect(migrated_v2.reward_rng_state == "1", "v2 migration supplies a safe reward RNG state")

	# Rejection branches. Each must return {} and leave the input untouched.
	for screen: String in ["title", "end", ""]:
		var bad_screen := _valid_snapshot()
		bad_screen.screen_name = screen
		_expect(RUN_SAVE.restore(RUN_SAVE.capture(bad_screen), DB.CARDS, DB.ENCOUNTERS).is_empty(), "screen '%s' is not resumable" % screen)
	for key: String in ["player_health", "enemy_health", "turn_number", "next_card_uid"]:
		var missing := _valid_snapshot()
		missing.erase(key)
		_expect(RUN_SAVE.restore(RUN_SAVE.capture(missing), DB.CARDS, DB.ENCOUNTERS).is_empty(), "a snapshot missing %s is rejected" % key)

	var dead_enemy := _valid_snapshot()
	dead_enemy.enemy_health = 0
	_expect(RUN_SAVE.restore(RUN_SAVE.capture(dead_enemy), DB.CARDS, DB.ENCOUNTERS).is_empty(), "a finished battle is not resumable")
	var dead_player := _valid_snapshot()
	dead_player.player_health = 0
	_expect(RUN_SAVE.restore(RUN_SAVE.capture(dead_player), DB.CARDS, DB.ENCOUNTERS).is_empty(), "a dead player is not resumable")
	var empty_deck := _valid_snapshot()
	empty_deck.run_deck = []
	_expect(RUN_SAVE.restore(RUN_SAVE.capture(empty_deck), DB.CARDS, DB.ENCOUNTERS).is_empty(), "an empty run deck is not resumable")
	var bad_encounter := _valid_snapshot()
	bad_encounter.current_encounter_id = "no_such_enemy"
	_expect(RUN_SAVE.restore(RUN_SAVE.capture(bad_encounter), DB.CARDS, DB.ENCOUNTERS).is_empty(), "an unknown encounter is not resumable")
	var bad_type := _valid_snapshot()
	bad_type.enemy_health = "eighteen"
	_expect(RUN_SAVE.restore(RUN_SAVE.capture(bad_type), DB.CARDS, DB.ENCOUNTERS).is_empty(), "a non-numeric field is not resumable")

	# Sanitising: unknown cards vanish, out-of-range numbers are clamped.
	var dirty := _valid_snapshot()
	dirty.player_hand.append({"id": "ghost_card", "uid": 77, "servings": 0})
	dirty.player_mana = 99
	dirty.pantry.fungus = -5
	dirty.pantry.herb = "lots"
	dirty.reward_options = ["truffle_knight", "ghost_card", "truffle_knight"]
	var cleaned: Dictionary = RUN_SAVE.restore(RUN_SAVE.capture(dirty), DB.CARDS, DB.ENCOUNTERS)
	_expect(cleaned.player_hand.size() == 2, "an unknown card id is dropped from a pile")
	_expect(int(cleaned.player_mana) == 8, "out-of-range mana is clamped")
	_expect(int(cleaned.pantry.fungus) == 0 and int(cleaned.pantry.herb) == 0, "bad pantry values are neutralised")
	_expect(cleaned.reward_options == ["truffle_knight"], "unknown and duplicate reward ids are dropped")

	# Versioning.
	_expect(RUN_SAVE.restore({}, DB.CARDS, DB.ENCOUNTERS).is_empty(), "an empty payload is rejected")
	_expect(RUN_SAVE.restore({"run": _valid_snapshot()}, DB.CARDS, DB.ENCOUNTERS).is_empty(), "an unversioned payload is rejected")
	var future := RUN_SAVE.capture(_valid_snapshot())
	future.schema_version = RUN_SAVE.SCHEMA_VERSION + 1
	_expect(RUN_SAVE.restore(future, DB.CARDS, DB.ENCOUNTERS).is_empty(), "a newer schema version is rejected")
	_expect(RUN_SAVE.capture(_valid_snapshot()).run != null, "capture keeps the run under its own key")
	var migrated: Dictionary = RUN_SAVE.migrate({"schema_version": RUN_SAVE.SCHEMA_VERSION, "run": {}})
	_expect(not migrated.is_empty() and int(migrated.schema_version) == RUN_SAVE.SCHEMA_VERSION, "a current-version payload migrates to itself")
	_expect(not RUN_SAVE.MIGRATIONS.has(RUN_SAVE.SCHEMA_VERSION), "no migration step is defined beyond the current version")


func _find_button_named(node: Node, button_name: StringName) -> Button:
	if node is Button and node.name == button_name:
		return node as Button
	for child: Node in node.get_children():
		var found := _find_button_named(child, button_name)
		if found != null:
			return found
	return null


func _test_game_round_trip() -> void:
	_remove(TEST_PATH)
	var packed_scene := load("res://scenes/card_game.tscn") as PackedScene
	if packed_scene == null:
		_expect(false, "card game scene loads")
		return
	var game := packed_scene.instantiate()
	root.add_child(game)
	await process_frame
	game.debug_fast = true
	game.sound_muted = true
	game.run_save_path = TEST_PATH
	game.allow_run_save_in_headless = true
	_expect(not game.has_resumable_run(), "no saved run before a run starts")

	game.start_new_run(4242)
	await process_frame
	await process_frame
	_expect(FileAccess.file_exists(TEST_PATH), "starting a run writes the first checkpoint")
	_expect(game.has_resumable_run(), "a fresh checkpoint is resumable")
	var saved_snapshot: Dictionary = game._run_snapshot()

	# Mutate the live state the way a few player actions would.
	game.player_health -= 7
	game.player_armor = 0
	game.player_hand.pop_back()
	game.player_mana = 0
	game.turn_number += 3

	var resumed: bool = game.continue_run()
	await process_frame
	_expect(resumed, "continue_run accepts the checkpoint it just wrote")
	var after: Dictionary = game._run_snapshot()
	_expect(after.player_health == saved_snapshot.player_health, "resume restores player health")
	_expect(after.player_hand.size() == saved_snapshot.player_hand.size(), "resume restores the hand")
	_expect(after.turn_number == saved_snapshot.turn_number, "resume restores the turn number")
	_expect(after.player_mana == saved_snapshot.player_mana, "resume restores mana")
	_expect(game.screen_name == "battle" and game.is_player_turn and not game.input_locked, "resume re-enters the player's turn ready to act")
	_expect(after.player_hand.size() > 0 and after.run_deck.size() > 0, "restored piles are non-empty")

	# Title screen offers continue when a save exists.
	game.show_title()
	await process_frame
	_expect(_find_button_named(game.screen_layer, &"TitleContinueButton") != null, "title offers continue while a run is suspended")
	_expect(_find_button_named(game.screen_layer, &"TitleStartButton") != null, "title still offers a fresh start")

	# A newer schema on disk is refused and left untouched.
	var future: Dictionary = ATOMIC_JSON.load_dictionary(TEST_PATH)
	future.schema_version = RUN_SAVE.SCHEMA_VERSION + 1
	ATOMIC_JSON.save_dictionary(TEST_PATH, future)
	_expect(not game.has_resumable_run(), "a newer schema file is not offered")
	_expect(not game.continue_run(), "continue is refused for a newer schema file")
	_expect(game.screen_name == "title", "a refused continue stays on the title screen")
	_expect(int(ATOMIC_JSON.load_dictionary(TEST_PATH).get("schema_version", 0)) == RUN_SAVE.SCHEMA_VERSION + 1, "the refused file is not overwritten")

	# Corruption is refused without deleting the broken file. The backup is
	# removed first, otherwise the atomic reader correctly falls back to it
	# (which is the existing backup-recovery behaviour, tested elsewhere).
	if FileAccess.file_exists(TEST_PATH + ATOMIC_JSON.BACKUP_SUFFIX):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH + ATOMIC_JSON.BACKUP_SUFFIX))
	var raw := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	raw.store_string("{ this is not json")
	raw.close()
	_expect(not game.has_resumable_run(), "a corrupt file is not offered")
	_expect(FileAccess.file_exists(TEST_PATH), "a corrupt file is left in place")

	# A finished run clears the save.
	_remove(TEST_PATH)
	ATOMIC_JSON.save_dictionary(TEST_PATH, RUN_SAVE.capture(_valid_snapshot()))
	_expect(game.continue_run(), "a valid snapshot resumes from disk")
	game.debug_force_defeat()
	await process_frame
	_expect(not FileAccess.file_exists(TEST_PATH), "finishing a run clears the saved run")
	_expect(not game.has_resumable_run(), "no run is offered after it finishes")

	_remove(TEST_PATH)
	game.queue_free()
	await process_frame


func _run() -> void:
	_test_pure_model()
	await _test_game_round_trip()
	print("[RUN_SAVE] %d checks" % checks)
	if failures.is_empty():
		print("[RUN_SAVE_PASS] snapshot capture, validation, rejection branches, sanitising, resume and clear validated")
		quit(0)
	else:
		print("[RUN_SAVE_FAIL] %d of %d checks failed" % [failures.size(), checks])
		quit(1)
