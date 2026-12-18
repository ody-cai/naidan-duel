extends SceneTree

const DB := preload("res://scripts/card_database.gd")
const PACKS := preload("res://scripts/content_packs.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("[CONTENT_PACKS_FAIL] " + message)


func _run() -> void:
	# Lazy card art: cached on first request, unknown ids stay null.
	DB.clear_art_cache()
	_expect(DB.art_ids().size() == 58, "all authored art ids are registered")
	_expect(DB.art("missing_art_id") == null, "unknown art ids resolve to null")
	var board_a: Texture2D = DB.art("battle_board")
	var board_b: Texture2D = DB.art("battle_board")
	_expect(board_a != null and board_a == board_b, "card art loads on demand and is cached")
	_expect(board_a.get_size().x > 0.0, "lazy card art decodes to a usable texture")
	_expect(DB.art("title_kitchen") != null, "title art still resolves without preloading everything")
	for art_id: String in DB.art_ids():
		_expect(DB.art(art_id) != null, "art id %s resolves" % art_id)

	# Lazy audio: path tables replace startup preloads.
	var juice = preload("res://scripts/juice_director.gd").new()
	_expect(juice.SFX_PATHS.size() == juice.SFX_KINDS.size(), "every authored SFX cue has a path")
	for kind: Variant in juice.SFX_KINDS:
		_expect(juice.sfx_stream(String(kind)) is AudioStreamWAV, "SFX %s loads on demand" % String(kind))
	_expect(juice.sfx_stream("not_a_cue") == null, "unknown SFX cues resolve to null")
	_expect(juice.voiceover_stream("legendary_summon") is AudioStreamWAV, "voiceover streams load on demand")
	_expect(juice.voiceover_stream("missing") == null, "unknown voiceover cues resolve to null")
	_expect(juice.bgm_stream() is AudioStreamOggVorbis, "BGM loads on demand")
	juice.free()

	# Split-pack controller: in project-tree runs every pack is embedded, so it
	# reports ready without touching the network and the gated entry points work.
	var packs := PACKS.new()
	packs.name = "ContentPacksTest"
	root.add_child(packs)
	await process_frame
	_expect(packs.is_loaded("content") and packs.is_loaded("audio"), "embedded resources count as loaded")
	_expect(packs.all_loaded(), "all gameplay packs report ready in project-tree runs")
	_expect(packs.progress_text().is_empty(), "loaded packs need no progress text")
	_expect(packs.failed_ids().is_empty(), "loaded packs report no failures")
	var ensured: bool = await packs.ensure_all()
	_expect(ensured, "ensure_all resolves immediately when packs are embedded")

	var packed_scene := load("res://scenes/card_game.tscn") as PackedScene
	_expect(packed_scene != null, "card game scene loads")
	if packed_scene != null:
		var game := packed_scene.instantiate()
		root.add_child(game)
		await process_frame
		await process_frame
		game.sound_muted = true
		_expect(game.gameplay_packs_ready(), "game reports ready packs in project-tree runs")
		_expect(game.pack_status_text().is_empty(), "title shows no pack loading hint when ready")
		var status_label := game.screen_layer.find_child("TitlePackStatus", true, false) as Label
		_expect(status_label != null and not status_label.visible, "title pack status label hides once loaded")
		# Gated entry points pass straight through when packs are ready.
		game.request_start_new_run(4242)
		await process_frame
		_expect(game.run_active and game.screen_name == "battle", "request_start_new_run starts a run after packs are ready")
		game.pack_gate_panel = null
		game.queue_free()
		await process_frame

	packs.queue_free()
	await process_frame
	if failures > 0:
		push_error("[CONTENT_PACKS_FAIL] %d assertions failed" % failures)
		quit(1)
		return
	print("[CONTENT_PACKS_PASS] lazy art/audio caches, split-pack status and gated run start validated")
	quit(0)
