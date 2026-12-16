class_name NaidanSettingsController
extends RefCounted

## Settings state owner: motion mode, shake / flash / particles intensity,
## sound mute, animation speed, auto-accelerate and captions. Owns the values
## and the cycling actions; persistence, live tweak application and re-render
## are injected callables so the controller needs no scene tree.

const L10N := preload("res://scripts/localization.gd")
const JUICE_PROFILES := preload("res://scripts/card_battle_juice_profiles.gd")

var motion_mode: String = JUICE_PROFILES.MOTION_FULL
var reduce_motion: bool = false
var shake_intensity: float = 1.0
var flash_intensity: float = 1.0
var particle_density: float = 1.0
var sound_muted: bool = false
var animation_speed: float = 1.0
var auto_accelerate: bool = true
var captions_enabled: bool = true

var hooks_ready: bool = false
var apply_live_fn: Callable = Callable()
var save_fn: Callable = Callable()
var render_fn: Callable = Callable()
var set_banner_text_fn: Callable = Callable()
var play_sound_cue_fn: Callable = Callable()
var tweak_bool_fn: Callable = Callable()


## Hooks keys: "apply_live", "save", "render", "set_banner_text",
## "play_sound_cue", "tweak_bool".
func attach(hooks: Dictionary) -> void:
	apply_live_fn = hooks.get("apply_live", Callable())
	save_fn = hooks.get("save", Callable())
	render_fn = hooks.get("render", Callable())
	set_banner_text_fn = hooks.get("set_banner_text", Callable())
	play_sound_cue_fn = hooks.get("play_sound_cue", Callable())
	tweak_bool_fn = hooks.get("tweak_bool", Callable())
	hooks_ready = true


func _apply_live() -> void:
	if apply_live_fn.is_valid():
		apply_live_fn.call()


func _save() -> void:
	if save_fn.is_valid():
		save_fn.call()


func _render() -> void:
	if render_fn.is_valid():
		render_fn.call()


func intensity_name(value: float) -> String:
	return L10N.t("common.off") if value <= 0.1 else L10N.t("common.low") if value < 0.75 else L10N.t("common.full")


func effective_sound_muted() -> bool:
	var tweak_muted: bool = bool(tweak_bool_fn.call(&"audio.muted", false)) if tweak_bool_fn.is_valid() else false
	return sound_muted or tweak_muted


func toggle_motion() -> void:
	var modes := [JUICE_PROFILES.MOTION_FULL, JUICE_PROFILES.MOTION_REDUCED, JUICE_PROFILES.MOTION_MINIMAL]
	motion_mode = modes[(modes.find(motion_mode) + 1) % modes.size()]
	reduce_motion = motion_mode != JUICE_PROFILES.MOTION_FULL
	_apply_live()
	if set_banner_text_fn.is_valid():
		set_banner_text_fn.call(L10N.t("settings.motion_enabled", {"mode": L10N.t("settings.motion.%s" % motion_mode).to_upper()}))
	_save()
	_render()


func cycle_shake() -> void:
	shake_intensity = 0.5 if shake_intensity > 0.75 else 0.0 if shake_intensity > 0.1 else 1.0
	_apply_live()
	_save()
	_render()


func cycle_flash() -> void:
	flash_intensity = 0.5 if flash_intensity > 0.75 else 0.0 if flash_intensity > 0.1 else 1.0
	_apply_live()
	_save()
	_render()


func cycle_particles() -> void:
	particle_density = 0.5 if particle_density > 0.75 else 0.0 if particle_density > 0.1 else 1.0
	_apply_live()
	_save()
	_render()


func toggle_sound() -> void:
	sound_muted = not sound_muted
	_apply_live()
	if not effective_sound_muted() and play_sound_cue_fn.is_valid():
		play_sound_cue_fn.call()
	_save()
	_render()


func cycle_animation_speed() -> void:
	animation_speed = 1.5 if animation_speed < 1.25 else 2.0 if animation_speed < 1.75 else 1.0
	_apply_live()
	_save()
	_render()


func toggle_acceleration() -> void:
	auto_accelerate = not auto_accelerate
	_apply_live()
	_save()
	_render()


func toggle_captions() -> void:
	captions_enabled = not captions_enabled
	_apply_live()
	_save()
	_render()
