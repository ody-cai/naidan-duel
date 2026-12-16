class_name NaidanOverlayController
extends RefCounted

## Overlay / navigation state owner: pause menu, settings / rules / leaderboard
## / deck overlays and the service-history dialog. Owns the open flags and
## the actions that flip them; rendering, pause-tree control, drag reset and
## run resignation are injected callables so the controller needs no scene
## tree.


var pause_open: bool = false
var settings_open: bool = false
var rules_open: bool = false
var leaderboard_open: bool = false
var deck_overlay_open: bool = false
var service_history_open: bool = false

var hooks_ready: bool = false
var screen_name_fn: Callable = Callable()
var reset_drag_fn: Callable = Callable()
var hide_preview_fn: Callable = Callable()
var render_current_fn: Callable = Callable()
var render_battle_fn: Callable = Callable()
var render_title_fn: Callable = Callable()
var set_pause_router_active_fn: Callable = Callable()
var set_tree_paused_fn: Callable = Callable()
var resign_finish_fn: Callable = Callable()
var commit_chef_name_fn: Callable = Callable()


## Hooks keys: "screen_name" (returns the current screen name), "reset_drag",
## "hide_preview", "render_current", "render_battle", "render_title",
## "set_pause_router_active", "set_tree_paused", "resign_finish",
## "commit_chef_name".
func attach(hooks: Dictionary) -> void:
	screen_name_fn = hooks.get("screen_name", Callable())
	reset_drag_fn = hooks.get("reset_drag", Callable())
	hide_preview_fn = hooks.get("hide_preview", Callable())
	render_current_fn = hooks.get("render_current", Callable())
	render_battle_fn = hooks.get("render_battle", Callable())
	render_title_fn = hooks.get("render_title", Callable())
	set_pause_router_active_fn = hooks.get("set_pause_router_active", Callable())
	set_tree_paused_fn = hooks.get("set_tree_paused", Callable())
	resign_finish_fn = hooks.get("resign_finish", Callable())
	commit_chef_name_fn = hooks.get("commit_chef_name", Callable())
	hooks_ready = true


func _screen_name() -> String:
	return String(screen_name_fn.call()) if screen_name_fn.is_valid() else ""


func is_active_run_screen() -> bool:
	return _screen_name() in ["battle", "kitchen", "route"]


# -------------------------------------------------------------------- pause --

func open_pause_menu() -> void:
	if pause_open or not is_active_run_screen():
		return
	if reset_drag_fn.is_valid():
		reset_drag_fn.call()
	pause_open = true
	settings_open = false
	if set_pause_router_active_fn.is_valid():
		set_pause_router_active_fn.call(true)
	if render_current_fn.is_valid():
		render_current_fn.call()
	if set_tree_paused_fn.is_valid():
		set_tree_paused_fn.call(true)


## Drops pause/settings flags and lets the tree run again (no re-render).
func leave_pause_state() -> void:
	pause_open = false
	settings_open = false
	if set_pause_router_active_fn.is_valid():
		set_pause_router_active_fn.call(false)
	if set_tree_paused_fn.is_valid():
		set_tree_paused_fn.call(false)


func on_paused_escape_pressed() -> void:
	if not pause_open:
		return
	if settings_open:
		close_settings()
	else:
		resume_game()


func open_pause_settings() -> void:
	if not pause_open:
		return
	settings_open = true
	if render_current_fn.is_valid():
		render_current_fn.call()


func close_settings() -> void:
	settings_open = false
	if render_current_fn.is_valid():
		render_current_fn.call()


func resume_game() -> void:
	if not pause_open:
		return
	leave_pause_state()
	if render_current_fn.is_valid():
		render_current_fn.call()


func resign_run() -> void:
	if not pause_open or not is_active_run_screen():
		return
	leave_pause_state()
	if resign_finish_fn.is_valid():
		resign_finish_fn.call()


# ------------------------------------------------------------- battle dialog --

func open_service_history() -> void:
	if _screen_name() != "battle" or service_history_open:
		return
	if reset_drag_fn.is_valid():
		reset_drag_fn.call()
	if hide_preview_fn.is_valid():
		hide_preview_fn.call()
	service_history_open = true
	if render_battle_fn.is_valid():
		render_battle_fn.call()


func close_service_history() -> void:
	if not service_history_open:
		return
	service_history_open = false
	if render_battle_fn.is_valid():
		render_battle_fn.call()


# ------------------------------------------------------------------ title ----

func open_leaderboard() -> void:
	leaderboard_open = true
	if render_title_fn.is_valid():
		render_title_fn.call()


func close_leaderboard() -> void:
	if commit_chef_name_fn.is_valid():
		commit_chef_name_fn.call()
	leaderboard_open = false
	if render_title_fn.is_valid():
		render_title_fn.call()
