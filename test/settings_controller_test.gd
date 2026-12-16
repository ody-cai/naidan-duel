extends SceneTree

## NaidanSettingsController unit tests: state ownership and cycling actions
## asserted on the controller with fake hooks — no Control, no scene tree.

const CONTROLLER := preload("res://scripts/settings_controller.gd")
const L10N := preload("res://scripts/localization.gd")
const JUICE_PROFILES := preload("res://scripts/card_battle_juice_profiles.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [message, expected, actual])
		push_error("[SETTINGS_CTRL_FAIL] " + failures.back())


func _world(tweak_muted := false) -> Dictionary:
	var order: Array = []
	var banners: Array = []
	var state := {"cue": 0}
	var controller = CONTROLLER.new()
	controller.attach({
		"apply_live": func() -> void: order.append("apply"),
		"save": func() -> void: order.append("save"),
		"render": func() -> void: order.append("render"),
		"set_banner_text": func(text: String) -> void: banners.append(text); order.append("banner"),
		"play_sound_cue": func() -> void: state.cue += 1,
		"tweak_bool": func(_id: StringName, _fallback: bool) -> bool: return tweak_muted,
	})
	return {"controller": controller, "order": order, "banners": banners, "state": state}


func _test_motion() -> void:
	var w := _world()
	var c = w.controller
	_eq([c.motion_mode, c.reduce_motion], [JUICE_PROFILES.MOTION_FULL, false], "motion starts at full without reduced motion")
	c.toggle_motion()
	_eq([c.motion_mode, c.reduce_motion], [JUICE_PROFILES.MOTION_REDUCED, true], "toggling motion steps to reduced")
	_eq(w.order, ["apply", "banner", "save", "render"], "toggling motion applies live state, sets the banner, saves, then re-renders")
	_eq(w.banners.back(), L10N.t("settings.motion_enabled", {"mode": L10N.t("settings.motion.reduced").to_upper()}), "the motion banner announces the new mode")
	c.toggle_motion()
	_eq([c.motion_mode, c.reduce_motion], [JUICE_PROFILES.MOTION_MINIMAL, true], "toggling motion again steps to minimal")
	c.toggle_motion()
	_eq([c.motion_mode, c.reduce_motion], [JUICE_PROFILES.MOTION_FULL, false], "motion wraps back to full")


func _test_intensity_cycles() -> void:
	var w := _world()
	var c = w.controller
	c.cycle_shake()
	_eq(c.shake_intensity, 0.5, "shake cycles full to half")
	c.cycle_shake()
	_eq(c.shake_intensity, 0.0, "shake cycles half to off")
	c.cycle_shake()
	_eq(c.shake_intensity, 1.0, "shake cycles off to full")
	c.cycle_flash()
	c.cycle_flash()
	_eq(c.flash_intensity, 0.0, "flash cycles full -> half -> off")
	c.cycle_particles()
	_eq(c.particle_density, 0.5, "particles cycle full to half")
	c.cycle_animation_speed()
	_eq(c.animation_speed, 1.5, "animation speed cycles 1.0 to 1.5")
	c.cycle_animation_speed()
	_eq(c.animation_speed, 2.0, "animation speed cycles 1.5 to 2.0")
	c.cycle_animation_speed()
	_eq(c.animation_speed, 1.0, "animation speed wraps to 1.0")
	var expected_order: Array = []
	for cycle_index in range(9):
		expected_order.append_array(["apply", "save", "render"])
	_eq(w.order, expected_order, "each of the eight cycles applies, saves and re-renders")


func _test_toggles_and_names() -> void:
	var w := _world()
	var c = w.controller
	c.toggle_sound()
	_eq([c.sound_muted, w.state.cue], [true, 0], "muting sound does not play the confirmation cue")
	c.toggle_sound()
	_eq([c.sound_muted, w.state.cue], [false, 1], "unmuting plays the confirmation cue")
	c.toggle_acceleration()
	_eq(c.auto_accelerate, false, "auto-accelerate toggles off from its default on")
	c.toggle_captions()
	_eq(c.captions_enabled, false, "captions toggle off from their default on")
	_eq(c.effective_sound_muted(), false, "sound is not effectively muted when neither flag is set")
	_eq(c.intensity_name(0.0), L10N.t("common.off"), "intensity name off")
	_eq(c.intensity_name(0.5), L10N.t("common.low"), "intensity name low")
	_eq(c.intensity_name(1.0), L10N.t("common.full"), "intensity name full")

	var muted_w := _world(true)
	var mc = muted_w.controller
	_eq(mc.effective_sound_muted(), true, "the global audio.muted tweak mutes sound")
	mc.toggle_sound()
	mc.toggle_sound()
	_eq(muted_w.state.cue, 0, "no cue is played while the global mute tweak is on")


func _run() -> void:
	_test_motion()
	_test_intensity_cycles()
	_test_toggles_and_names()
	print("[SETTINGS_CTRL] %d checks" % checks)
	if failures.is_empty():
		print("[SETTINGS_CTRL_PASS] settings state ownership and cycling validated with fake hooks")
		quit(0)
	else:
		print("[SETTINGS_CTRL_FAIL] %d of %d checks failed" % [failures.size(), checks])
		quit(1)
