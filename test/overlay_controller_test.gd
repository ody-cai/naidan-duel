extends SceneTree

## NaidanOverlayController unit tests: pause/settings/history/leaderboard
## flag ownership and transitions on the controller with fake hooks.

const CONTROLLER := preload("res://scripts/overlay_controller.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [message, expected, actual])
		push_error("[OVERLAY_CTRL_FAIL] " + failures.back())


func _world(screen := "battle") -> Dictionary:
	var env := {"screen": screen, "drag": 0, "preview": 0, "cur": 0, "bat": 0, "tit": 0}
	var calls := {"router": [], "paused": [], "resign": 0, "commit": 0}
	var controller = CONTROLLER.new()
	controller.attach({
		"screen_name": func() -> String: return String(env.screen),
		"reset_drag": func() -> void: env.drag += 1,
		"hide_preview": func() -> void: env.preview += 1,
		"render_current": func() -> void: env.cur += 1,
		"render_battle": func() -> void: env.bat += 1,
		"render_title": func() -> void: env.tit += 1,
		"set_pause_router_active": func(active: bool) -> void: calls.router.append(active),
		"set_tree_paused": func(paused: bool) -> void: calls.paused.append(paused),
		"resign_finish": func() -> void: calls.resign += 1,
		"commit_chef_name": func() -> void: calls.commit += 1,
	})
	return {"controller": controller, "env": env, "calls": calls}


func _test_pause_flow() -> void:
	var w := _world()
	var c = w.controller
	var calls = w.calls
	var env = w.env
	_eq(c.is_active_run_screen(), true, "battle is an active run screen")
	env.screen = "kitchen"
	_eq(c.is_active_run_screen(), true, "kitchen is an active run screen")
	env.screen = "title"
	_eq(c.is_active_run_screen(), false, "title is not an active run screen")
	env.screen = "battle"

	c.open_pause_menu()
	_eq([c.pause_open, c.settings_open], [true, false], "opening the pause menu sets pause and clears settings")
	_eq([env.drag, env.cur, calls.router, calls.paused], [1, 1, [true], [true]], "opening pause resets drag, activates the router, re-renders and pauses the tree")
	c.open_pause_menu()
	_eq([env.drag, env.cur], [1, 1], "opening pause again is ignored")

	c.on_paused_escape_pressed()
	_eq([c.pause_open, c.settings_open], [false, false], "escape resumes when settings are closed")
	_eq([calls.router, calls.paused, env.cur], [[true, false], [true, false], 2], "resuming restores the router, unpauses the tree and re-renders")

	env.screen = "title"
	c.open_pause_menu()
	_eq(c.pause_open, false, "pause cannot open on a non-run screen")
	env.screen = "battle"

	c.open_pause_menu()
	c.open_pause_settings()
	_eq(c.settings_open, true, "pause settings open inside the pause menu")
	c.on_paused_escape_pressed()
	_eq([c.settings_open, c.pause_open], [false, true], "escape closes settings first, keeping pause open")
	c.open_pause_settings()
	c.on_paused_escape_pressed()
	_eq([c.settings_open, c.pause_open], [false, true], "escape closes settings again while pause stays open")
	c.on_paused_escape_pressed()
	_eq([c.pause_open, c.settings_open], [false, false], "escape with settings closed resumes the game")

	# resign from pause
	c.open_pause_menu()
	c.resign_run()
	_eq([c.pause_open, c.settings_open, calls.resign], [false, false, 1], "resigning leaves pause state and finishes the run")
	_eq([calls.paused.back(), calls.router.back()], [false, false], "resigning unpauses the tree and disables the router")
	c.pause_open = true
	env.screen = "title"
	c.resign_run()
	_eq(calls.resign, 1, "resigning outside a run screen does nothing")
	env.screen = "battle"
	c.pause_open = false

	# closing settings directly
	c.settings_open = true
	c.close_settings()
	_eq(c.settings_open, false, "closing settings clears the flag")


func _test_history_and_leaderboard() -> void:
	var w := _world("battle")
	var c = w.controller
	var calls = w.calls
	var env = w.env
	c.open_service_history()
	_eq([c.service_history_open, env.drag, env.preview, env.bat], [true, 1, 1, 1], "opening history resets drag, hides preview and re-renders battle")
	c.open_service_history()
	_eq(env.bat, 1, "opening history twice is ignored")
	c.close_service_history()
	_eq([c.service_history_open, env.bat], [false, 2], "closing history clears the flag and re-renders")
	c.close_service_history()
	_eq(env.bat, 2, "closing history twice is ignored")

	env.screen = "kitchen"
	c.open_service_history()
	_eq(c.service_history_open, false, "history only opens in battle")

	c.open_leaderboard()
	_eq([c.leaderboard_open, env.tit], [true, 1], "opening the leaderboard re-renders the title")
	c.close_leaderboard()
	_eq([c.leaderboard_open, env.tit, calls.commit], [false, 2, 1], "closing the leaderboard commits the chef name and re-renders")

	c.rules_open = true
	c.deck_overlay_open = true
	_eq([c.rules_open, c.deck_overlay_open], [true, true], "rules and deck overlay flags are owned by the controller")


func _run() -> void:
	_test_pause_flow()
	_test_history_and_leaderboard()
	print("[OVERLAY_CTRL] %d checks" % checks)
	if failures.is_empty():
		print("[OVERLAY_CTRL_PASS] pause, settings, history and leaderboard flags/transitions validated")
		quit(0)
	else:
		print("[OVERLAY_CTRL_FAIL] %d of %d checks failed" % [failures.size(), checks])
		quit(1)
