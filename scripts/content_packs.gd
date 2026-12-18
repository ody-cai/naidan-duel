extends Node
## Resource delivery for the split Web build.
##
## The main pack only carries scripts, UI fonts, the boot/title artwork and
## locale data so the title screen becomes interactive quickly. Two secondary
## packs are fetched and mounted afterwards:
##   content -> battle/kitchen/card/juice/tutorial/HUD art
##   audio   -> music, SFX and voiceover streams
## In editor/project-tree runs (and exports that still embed these files) the
## probe resolves immediately and the pack counts as loaded, so the same code
## runs without extra pack files.

signal state_changed(pack_id: String)
signal pack_loaded(pack_id: String)
signal pack_failed(pack_id: String, message: String)

const DB := preload("res://scripts/card_database.gd")

const PACK_IDS: Array[String] = ["content", "audio"]
const PACKS := {
	"content": {
		"probe": "res://assets/template/cardgame/battle_board.webp",
		"source_probe": "res://assets/template/cardgame/battle_board.webp",
		"file": "content.pck",
	},
	"audio": {
		"probe": "res://assets/template/cardgame/sfx/hover.wav",
		"source_probe": "res://assets/template/cardgame/sfx/hover.wav",
		"file": "audio.pck",
	},
}
const STATE_IDLE := "idle"
const STATE_LOADING := "loading"
const STATE_LOADED := "loaded"
const STATE_ERROR := "error"
const USER_PACK_DIR := "user://packs"
const REMOTE_PACK_DIR := "packs"
const PROGRESS_EMIT_INTERVAL_MSEC := 120
const WARM_ART_PER_FRAME := 2

var _state := {}
var _errors := {}
var _received := {}
var _total := {}
var _requests := {}
var _warm_queue: Array[String] = []
var _warm_active := false
var _last_progress_emit := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for pack_id: String in PACK_IDS:
		_state[pack_id] = STATE_IDLE
		_errors[pack_id] = ""
		_received[pack_id] = 0
		_total[pack_id] = 0
		if _pack_embedded(pack_id):
			_set_state(pack_id, STATE_LOADED, false)


func _pack_embedded(pack_id: String) -> bool:
	# Project-tree runs keep the raw source files on disk.
	if FileAccess.file_exists(String(PACKS[pack_id].source_probe)):
		return true
	# Exports where the resource is still part of the main pack.
	return ResourceLoader.exists(String(PACKS[pack_id].probe))


func is_loaded(pack_id: String) -> bool:
	return String(_state.get(pack_id, STATE_IDLE)) == STATE_LOADED


func all_loaded(pack_ids: Array = PACK_IDS) -> bool:
	for raw: Variant in pack_ids:
		if not is_loaded(String(raw)):
			return false
	return true


func state_of(pack_id: String) -> String:
	return String(_state.get(pack_id, STATE_IDLE))


func failure_message(pack_id: String) -> String:
	return String(_errors.get(pack_id, ""))


func failed_ids(pack_ids: Array = PACK_IDS) -> Array:
	var out: Array = []
	for raw: Variant in pack_ids:
		var pack_id := String(raw)
		if _state.get(pack_id, STATE_IDLE) == STATE_ERROR:
			out.append(pack_id)
	return out


## Start fetching idle packs without awaiting them. Safe to call repeatedly.
func prefetch(pack_ids: Array = PACK_IDS) -> void:
	for raw: Variant in pack_ids:
		var pack_id := String(raw)
		if PACKS.has(pack_id) and _state.get(pack_id, STATE_IDLE) == STATE_IDLE:
			_start(pack_id)


## Await until the pack is mounted. Retries previously failed packs.
func ensure(pack_id: String) -> bool:
	if not PACKS.has(pack_id):
		return true
	if _state.get(pack_id, STATE_IDLE) == STATE_LOADED:
		return true
	if _state.get(pack_id, STATE_IDLE) != STATE_LOADING:
		_start(pack_id)
	while _state.get(pack_id, STATE_IDLE) == STATE_LOADING:
		await state_changed
	return _state.get(pack_id, STATE_IDLE) == STATE_LOADED


## Starts every listed pack in parallel, then awaits all of them.
func ensure_all(pack_ids: Array = PACK_IDS) -> bool:
	var ok := true
	for raw: Variant in pack_ids:
		var pack_id := String(raw)
		if PACKS.has(pack_id) and _state.get(pack_id, STATE_IDLE) != STATE_LOADED and _state.get(pack_id, STATE_IDLE) != STATE_LOADING:
			_start(pack_id)
	for raw: Variant in pack_ids:
		if not await ensure(String(raw)):
			ok = false
	return ok


func retry_failed(pack_ids: Array = PACK_IDS) -> void:
	for raw: Variant in pack_ids:
		var pack_id := String(raw)
		if _state.get(pack_id, STATE_IDLE) == STATE_ERROR:
			_errors[pack_id] = ""
			_set_state(pack_id, STATE_IDLE)
			_start(pack_id)


## Short progress summary for UI labels: empty when ready, "45%" when the
## byte total is known, otherwise "%" omitted so callers show an indeterminate
## loading state.
func progress_text(pack_ids: Array = PACK_IDS) -> String:
	var pending := false
	var received := 0
	var total := 0
	for raw: Variant in pack_ids:
		var pack_id := String(raw)
		if not PACKS.has(pack_id) or _state.get(pack_id, STATE_IDLE) == STATE_LOADED:
			continue
		pending = true
		received += int(_received.get(pack_id, 0))
		total += int(_total.get(pack_id, 0))
	if not pending:
		return ""
	if total <= 0:
		return ""
	return "%d%%" % clampi(int(round(float(received) / float(total) * 100.0)), 0, 100)


func _set_state(pack_id: String, new_state: String, warm := true) -> void:
	if _state.get(pack_id, STATE_IDLE) == new_state:
		return
	_state[pack_id] = new_state
	state_changed.emit(pack_id)
	if new_state == STATE_LOADED:
		pack_loaded.emit(pack_id)
		if warm and pack_id == "content":
			_start_art_warmup()


func _start(pack_id: String) -> void:
	if not PACKS.has(pack_id):
		return
	if _state.get(pack_id, STATE_IDLE) == STATE_LOADED or _state.get(pack_id, STATE_IDLE) == STATE_LOADING:
		return
	_errors[pack_id] = ""
	_received[pack_id] = 0
	_total[pack_id] = 0
	_state[pack_id] = STATE_LOADING
	state_changed.emit(pack_id)
	if OS.has_feature("web"):
		_start_web_fetch(pack_id)
	else:
		_start_native_mount(pack_id)


func _start_native_mount(pack_id: String) -> void:
	var path := _native_pack_path(pack_id)
	var file_name := String(PACKS[pack_id].file)
	if path.is_empty():
		_fail(pack_id, "缺少资源包 %s" % file_name)
		return
	if not ProjectSettings.load_resource_pack(path, true):
		_fail(pack_id, "资源包 %s 挂载失败" % file_name)
		return
	_set_state(pack_id, STATE_LOADED)


func _native_pack_path(pack_id: String) -> String:
	var file_name := String(PACKS[pack_id].file)
	var override := OS.get_environment("NAIDAN_PACK_DIR")
	if not override.is_empty():
		var override_path := override.path_join(file_name)
		if FileAccess.file_exists(override_path):
			return override_path
	if OS.has_feature("editor"):
		var project_path := ProjectSettings.globalize_path("res://" + REMOTE_PACK_DIR).path_join(file_name)
		if FileAccess.file_exists(project_path):
			return project_path
	var beside_executable := OS.get_executable_path().get_base_dir().path_join(REMOTE_PACK_DIR).path_join(file_name)
	if FileAccess.file_exists(beside_executable):
		return beside_executable
	return ""


func _web_pack_url(pack_id: String) -> String:
	var relative := "%s/%s" % [REMOTE_PACK_DIR, String(PACKS[pack_id].file)]
	if OS.has_feature("web"):
		var absolute: Variant = JavaScriptBridge.eval("new URL(%s, window.location.href).href" % JSON.stringify(relative), true)
		if absolute is String and not String(absolute).is_empty():
			return String(absolute)
	return relative


func _start_web_fetch(pack_id: String) -> void:
	var request := HTTPRequest.new()
	request.name = "PackFetch_%s" % pack_id
	request.use_threads = false
	add_child(request)
	_requests[pack_id] = request
	request.request_completed.connect(_on_web_request_completed.bind(pack_id, request))
	var error := request.request(_web_pack_url(pack_id))
	if error != OK:
		_requests.erase(pack_id)
		request.queue_free()
		_fail(pack_id, "无法请求资源包 %s（%d）" % [String(PACKS[pack_id].file), error])


func _on_web_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, pack_id: String, request: HTTPRequest) -> void:
	_requests.erase(pack_id)
	if is_instance_valid(request):
		request.queue_free()
	var file_name := String(PACKS[pack_id].file)
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or body.is_empty():
		_fail(pack_id, "资源包 %s 下载失败（%d/%d）" % [file_name, result, response_code])
		return
	DirAccess.make_dir_recursive_absolute(USER_PACK_DIR)
	var path := USER_PACK_DIR.path_join(file_name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_fail(pack_id, "无法写入资源包 %s" % file_name)
		return
	file.store_buffer(body)
	file.close()
	_received[pack_id] = body.size()
	_total[pack_id] = body.size()
	if not ProjectSettings.load_resource_pack(path, true):
		_fail(pack_id, "资源包 %s 无法挂载" % file_name)
		return
	_set_state(pack_id, STATE_LOADED)


func _fail(pack_id: String, message: String) -> void:
	_errors[pack_id] = message
	_state[pack_id] = STATE_ERROR
	state_changed.emit(pack_id)
	pack_failed.emit(pack_id, message)


func _process(_delta: float) -> void:
	_update_download_progress()
	_process_art_warmup()


func _update_download_progress() -> void:
	if _requests.is_empty():
		return
	var changed := false
	for key: Variant in _requests.keys():
		var request: HTTPRequest = _requests.get(key)
		if not is_instance_valid(request):
			continue
		var received := request.get_downloaded_bytes()
		var total := request.get_body_size()
		if received != int(_received[key]) or total != int(_total[key]):
			_received[key] = received
			_total[key] = total
			changed = true
	if not changed:
		return
	var now := Time.get_ticks_msec()
	if now - _last_progress_emit < PROGRESS_EMIT_INTERVAL_MSEC:
		return
	_last_progress_emit = now
	for key: Variant in _requests.keys():
		state_changed.emit(String(key))


func _start_art_warmup() -> void:
	if not _warm_queue.is_empty():
		return
	_warm_queue.assign(DB.art_ids())
	_warm_active = true


func _process_art_warmup() -> void:
	if not _warm_active:
		return
	for _index in range(WARM_ART_PER_FRAME):
		if _warm_queue.is_empty():
			_warm_active = false
			return
		DB.art(String(_warm_queue.pop_back()))
