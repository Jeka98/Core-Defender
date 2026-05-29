extends Node

## Global audio — pooled SFX, music crossfade, loop layers (low HP, magnet).
## Autoload: [code]AudioManager[/code].


const CATALOG_PATH: String = "res://resources/audio/audio_catalog.tres"
const SFX_POOL_SIZE: int = 16

const MUSIC_FADE_SECONDS: float = 1.1
const PAUSED_MUSIC_VOLUME_SCALE: float = 0.45

## Linear 0.0–1.0 (converted to dB per bus).
@export_range(0.0, 1.0, 0.01) var master_volume: float = 1.0
@export_range(0.0, 1.0, 0.01) var sfx_volume: float = 1.0
@export_range(0.0, 1.0, 0.01) var music_volume: float = 1.0

var _catalog: AudioCatalog
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_index: int = 0
var _music_player: AudioStreamPlayer
var _music_fade_tween: Tween
var _current_music_track: StringName = &""
var _loop_players: Dictionary[StringName, AudioStreamPlayer] = {}
var _music_ducked: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_catalog = load(CATALOG_PATH) as AudioCatalog
	if _catalog == null:
		push_error("AudioManager: failed to load catalog at %s" % CATALOG_PATH)

	_build_sfx_pool()
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = &"Master"
	add_child(_music_player)

	EventBus.game_state_changed.connect(_on_game_state_changed)
	EventBus.game_over.connect(_on_game_over)
	EventBus.wave_started.connect(_on_wave_started)
	call_deferred(&"_bootstrap_music_for_current_state")


# --- Public API ---


func play_sfx(sfx_name: StringName, pitch_scale: float = 1.0, volume_db: float = 0.0) -> void:
	if sfx_name == &"" or _catalog == null:
		return

	var stream: AudioStream = _catalog.get_sfx(sfx_name)
	if stream == null:
		push_warning("AudioManager.play_sfx: unknown '%s'." % sfx_name)
		return

	var player: AudioStreamPlayer = _get_sfx_player()
	player.stream = stream
	player.pitch_scale = maxf(pitch_scale, 0.01)
	player.volume_db = volume_db + _get_sfx_bus_db()
	player.play()


func play_music(track_name: StringName, fade_seconds: float = MUSIC_FADE_SECONDS) -> void:
	if track_name == &"" or _catalog == null:
		return
	if _current_music_track == track_name and _music_player.playing:
		return

	var stream: AudioStream = _catalog.get_music(track_name)
	if stream == null:
		push_warning("AudioManager.play_music: unknown '%s'." % track_name)
		return

	_current_music_track = track_name
	var playback_stream: AudioStream = stream.duplicate()
	_set_stream_looped(playback_stream, true)
	_music_player.stream = playback_stream
	_apply_music_target_volume()

	if fade_seconds <= 0.0:
		_kill_music_tween()
		_music_player.volume_db = _get_music_bus_db()
		_music_player.play()
		return

	_kill_music_tween()
	var start_db: float = _music_player.volume_db if _music_player.playing else -40.0
	if not _music_player.playing:
		_music_player.volume_db = start_db
		_music_player.play()

	var target_db: float = _get_music_bus_db()
	_music_fade_tween = create_tween()
	_music_fade_tween.tween_property(_music_player, "volume_db", target_db, fade_seconds).set_trans(
		Tween.TRANS_SINE
	).set_ease(Tween.EASE_IN_OUT)


func stop_music(fade_seconds: float = MUSIC_FADE_SECONDS) -> void:
	_current_music_track = &""
	if not _music_player.playing:
		return

	_kill_music_tween()
	if fade_seconds <= 0.0:
		_music_player.stop()
		return

	var tween: Tween = create_tween()
	_music_fade_tween = tween
	tween.tween_property(_music_player, "volume_db", -40.0, fade_seconds).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_music_player.stop)


func start_loop_sfx(
	sfx_name: StringName,
	pitch_scale: float = 1.0,
	volume_db: float = 0.0,
) -> void:
	if sfx_name == &"" or _catalog == null:
		return

	if _loop_players.has(sfx_name):
		var existing: AudioStreamPlayer = _loop_players[sfx_name]
		if is_instance_valid(existing) and existing.playing:
			return

	var stream: AudioStream = _catalog.get_sfx(sfx_name)
	if stream == null:
		return

	var playback_stream: AudioStream = stream.duplicate()
	_set_stream_looped(playback_stream, true)

	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = "Loop_%s" % sfx_name
	player.stream = playback_stream
	player.pitch_scale = maxf(pitch_scale, 0.01)
	player.volume_db = volume_db + _get_sfx_bus_db()

	add_child(player)
	player.play()
	_loop_players[sfx_name] = player


func stop_loop_sfx(sfx_name: StringName, fade_seconds: float = 0.25) -> void:
	if not _loop_players.has(sfx_name):
		return

	var player: AudioStreamPlayer = _loop_players[sfx_name]
	_loop_players.erase(sfx_name)
	if player == null or not is_instance_valid(player):
		return

	if fade_seconds <= 0.0:
		player.queue_free()
		return

	var tween: Tween = create_tween()
	tween.tween_property(player, "volume_db", -40.0, fade_seconds)
	tween.tween_callback(player.queue_free)


func is_loop_playing(sfx_name: StringName) -> bool:
	if not _loop_players.has(sfx_name):
		return false
	var player: AudioStreamPlayer = _loop_players[sfx_name]
	return player != null and is_instance_valid(player) and player.playing


func connect_button_clicks(root: Node) -> void:
	if root == null:
		return
	for node: Node in root.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button == null:
			continue
		if button.has_meta(&"audio_click_connected"):
			continue
		button.set_meta(&"audio_click_connected", true)
		button.pressed.connect(_on_ui_button_pressed)


# --- Volume ---


func set_master_volume(linear: float) -> void:
	master_volume = clampf(linear, 0.0, 1.0)
	_apply_music_target_volume()
	_refresh_loop_volumes()


func set_sfx_volume(linear: float) -> void:
	sfx_volume = clampf(linear, 0.0, 1.0)
	_refresh_loop_volumes()


func set_music_volume(linear: float) -> void:
	music_volume = clampf(linear, 0.0, 1.0)
	_apply_music_target_volume()


# --- Internals ---


func _build_sfx_pool() -> void:
	for i: int in SFX_POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SfxPool_%d" % i
		add_child(player)
		_sfx_pool.append(player)


func _get_sfx_player() -> AudioStreamPlayer:
	var player: AudioStreamPlayer = _sfx_pool[_sfx_pool_index]
	_sfx_pool_index = (_sfx_pool_index + 1) % _sfx_pool.size()
	return player


func _get_sfx_bus_db() -> float:
	if master_volume <= 0.0 or sfx_volume <= 0.0:
		return -80.0
	return linear_to_db(master_volume * sfx_volume)


func _get_music_bus_db() -> float:
	if master_volume <= 0.0 or music_volume <= 0.0:
		return -80.0
	var scale: float = music_volume
	if _music_ducked:
		scale *= PAUSED_MUSIC_VOLUME_SCALE
	return linear_to_db(master_volume * scale)


func _apply_music_target_volume() -> void:
	if _music_player == null:
		return
	if _music_fade_tween == null or not _music_fade_tween.is_valid():
		_music_player.volume_db = _get_music_bus_db()


func _refresh_loop_volumes() -> void:
	var base_db: float = _get_sfx_bus_db()
	for sfx_name: StringName in _loop_players.keys():
		var player: AudioStreamPlayer = _loop_players[sfx_name]
		if player != null and is_instance_valid(player):
			player.volume_db = base_db - 6.0 if sfx_name == &"core_low_hp" else base_db - 10.0


func _kill_music_tween() -> void:
	if _music_fade_tween != null and _music_fade_tween.is_valid():
		_music_fade_tween.kill()
	_music_fade_tween = null


func _on_ui_button_pressed() -> void:
	play_sfx(&"button_click", randf_range(0.95, 1.05))


func _on_game_state_changed(_previous: StringName, new_state: StringName) -> void:
	match new_state:
		&"MENU":
			_music_ducked = false
			stop_all_gameplay_loops()
			play_music(&"menu_music")
		&"PLAYING":
			_music_ducked = false
			play_music(&"battle_music_1")
		&"PAUSED":
			_music_ducked = true
			_apply_music_target_volume()
		&"GAME_OVER":
			_music_ducked = false
			stop_all_gameplay_loops()
			stop_music(MUSIC_FADE_SECONDS)
		_:
			pass


func _on_game_over(_reason: StringName) -> void:
	play_sfx(&"game_over")
	var timer: SceneTreeTimer = get_tree().create_timer(0.35)
	timer.timeout.connect(_delayed_game_over_music)


func _delayed_game_over_music() -> void:
	if not is_instance_valid(self):
		return
	if GameManager.current_game_state == GameManager.GameState.GAME_OVER:
		play_music(&"menu_music", MUSIC_FADE_SECONDS * 1.2)


func _on_wave_started(_wave_number: int) -> void:
	play_sfx(&"wave_start", randf_range(0.98, 1.02))


func _set_stream_looped(stream: AudioStream, looped: bool) -> void:
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = (
			AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
		)
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = looped


func _bootstrap_music_for_current_state() -> void:
	match GameManager.current_game_state:
		GameManager.GameState.PLAYING:
			play_music(&"battle_music_1", 0.0)
		GameManager.GameState.MENU, GameManager.GameState.GAME_OVER:
			play_music(&"menu_music", 0.0)
		_:
			pass


func stop_all_gameplay_loops() -> void:
	stop_loop_sfx(&"core_low_hp", 0.15)
	stop_loop_sfx(&"essence_magnet_loop", 0.1)
