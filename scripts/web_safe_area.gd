extends RefCounted
## Browser CSS safe area insets (in CSS pixels) converted into logical
## viewport units. With the project in `expand` stretch mode the logical
## viewport spans the whole window at a uniform scale, so insets simply divide
## by that scale; the 16:9 canvas itself is centered inside this viewport by
## `battle_layout.gd` and the remaining area shows the extended backdrop.

signal changed

var _callback: JavaScriptObject


static func read_insets(design_size: Vector2) -> Vector4:
	if not OS.has_feature("web"):
		return Vector4.ZERO
	var payload: Variant = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.__manusSafeInsets || {})", true)))
	if not payload is Dictionary or design_size.x <= 0.0 or design_size.y <= 0.0:
		return Vector4.ZERO
	var css_width := _number(payload, "cssWidth")
	var css_height := _number(payload, "cssHeight")
	if css_width <= 0.0 or css_height <= 0.0:
		return Vector4.ZERO
	return insets_from_css(
		Vector2(css_width, css_height),
		design_size,
		Vector4(
			_number(payload, "left"),
			_number(payload, "top"),
			_number(payload, "right"),
			_number(payload, "bottom")
		)
	)


## Converts CSS pixel insets into logical viewport units for a canvas that
## spans the whole window at a uniform `expand`-mode scale. Pure, for tests.
static func insets_from_css(css_size: Vector2, design_size: Vector2, css_insets: Vector4) -> Vector4:
	if css_size.x <= 0.0 or css_size.y <= 0.0 or design_size.x <= 0.0 or design_size.y <= 0.0:
		return Vector4.ZERO
	var canvas_scale := minf(css_size.x / design_size.x, css_size.y / design_size.y)
	if canvas_scale <= 0.0:
		return Vector4.ZERO
	return Vector4(
		maxf(0.0, css_insets.x) / canvas_scale,
		maxf(0.0, css_insets.y) / canvas_scale,
		maxf(0.0, css_insets.z) / canvas_scale,
		maxf(0.0, css_insets.w) / canvas_scale
	)


static func _number(payload: Dictionary, key: String) -> float:
	var value: Variant = payload.get(key, 0.0)
	if not (value is float or value is int):
		return 0.0
	return maxf(0.0, float(value)) if is_finite(float(value)) else 0.0


func start() -> void:
	if not OS.has_feature("web") or _callback != null:
		return
	_callback = JavaScriptBridge.create_callback(_on_changed)
	JavaScriptBridge.get_interface("window").addEventListener("manus-safe-insets-changed", _callback)


func stop() -> void:
	if not OS.has_feature("web") or _callback == null:
		return
	JavaScriptBridge.get_interface("window").removeEventListener("manus-safe-insets-changed", _callback)
	_callback = null


func _on_changed(_arguments: Array) -> void:
	changed.emit()
