extends Node
## Centralized music and SFX manager with web-player audio unlock and SFX pooling.

const MUSIC_PATH := "res://assets/audio/green_valley_theme.ogg"
const SFX_PATHS := {
	"flap": "res://assets/audio/sfx_flap.wav",
	"score": "res://assets/audio/sfx_score.wav",
	"coin": "res://assets/audio/sfx_coin.wav",
	"hit": "res://assets/audio/sfx_hit.wav",
	"button": "res://assets/audio/sfx_button.wav",
	"new_best": "res://assets/audio/sfx_new_best.wav",
	"ability_dash": "res://assets/audio/sfx_ability_dash.wav",
	"ability_shield": "res://assets/audio/sfx_ability_shield.wav",
	"ability_shield_break": "res://assets/audio/sfx_ability_shield_break.wav",
	"ability_phoenix": "res://assets/audio/sfx_ability_phoenix.wav",
	"ability_ghost": "res://assets/audio/sfx_ability_ghost.wav",
	"ability_coin_aura": "res://assets/audio/sfx_ability_coin_aura.wav",
	"ability_frost": "res://assets/audio/sfx_ability_frost.wav",
	"ability_magnet": "res://assets/audio/sfx_ability_magnet.wav",
	"ability_end": "res://assets/audio/sfx_ability_end.wav",
	"bird_select": "res://assets/audio/sfx_bird_select.wav",
	"equip": "res://assets/audio/sfx_equip.wav",
	"purchase": "res://assets/audio/sfx_purchase.wav",
	"legendary_select": "res://assets/audio/sfx_legendary_select.wav",
}

const SFX_POOL_SIZE := 10

var _music_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _sfx_index: int = 0
var _music_started_deferred: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.autoplay = false
	_music_player.volume_db = -9.0
	add_child(_music_player)

	if ResourceLoader.exists(MUSIC_PATH):
		var music_stream: AudioStream = load(MUSIC_PATH)
		if music_stream is AudioStreamOggVorbis:
			music_stream.loop = true
		_music_player.stream = music_stream

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.autoplay = false
		add_child(p)
		_sfx_pool.append(p)

	for key in SFX_PATHS.keys():
		var path: String = SFX_PATHS[key]
		if ResourceLoader.exists(path):
			_sfx_streams[key] = load(path)

	if SaveManager != null:
		SaveManager.save_loaded.connect(_sync_music_state)
		SaveManager.profile_changed.connect(_sync_music_state)

	_start_music_deferred()


func _start_music_deferred() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_music_started_deferred = true
	_sync_music_state()


func _input(event: InputEvent) -> void:
	if not _music_started_deferred:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey:
		if event.is_pressed() and _should_play_music() and not _music_player.playing:
			_music_player.play()


func _should_play_music() -> bool:
	if _music_player == null or _music_player.stream == null:
		return false
	if SaveManager != null and not SaveManager.is_music_enabled():
		return false
	return true


func _sync_music_state() -> void:
	if _music_player == null:
		return
	var m_vol: float = SaveManager.get_music_volume() if SaveManager != null else 0.85
	_music_player.volume_db = -9.0 + linear_to_db(maxf(0.01, m_vol))
	if _should_play_music() and m_vol > 0.005:
		if _music_started_deferred and not _music_player.playing:
			_music_player.play()
	else:
		if _music_player.playing:
			_music_player.stop()


func set_music_volume(vol: float) -> void:
	if SaveManager != null:
		SaveManager.set_music_volume(clampf(vol, 0.0, 1.0))
	_sync_music_state()


func set_sfx_volume(vol: float) -> void:
	if SaveManager != null:
		SaveManager.set_sfx_volume(clampf(vol, 0.0, 1.0))


func play_sfx(sfx_name: String, pitch_jitter: float = 0.05, volume_db: float = -3.0, base_pitch: float = 1.0) -> void:
	if SaveManager != null and not SaveManager.is_sfx_enabled():
		return
	var s_vol: float = SaveManager.get_sfx_volume() if SaveManager != null else 0.90
	if s_vol <= 0.005:
		return
	if not _sfx_streams.has(sfx_name) or _sfx_pool.is_empty():
		return
	var player: AudioStreamPlayer = _sfx_pool[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_pool.size()
	player.stream = _sfx_streams[sfx_name]
	player.volume_db = volume_db + linear_to_db(maxf(0.01, s_vol))
	if pitch_jitter > 0.0:
		player.pitch_scale = base_pitch * randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	else:
		player.pitch_scale = base_pitch
	player.play()


func play_flap() -> void:
	play_sfx("flap", 0.08, -4.5)


func play_score() -> void:
	play_sfx("score", 0.03, -2.5)


func play_coin(is_bright: bool = false) -> void:
	if is_bright:
		play_sfx("coin", 0.04, -2.5, 1.24)
	else:
		play_sfx("coin", 0.06, -3.5, 1.0)


func play_hit() -> void:
	play_sfx("hit", 0.04, -1.5)


func play_button() -> void:
	play_sfx("button", 0.04, -4.0)


func play_new_best() -> void:
	play_sfx("new_best", 0.0, -2.0)


func play_ability_dash() -> void:
	play_sfx("ability_dash", 0.03, -2.0)


func play_ability_shield() -> void:
	play_sfx("ability_shield", 0.02, -2.5)


func play_ability_shield_break() -> void:
	play_sfx("ability_shield_break", 0.03, -1.5)


func play_ability_phoenix() -> void:
	play_sfx("ability_phoenix", 0.0, -1.5)


func play_ability_ghost() -> void:
	play_sfx("ability_ghost", 0.02, -2.5)


func play_ability_coin_aura() -> void:
	play_sfx("ability_coin_aura", 0.0, -2.5)


func play_ability_frost() -> void:
	play_sfx("ability_frost", 0.02, -2.5)


func play_ability_magnet() -> void:
	play_sfx("ability_magnet", 0.02, -2.5)


func play_ability_end() -> void:
	play_sfx("ability_end", 0.02, -4.5)


func play_bird_select() -> void:
	play_sfx("bird_select", 0.03, -3.5)


func play_equip() -> void:
	play_sfx("equip", 0.02, -2.5)


func play_purchase() -> void:
	play_sfx("purchase", 0.0, -2.0)


func play_legendary_select() -> void:
	play_sfx("legendary_select", 0.0, -2.0)


func toggle_music() -> bool:
	var next_val: bool = not SaveManager.is_music_enabled()
	SaveManager.set_music_enabled(next_val)
	_sync_music_state()
	return next_val


func toggle_sfx() -> bool:
	var next_val: bool = not SaveManager.is_sfx_enabled()
	SaveManager.set_sfx_enabled(next_val)
	if next_val:
		play_button()
	return next_val
