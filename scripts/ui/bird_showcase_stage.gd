class_name BirdShowcaseStage
extends Control
## Premium animated 3D-style Bird Character Showcase Stage.
## Renders multi-layer animated sky parallax (mountains, waterfalls, hills, drifting clouds,
## sunbeams, rarity-reactive lighting & particles), a glowing pedestal + soft shadow,
## live wing-flapping spritesheet animation with natural blinking, smooth exit/enter
## bird switching transitions, live Hat/Trail/Accessory preview, and interactive
## TRY ABILITY demonstrations for all 8 birds without consuming gameplay resources.

signal ability_demo_state_changed(is_active: bool, caption: String)

const BG_SKY_PATH := "res://assets/backgrounds/green_valley_sky.png"
const BG_FAR_MTN_A := "res://assets/backgrounds/emerald_far_mountains_a.png"
const BG_FAR_MTN_B := "res://assets/backgrounds/emerald_far_mountains_b.png"
const BG_WATERFALL := "res://assets/backgrounds/emerald_seg_waterfall.png"
const BG_HILLS := "res://assets/backgrounds/green_valley_hills.png"
const CLOUD_PATHS := [
	"res://assets/environments/cloud_puff_1.png",
	"res://assets/environments/cloud_puff_2.png",
	"res://assets/environments/cloud_puff_3.png",
]
const COIN_TEX_PATH := "res://assets/icons/coin_icon.png"

@export var full_screen_mode: bool = false
@export var bird_anchor_ratio: Vector2 = Vector2(0.5, 0.5)
@export var bird_size_scale: float = 1.0
@export var show_bird: bool = true

var _bird_data: Dictionary = {}
var _bird_tex: Texture2D
var _sheet_tex: Texture2D
var _sheet_cols: int = 6
var _sheet_frame_w: int = 320
var _sheet_frame_h: int = 320
var _sheet_total_frames: int = 28
var _flap_frames: Array = [0]
var _flap_fps: float = 14.0
var _blink_frame: int = 0
var _has_sheet: bool = false

# Outgoing bird ghost for smooth exit/enter flying transitions
var _prev_bird_tex: Texture2D
var _prev_exit_t: float = 1.0
var _enter_t: float = 1.0
var _switch_dir: float = 1.0

var _theme_id: String = "valley"
var _bird_id: String = "sky_robin"
var _rarity: String = "Common"
var _rarity_color: Color = Color(0.18, 0.72, 0.56)
var _accent: Color = Color(0.22, 0.78, 0.76)

var _time: float = 0.0
var _anim_phase: float = 0.0
var _smooth_speed_mult: float = 0.92
var _select_pop: float = 0.0
var _cheer_timer: float = 0.0
var _blink_cooldown: float = 2.8
var _blink_timer: float = 0.0

var _preview_hat_override: Dictionary = {}
var _preview_trail_override: Dictionary = {}
var _preview_accessory_override: Dictionary = {}

# Parallax & atmospheric textures
var _sky_tex: Texture2D
var _far_mtn_a_tex: Texture2D
var _far_mtn_b_tex: Texture2D
var _waterfall_tex: Texture2D
var _hills_tex: Texture2D
var _cloud_texes: Array[Texture2D] = []
var _coin_tex: Texture2D

var _clouds: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _cheer_sparks: Array[Dictionary] = []

# TRY ABILITY live demonstration state (completely decoupled from gameplay)
var _demo_active: bool = false
var _demo_ability_id: String = ""
var _demo_caption: String = ""
var _demo_timer: float = 0.0
var _demo_duration: float = 3.2
var _demo_coins: Array[Dictionary] = []


func get_demo_caption() -> String:
	return _demo_caption if _demo_active else ""


func _ready() -> void:
	if not full_screen_mode:
		custom_minimum_size = Vector2(0.0, 220.0)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS if full_screen_mode else Control.MOUSE_FILTER_STOP
	_load_environment_textures()
	_seed_clouds()
	_seed_particles()


func _load_environment_textures() -> void:
	if ResourceLoader.exists(BG_SKY_PATH):
		_sky_tex = load(BG_SKY_PATH) as Texture2D
	if ResourceLoader.exists(BG_FAR_MTN_A):
		_far_mtn_a_tex = load(BG_FAR_MTN_A) as Texture2D
	if ResourceLoader.exists(BG_FAR_MTN_B):
		_far_mtn_b_tex = load(BG_FAR_MTN_B) as Texture2D
	if ResourceLoader.exists(BG_WATERFALL):
		_waterfall_tex = load(BG_WATERFALL) as Texture2D
	if ResourceLoader.exists(BG_HILLS):
		_hills_tex = load(BG_HILLS) as Texture2D
	if ResourceLoader.exists(COIN_TEX_PATH):
		_coin_tex = load(COIN_TEX_PATH) as Texture2D
	_cloud_texes.clear()
	for p in CLOUD_PATHS:
		if ResourceLoader.exists(p):
			var ct := load(p) as Texture2D
			if ct != null:
				_cloud_texes.append(ct)


func _seed_clouds() -> void:
	_clouds.clear()
	for i in range(6):
		_clouds.append({
			"x": float(i) / 6.0 + randf_range(-0.06, 0.06),
			"y": randf_range(0.06, 0.34),
			"scale": randf_range(0.55, 1.15),
			"spd": randf_range(0.010, 0.024),
			"tex_idx": i % maxi(1, _cloud_texes.size()),
			"alpha": randf_range(0.55, 0.85),
		})


func set_preview_hat(hat_data: Dictionary) -> void:
	_preview_hat_override = hat_data
	_select_pop = 0.55
	queue_redraw()


func set_preview_trail(trail_data: Dictionary) -> void:
	_preview_trail_override = trail_data
	_select_pop = 0.55
	queue_redraw()


func set_preview_accessory(acc_data: Dictionary) -> void:
	_preview_accessory_override = acc_data
	_select_pop = 0.55
	queue_redraw()


func clear_cosmetic_previews() -> void:
	_preview_hat_override = {}
	_preview_trail_override = {}
	_preview_accessory_override = {}
	queue_redraw()


func is_demo_active() -> bool:
	return _demo_active


func stop_ability_demo() -> void:
	if _demo_active:
		_demo_active = false
		_demo_caption = ""
		_demo_timer = 0.0
		_demo_coins.clear()
		ability_demo_state_changed.emit(false, "")
		queue_redraw()


func trigger_ability_demo() -> void:
	var ab_id := str(_bird_data.get("ability_id", "balanced_flight"))
	var ab_name := str(_bird_data.get("ability_name", "Balanced Flight"))
	_demo_active = true
	_demo_ability_id = ab_id
	_demo_timer = 0.0
	_demo_duration = 3.2
	_select_pop = 0.65
	_demo_coins.clear()

	# Seed virtual coins for Coin Magnet & Coin Aura previews
	if ab_id == "coin_magnet" or ab_id == "coin_aura":
		for i in range(7):
			var ang := (float(i) / 7.0) * TAU + 0.3
			_demo_coins.append({
				"ox": cos(ang) * randf_range(165.0, 230.0),
				"oy": sin(ang) * randf_range(95.0, 145.0),
				"delay": float(i) * 0.16,
				"phase": randf_range(0.0, TAU),
			})

	# Play authentic ability SFX without affecting gameplay state
	if AudioManager != null:
		match ab_id:
			"feather_dash":
				AudioManager.play_ability_dash()
			"aegis_shield":
				AudioManager.play_ability_shield()
			"coin_aura":
				AudioManager.play_ability_coin_aura()
			"coin_magnet":
				AudioManager.play_ability_magnet()
			"chill_breeze":
				AudioManager.play_ability_frost()
			"ghost_phase":
				AudioManager.play_ability_ghost()
			"phoenix_revival":
				AudioManager.play_ability_phoenix()
			_:
				AudioManager.play_score()

	_demo_caption = _get_demo_caption(ab_id, ab_name)
	ability_demo_state_changed.emit(true, _demo_caption)
	queue_redraw()


func _get_demo_caption(ab_id: String, ab_name: String) -> String:
	match ab_id:
		"feather_dash":
			return "%s: Surges forward through wind currents (1.4s • 18s CD)" % ab_name
		"aegis_shield":
			return "%s: Protective energy barrier absorbs 1 hit (8s • 24s CD)" % ab_name
		"coin_aura":
			return "%s: Transforms every coin into 2x gold rewards (10s • 25s CD)" % ab_name
		"coin_magnet":
			return "%s: Pulls nearby floating coins straight to you (8s • 22s CD)" % ab_name
		"chill_breeze":
			return "%s: Slows approaching obstacles to 60%% speed (5s • 25s CD)" % ab_name
		"ghost_phase":
			return "%s: Phases right through obstacles as a phantom (2.5s • 28s CD)" % ab_name
		"phoenix_revival":
			return "%s: Auto-revives once per run in a golden flame burst (2s Safety)" % ab_name
		_:
			return "%s: Classic balanced aerodynamics for crisp precision flying" % ab_name


func _gui_input(event: InputEvent) -> void:
	if not show_bird:
		return
	var tapped := false
	var tap_pos := Vector2.ZERO
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			tapped = true
			tap_pos = mb.position
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			tapped = true
			tap_pos = st.position
	if tapped:
		var bird_center := Vector2(size.x * bird_anchor_ratio.x, size.y * bird_anchor_ratio.y)
		var hit_r := minf(size.x, size.y) * (0.28 if full_screen_mode else 0.50)
		if tap_pos.distance_to(bird_center) <= hit_r:
			trigger_cheer()
			accept_event()


func trigger_cheer() -> void:
	_cheer_timer = 0.55
	_select_pop = 0.85
	_cheer_sparks.clear()
	for i in range(14):
		var ang := (float(i) / 14.0) * TAU + randf_range(-0.18, 0.18)
		_cheer_sparks.append({
			"ang": ang,
			"spd": randf_range(105.0, 195.0),
			"age": 0.0,
			"life": randf_range(0.38, 0.62),
			"sz": randf_range(4.0, 9.0),
		})
	if AudioManager != null:
		AudioManager.play_flap()


func set_bird(entry: Dictionary, play_entrance: bool = true, switch_direction: float = 1.0) -> void:
	var new_id := str(entry.get("id", "sky_robin"))
	var is_different := (not _bird_id.is_empty() and new_id != _bird_id and _bird_tex != null)
	if is_different and play_entrance:
		_prev_bird_tex = _bird_tex
		_prev_exit_t = 0.0
		_enter_t = 0.0
		_switch_dir = 1.0 if switch_direction >= 0.0 else -1.0
	elif play_entrance:
		_enter_t = 0.25
		_prev_exit_t = 1.0
	else:
		_enter_t = 1.0
		_prev_exit_t = 1.0

	stop_ability_demo()
	_bird_data = entry
	_bird_id = new_id
	_theme_id = str(entry.get("showcase_theme", "valley"))
	_rarity = str(entry.get("rarity", "Common"))
	_rarity_color = entry.get("rarity_color", Color(0.18, 0.72, 0.56))
	_accent = entry.get("accent_color", Color(0.22, 0.78, 0.76))

	var icon_path := str(entry.get("icon_path", "res://assets/birds/sky_robin.png"))
	if ResourceLoader.exists(icon_path):
		var loaded := load(icon_path)
		if loaded is Texture2D:
			_bird_tex = loaded

	_has_sheet = false
	_sheet_tex = null
	var sheet_path := str(entry.get("sheet_path", ""))
	if not sheet_path.is_empty() and ResourceLoader.exists(sheet_path):
		var loaded_sheet := load(sheet_path)
		if loaded_sheet is Texture2D:
			_sheet_tex = loaded_sheet
			_sheet_cols = maxi(1, int(entry.get("sheet_cols", 6)))
			_sheet_frame_w = maxi(1, int(entry.get("sheet_frame_w", 492)))
			_sheet_frame_h = maxi(1, int(entry.get("sheet_frame_h", 492)))
			_sheet_total_frames = maxi(1, int(entry.get("sheet_total_frames", 28)))
			var raw_flap: Variant = entry.get("flap_frames", [0])
			_flap_frames = raw_flap if (raw_flap is Array and not (raw_flap as Array).is_empty()) else [0]
			_flap_fps = maxf(4.0, float(entry.get("flap_fps", 12.0)))
			_blink_frame = clampi(int(entry.get("blink_frame", 0)), 0, _sheet_total_frames - 1)
			_has_sheet = true

	_anim_phase = 0.0
	_smooth_speed_mult = 0.92
	_blink_cooldown = randf_range(2.2, 4.0)
	_blink_timer = 0.0
	if play_entrance:
		_select_pop = 1.0
	_seed_particles()
	queue_redraw()


func _seed_particles() -> void:
	_particles.clear()
	var count := 32 if full_screen_mode else 20
	for i in range(count):
		_particles.append({
			"x": randf(),
			"y": randf(),
			"sz": randf_range(3.0, 9.5),
			"spd": randf_range(0.10, 0.36),
			"phase": randf_range(0.0, TAU),
		})


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta

	# Smooth exit/enter transitions
	if _prev_exit_t < 1.0:
		_prev_exit_t = minf(1.0, _prev_exit_t + delta * 3.8)
	if _enter_t < 1.0:
		_enter_t = minf(1.0, _enter_t + delta * 2.8)

	# Wing flapping speed adapts to cheer or ability preview
	var target_speed := 0.92
	if _cheer_timer > 0.0:
		target_speed = 1.48
	elif _demo_active:
		target_speed = 1.65 if _demo_ability_id == "feather_dash" else 1.25
	_smooth_speed_mult = lerpf(_smooth_speed_mult, target_speed, minf(1.0, delta * 7.5))
	_anim_phase += delta * _flap_fps * _smooth_speed_mult

	# Natural eye blinking
	_blink_cooldown -= delta
	if _blink_cooldown <= 0.0:
		_blink_timer = 0.14
		_blink_cooldown = randf_range(2.6, 4.8)
	if _blink_timer > 0.0:
		_blink_timer = maxf(0.0, _blink_timer - delta)

	if _select_pop > 0.0:
		_select_pop = maxf(0.0, _select_pop - delta * 2.6)
	if _cheer_timer > 0.0:
		_cheer_timer = maxf(0.0, _cheer_timer - delta)

	# Ability preview timer
	if _demo_active:
		_demo_timer += delta
		if _demo_timer >= _demo_duration:
			stop_ability_demo()

	# Drift clouds
	for c in _clouds:
		c["x"] = fposmod(float(c["x"]) - float(c["spd"]) * delta, 1.35)

	# Cheer sparks
	var i := _cheer_sparks.size() - 1
	while i >= 0:
		_cheer_sparks[i]["age"] = float(_cheer_sparks[i]["age"]) + delta
		if float(_cheer_sparks[i]["age"]) >= float(_cheer_sparks[i]["life"]):
			_cheer_sparks.remove_at(i)
		i -= 1

	# Ambient & rarity particles
	for p in _particles:
		match _theme_id:
			"volcanic":
				p["y"] = fposmod(float(p["y"]) - float(p["spd"]) * delta * 0.65, 1.0)
				p["x"] = fposmod(float(p["x"]) + sin(_time * 2.0 + float(p["phase"])) * 0.04 * delta, 1.0)
			"frost":
				p["y"] = fposmod(float(p["y"]) + float(p["spd"]) * delta * 0.42, 1.0)
				p["x"] = fposmod(float(p["x"]) + sin(_time * 1.4 + float(p["phase"])) * 0.05 * delta, 1.0)
			"wind":
				p["x"] = fposmod(float(p["x"]) - float(p["spd"]) * delta * 1.8, 1.0)
			"shadow":
				p["y"] = fposmod(float(p["y"]) - float(p["spd"]) * delta * 0.25, 1.0)
				p["x"] = fposmod(float(p["x"]) + cos(_time * 1.3 + float(p["phase"])) * 0.06 * delta, 1.0)
			_:
				p["y"] = fposmod(float(p["y"]) - float(p["spd"]) * delta * 0.20, 1.0)
				p["x"] = fposmod(float(p["x"]) + sin(_time * 1.5 + float(p["phase"])) * 0.03 * delta, 1.0)

	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 4.0 or h <= 4.0:
		return

	if full_screen_mode:
		_draw_fullscreen_environment(w, h)
	else:
		_draw_compact_backdrop(w, h)

	if not show_bird:
		return

	var anchor := Vector2(w * bird_anchor_ratio.x, h * bird_anchor_ratio.y)
	_draw_rarity_aura_and_pedestal(anchor, w, h)
	_draw_showcase_bird_and_fx(anchor, w, h)

	if not full_screen_mode:
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), Color(1.0, 1.0, 1.0, 0.42), false, 3.0)


func _draw_fullscreen_environment(w: float, h: float) -> void:
	# 1. Animated vibrant sky gradient subtly harmonized with bird rarity/theme
	var sky_top := Color(0.24, 0.64, 0.96)
	var sky_mid := Color(0.56, 0.84, 0.99)
	var sky_bot := Color(0.76, 0.94, 0.90)
	match _rarity:
		"Rare":
			sky_top = Color(0.14, 0.50, 0.92)
			sky_mid = Color(0.42, 0.78, 0.98)
		"Epic":
			sky_top = Color(0.24, 0.34, 0.82)
			sky_mid = Color(0.54, 0.66, 0.96)
		"Legendary":
			sky_top = Color(0.20, 0.42, 0.82)
			sky_mid = Color(0.72, 0.78, 0.92)
			sky_bot = Color(0.98, 0.86, 0.62)

	var bands := 14
	for i in range(bands):
		var t := float(i) / float(bands)
		var col := sky_top.lerp(sky_mid, t * 2.0) if t < 0.5 else sky_mid.lerp(sky_bot, (t - 0.5) * 2.0)
		draw_rect(Rect2(0.0, t * h, w, (h / float(bands)) + 1.5), col)

	# 2. Soft sunlit atmospheric radial glow & subtle sunbeams
	var sun_pos := Vector2(w * 0.22, h * 0.16)
	var sun_col := Color(1.0, 0.94, 0.68, 0.24) if _rarity == "Legendary" else Color(1.0, 0.98, 0.88, 0.18)
	draw_circle(sun_pos, minf(w, h) * 0.34, sun_col)
	draw_circle(sun_pos, minf(w, h) * 0.18, Color(1.0, 0.99, 0.90, 0.22))

	# 3. Drifting glossy 3D clouds
	if not _cloud_texes.is_empty():
		for c in _clouds:
			var ct: Texture2D = _cloud_texes[int(c["tex_idx"]) % _cloud_texes.size()]
			var cw := ct.get_width() * float(c["scale"]) * 0.42
			var ch := ct.get_height() * float(c["scale"]) * 0.42
			var cx := (float(c["x"]) - 0.18) * w
			var cy := float(c["y"]) * h + sin(_time * 0.6 + float(c["x"]) * 6.0) * 5.0
			draw_texture_rect(ct, Rect2(cx, cy, cw, ch), false, Color(1.0, 1.0, 1.0, float(c["alpha"])))

	# 4. Distant parallax mountain ranges (slow infinite scroll)
	var mtn_tint := Color(0.92, 0.96, 1.0, 0.88)
	if _rarity == "Epic":
		mtn_tint = Color(0.88, 0.86, 1.0, 0.90)
	elif _rarity == "Legendary":
		mtn_tint = Color(1.0, 0.95, 0.84, 0.90)
	if _far_mtn_a_tex != null:
		_draw_parallax_strip(_far_mtn_a_tex, w, h * 0.44, h * 0.56, _time * 10.0, mtn_tint)

	# 5. Midground waterfall & lush rolling hills (gentle parallax scroll)
	if _waterfall_tex != null:
		_draw_parallax_strip(_waterfall_tex, w, h * 0.48, h * 0.54, _time * 18.0, Color(0.95, 0.98, 1.0, 0.82))
	if _hills_tex != null:
		_draw_parallax_strip(_hills_tex, w, h * 0.58, h * 0.44, _time * 28.0, Color(1.0, 1.0, 1.0, 0.94))

	# 6. Subtle bottom atmospheric vignette so the bottom carousel reads crisply
	for j in range(6):
		var frac := float(j) / 6.0
		var y_start := h * (0.72 + frac * 0.28)
		draw_rect(Rect2(0.0, y_start, w, h * 0.055), Color(0.04, 0.10, 0.22, frac * 0.46))

	# 7. Rarity-reactive ambient magical particles across the sky
	_draw_rarity_particles(w, h)


func _draw_parallax_strip(tex: Texture2D, w: float, y_top: float, target_h: float, scroll_px: float, tint: Color) -> void:
	var tw := float(tex.get_width())
	var th := maxf(1.0, float(tex.get_height()))
	var draw_w := tw * (target_h / th)
	if draw_w <= 10.0:
		return
	var offset := -fposmod(scroll_px, draw_w)
	var x := offset
	while x < w + draw_w:
		draw_texture_rect(tex, Rect2(x, y_top, draw_w + 1.0, target_h), false, tint)
		x += draw_w


func _draw_compact_backdrop(w: float, h: float) -> void:
	var top_col := Color(0.22, 0.70, 0.96)
	var bot_col := Color(0.46, 0.86, 0.60)
	match _theme_id:
		"wind":
			top_col = Color(0.08, 0.36, 0.78)
			bot_col = Color(0.38, 0.82, 0.98)
		"electric":
			top_col = Color(0.07, 0.08, 0.26)
			bot_col = Color(0.12, 0.34, 0.56)
		"volcanic":
			top_col = Color(0.24, 0.06, 0.08)
			bot_col = Color(0.86, 0.32, 0.08)
		"shadow":
			top_col = Color(0.08, 0.04, 0.16)
			bot_col = Color(0.26, 0.12, 0.44)
		"treasure":
			top_col = Color(0.42, 0.24, 0.04)
			bot_col = Color(0.92, 0.68, 0.16)
		"frost":
			top_col = Color(0.14, 0.36, 0.58)
			bot_col = Color(0.72, 0.92, 1.0)
		"starlight":
			top_col = Color(0.14, 0.10, 0.36)
			bot_col = Color(0.56, 0.24, 0.62)
	var bands := 10
	for i in range(bands):
		var t0 := float(i) / float(bands)
		draw_rect(Rect2(0.0, t0 * h, w, (h / float(bands)) + 1.0), top_col.lerp(bot_col, t0))
	_draw_rarity_particles(w, h)


func _draw_rarity_particles(w: float, h: float) -> void:
	for p in _particles:
		var px := float(p["x"]) * w
		var py := float(p["y"]) * h
		var sz := float(p["sz"])
		var twk := 0.45 + 0.55 * sin(_time * 3.2 + float(p["phase"]))
		match _rarity:
			"Legendary":
				var col := Color(1.0, 0.86, 0.28, 0.78 * twk) if int(sz) % 2 == 0 else Color(1.0, 0.60, 0.18, 0.70 * twk)
				draw_circle(Vector2(px, py), sz * 0.52, col)
				var r := sz * 0.85 * twk
				draw_line(Vector2(px - r, py), Vector2(px + r, py), Color(1.0, 0.96, 0.70, 0.65 * twk), 1.8)
				draw_line(Vector2(px, py - r), Vector2(px, py + r), Color(1.0, 0.96, 0.70, 0.65 * twk), 1.8)
			"Epic":
				var col := Color(0.84, 0.48, 1.0, 0.72 * twk) if int(sz) % 2 == 0 else Color(0.56, 0.88, 1.0, 0.65 * twk)
				draw_circle(Vector2(px, py), sz * 0.52, col)
			"Rare":
				draw_circle(Vector2(px, py), sz * 0.46, Color(0.42, 0.86, 1.0, 0.62 * twk))
			_:
				draw_circle(Vector2(px, py), sz * 0.36, Color(1.0, 1.0, 0.92, 0.35 * twk))


func _draw_rarity_aura_and_pedestal(anchor: Vector2, w: float, h: float) -> void:
	var base_r := minf(w, h) * (0.24 if full_screen_mode else 0.36) * bird_size_scale

	# Rarity dynamic halo behind the bird
	match _rarity:
		"Legendary":
			# Rotating golden cinematic rays
			var ray_count := 12
			for i in range(ray_count):
				var a0 := _time * 0.28 + (float(i) / float(ray_count)) * TAU
				var a1 := a0 + 0.14
				var r_in := base_r * 0.25
				var r_out := base_r * 1.55
				var pts := PackedVector2Array([
					anchor + Vector2(cos(a0), sin(a0)) * r_in,
					anchor + Vector2(cos(a0), sin(a0)) * r_out,
					anchor + Vector2(cos(a1), sin(a1)) * r_out,
					anchor + Vector2(cos(a1), sin(a1)) * r_in,
				])
				draw_colored_polygon(pts, Color(1.0, 0.86, 0.34, 0.11))
			draw_circle(anchor, base_r * 1.05, Color(1.0, 0.78, 0.18, 0.20 + sin(_time * 3.0) * 0.04))
			draw_circle(anchor, base_r * 0.68, Color(1.0, 0.94, 0.58, 0.24))
		"Epic":
			draw_circle(anchor, base_r * 0.98, Color(0.68, 0.32, 0.98, 0.20 + sin(_time * 2.8) * 0.04))
			draw_arc(anchor, base_r * (0.86 + sin(_time * 2.6) * 0.05), 0.0, TAU, 40, Color(0.84, 0.52, 1.0, 0.34), 3.0, true)
		"Rare":
			draw_circle(anchor, base_r * 0.88, Color(0.22, 0.72, 1.0, 0.18 + sin(_time * 2.5) * 0.03))
			draw_arc(anchor, base_r * 0.78, 0.0, TAU, 36, Color(0.46, 0.90, 1.0, 0.28), 2.5, true)
		_:
			draw_circle(anchor, base_r * 0.74, Color(1.0, 1.0, 1.0, 0.14))

	# Soft elliptical shadow + glowing pedestal ring beneath the bird
	var ped_y := anchor.y + base_r * 0.78
	var ped_rx := base_r * 0.82
	var ped_ry := base_r * 0.18
	_draw_ellipse_filled(Vector2(anchor.x, ped_y + 4.0), ped_rx * 0.90, ped_ry * 0.92, Color(0.04, 0.10, 0.18, 0.30))
	if full_screen_mode:
		var ring_col := _rarity_color.lightened(0.25)
		ring_col.a = 0.58 if _rarity == "Legendary" else (0.48 if _rarity == "Epic" else 0.34)
		_draw_ellipse_filled(Vector2(anchor.x, ped_y), ped_rx * 0.76, ped_ry * 0.70, Color(ring_col.r, ring_col.g, ring_col.b, 0.22))
		_draw_ellipse_outline(Vector2(anchor.x, ped_y), ped_rx, ped_ry, ring_col, 3.5)
		_draw_ellipse_outline(Vector2(anchor.x, ped_y), ped_rx * 0.65, ped_ry * 0.62, Color(1.0, 1.0, 1.0, 0.42), 2.0)


func _draw_ellipse_filled(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(28):
		var a := (float(i) / 28.0) * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in range(33):
		var a := (float(i % 32) / 32.0) * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width, true)


func _draw_showcase_bird_and_fx(anchor: Vector2, w: float, h: float) -> void:
	# Compute target bird draw size (~40-48% of width on desktop, prominent on mobile)
	var max_dim: float
	if full_screen_mode:
		if w >= 900.0:
			max_dim = clampf(minf(w * 0.36, h * 0.52), 250.0, 460.0) * bird_size_scale
		else:
			max_dim = clampf(minf(w * 0.54, h * 0.30), 210.0, 360.0) * bird_size_scale
	else:
		max_dim = minf(h * 0.90, 200.0)

	# Outgoing bird smooth exit glide
	if _prev_bird_tex != null and _prev_exit_t < 1.0:
		var et := _prev_exit_t
		var ease_out := 1.0 - pow(1.0 - et, 3.0)
		var out_pos := anchor + Vector2(-_switch_dir * ease_out * 240.0, -ease_out * 36.0)
		var out_alpha := (1.0 - et) * 0.85
		var out_dim := max_dim * (0.82 - et * 0.18)
		draw_set_transform(out_pos, -_switch_dir * ease_out * 0.22, Vector2.ONE)
		draw_texture_rect(_prev_bird_tex, Rect2(-out_dim * 0.5, -out_dim * 0.5, out_dim, out_dim), false, Color(1.0, 1.0, 1.0, out_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Per-bird personality motion (gentle floating + head tilt + tail cadence)
	var bob_y := sin(_time * 2.8) * 10.0
	var tilt := sin(_time * 2.2) * 0.055
	var scale_x := 1.0
	var scale_y := 1.0
	var alpha := 1.0
	var extra_offset := Vector2.ZERO

	match _bird_id:
		"gale_swift":
			bob_y = sin(_time * 4.4) * 8.0
			tilt = 0.05 + sin(_time * 4.4) * 0.04
		"neon_jay":
			bob_y = sin(_time * 3.5) * 9.0
			tilt = sin(_time * 3.5) * 0.05
		"ember_phoenix":
			bob_y = sin(_time * 2.3) * 11.0
			tilt = sin(_time * 1.9) * 0.045
			var ps := 1.02 + sin(_time * 3.6) * 0.02
			scale_x = ps
			scale_y = ps
		"shadow_wing":
			bob_y = sin(_time * 2.1) * 8.0
			tilt = sin(_time * 1.6) * 0.04
			alpha = 0.86 + 0.14 * sin(_time * 2.4)
		"golden_finch":
			bob_y = sin(_time * 3.3) * 9.0
			tilt = sin(_time * 3.3) * 0.06
		"frost_owl":
			bob_y = sin(_time * 1.8) * 9.0
			tilt = sin(_time * 1.4) * 0.04
		"starling":
			bob_y = sin(_time * 4.0) * 8.5
			tilt = sin(_time * 4.0) * 0.065

	# Smooth fly-in entrance
	var enter_ease := 1.0 - pow(1.0 - _enter_t, 3.0)
	var enter_offset := Vector2(_switch_dir * (1.0 - enter_ease) * 260.0, -(1.0 - enter_ease) * 42.0)
	var enter_scale := lerpf(0.76, 1.0, enter_ease)
	var enter_rot := _switch_dir * (1.0 - enter_ease) * 0.18

	# Cheer bounce
	if _cheer_timer > 0.0:
		var ct := _cheer_timer / 0.55
		bob_y -= sin(ct * PI) * 24.0
		tilt -= sin(ct * PI) * 0.14

	# Ability Demo bird motion overrides
	if _demo_active:
		var dt_norm := clampf(_demo_timer / maxf(0.01, _demo_duration), 0.0, 1.0)
		match _demo_ability_id:
			"feather_dash":
				var dash_wave := sin(dt_norm * PI)
				extra_offset.x += dash_wave * 68.0
				tilt += dash_wave * 0.14
			"ghost_phase":
				alpha = 0.42 + 0.14 * sin(_time * 10.0)
				extra_offset.x += sin(dt_norm * PI * 2.0) * 26.0
			"phoenix_revival":
				if dt_norm < 0.25:
					alpha = 0.35 + (dt_norm / 0.25) * 0.65
					bob_y += (1.0 - dt_norm / 0.25) * 26.0
				else:
					bob_y -= sin((dt_norm - 0.25) * PI) * 18.0
			"balanced_flight":
				extra_offset.y += sin(dt_norm * TAU * 1.5) * 20.0

	var pop := (1.0 + sin(_select_pop * PI) * 0.10) * enter_scale
	var bird_pos := anchor + enter_offset + extra_offset + Vector2(0.0, bob_y)
	var final_rot := tilt + enter_rot

	# 1. Flight trail behind bird
	_draw_preview_trail(bird_pos, max_dim)

	# 2. Pre-bird ability preview background FX (wind streaks, slow-mo pillar, ghost pillar)
	if _demo_active:
		_draw_ability_demo_back_fx(bird_pos, max_dim)

	# 3. Bird body (animated spritesheet with natural blink, or static fallback)
	var draw_w := max_dim * pop * scale_x
	var draw_h := max_dim * pop * scale_y

	if _has_sheet and _sheet_tex != null:
		var frame_idx: int
		if _blink_timer > 0.0:
			frame_idx = _blink_frame
		else:
			var f_slot := int(_anim_phase) % _flap_frames.size()
			frame_idx = clampi(int(_flap_frames[f_slot]), 0, _sheet_total_frames - 1)
		var col := frame_idx % _sheet_cols
		var row := frame_idx / _sheet_cols
		var src_rect := Rect2(col * _sheet_frame_w, row * _sheet_frame_h, _sheet_frame_w, _sheet_frame_h)

		# Shadow Wing / Dash afterimage echo
		if _bird_id == "shadow_wing" or (_demo_active and (_demo_ability_id == "feather_dash" or _demo_ability_id == "ghost_phase")):
			var echo_col := Color(0.32, 0.88, 1.0, 0.34) if _demo_ability_id == "feather_dash" else Color(0.68, 0.38, 1.0, 0.32)
			draw_set_transform(bird_pos + Vector2(-24.0, 4.0), final_rot, Vector2.ONE)
			draw_texture_rect_region(_sheet_tex, Rect2(-draw_w * 0.5, -draw_h * 0.5, draw_w, draw_h), src_rect, echo_col)

		draw_set_transform(bird_pos, final_rot, Vector2.ONE)
		draw_texture_rect_region(_sheet_tex, Rect2(-draw_w * 0.5, -draw_h * 0.5, draw_w, draw_h), src_rect, Color(1.0, 1.0, 1.0, alpha))
		_draw_equipped_accessory(draw_w, alpha)
		_draw_equipped_hat(draw_w, alpha)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif _bird_tex != null:
		var tex_sz := _bird_tex.get_size()
		var aspect := tex_sz.x / maxf(1.0, tex_sz.y)
		var fw := (draw_w if aspect >= 1.0 else draw_w * aspect)
		var fh := (draw_h / aspect if aspect >= 1.0 else draw_h)
		draw_set_transform(bird_pos, final_rot, Vector2.ONE)
		draw_texture_rect(_bird_tex, Rect2(-fw * 0.5, -fh * 0.5, fw, fh), false, Color(1.0, 1.0, 1.0, alpha))
		_draw_equipped_accessory(fw, alpha)
		_draw_equipped_hat(fw, alpha)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. Foreground ability demo FX (shield dome, magnetized coins, 2x coin aura, phoenix burst)
	if _demo_active:
		_draw_ability_demo_front_fx(bird_pos, max_dim)

	# 5. Tap-to-cheer sparkle burst
	for sp in _cheer_sparks:
		var t := clampf(float(sp["age"]) / maxf(0.01, float(sp["life"])), 0.0, 1.0)
		var dist := float(sp["spd"]) * float(sp["age"]) * (1.0 - t * 0.35)
		var sp_pos := bird_pos + Vector2(cos(float(sp["ang"])) * dist, sin(float(sp["ang"])) * dist)
		var r := float(sp["sz"]) * (1.0 - t * 0.6)
		var sp_col := Color(_accent.r, _accent.g, _accent.b, 1.0 - t).lerp(Color(1.0, 0.96, 0.72, 1.0 - t), 0.45)
		draw_circle(sp_pos, r, sp_col)


func _draw_ability_demo_back_fx(bird_pos: Vector2, max_dim: float) -> void:
	var t := clampf(_demo_timer / maxf(0.01, _demo_duration), 0.0, 1.0)
	match _demo_ability_id:
		"feather_dash":
			# High-speed cyan wind streaks streaming past the bird
			for i in range(10):
				var frac := fposmod(_time * 2.6 + float(i) * 0.13, 1.0)
				var sy := bird_pos.y + (float(i % 5) - 2.0) * (max_dim * 0.16)
				var sx := bird_pos.x + max_dim * 0.6 - frac * max_dim * 1.6
				var slen := max_dim * 0.38
				draw_line(Vector2(sx, sy), Vector2(sx + slen, sy), Color(0.54, 0.96, 1.0, (1.0 - frac) * 0.78), 4.0, true)
		"chill_breeze":
			# Demo obstacle pillar visibly slowed in icy blue mist
			var px := bird_pos.x + max_dim * (0.75 - t * 0.42)
			var pw := max_dim * 0.16
			var ph := max_dim * 0.72
			draw_rect(Rect2(px - pw * 0.5, bird_pos.y - ph * 0.5, pw, ph), Color(0.46, 0.86, 1.0, 0.48))
			draw_rect(Rect2(px - pw * 0.5, bird_pos.y - ph * 0.5, pw, ph), Color(0.84, 0.98, 1.0, 0.85), false, 3.0)
			# Falling frost flakes
			for i in range(14):
				var fx := bird_pos.x + cos(float(i) * 1.9 + _time) * max_dim * 0.65
				var fy := bird_pos.y + sin(float(i) * 2.3 + _time * 1.4) * max_dim * 0.45
				draw_circle(Vector2(fx, fy), 5.0, Color(0.86, 0.98, 1.0, 0.82))
		"ghost_phase":
			# Demo pillar passing cleanly through the phased bird!
			var px := bird_pos.x + max_dim * (0.72 - t * 1.44)
			var pw := max_dim * 0.15
			var ph := max_dim * 0.75
			draw_rect(Rect2(px - pw * 0.5, bird_pos.y - ph * 0.5, pw, ph), Color(0.32, 0.22, 0.52, 0.52))
			draw_rect(Rect2(px - pw * 0.5, bird_pos.y - ph * 0.5, pw, ph), Color(0.76, 0.46, 1.0, 0.82), false, 3.0)
		"balanced_flight":
			# Smooth golden precision rings ahead
			for i in range(3):
				var rx := bird_pos.x + max_dim * (0.55 - fposmod(t * 1.4 + float(i) * 0.33, 1.0) * 1.1)
				draw_arc(Vector2(rx, bird_pos.y), max_dim * 0.26, 0.0, TAU, 28, Color(0.42, 0.96, 0.68, 0.55), 3.5, true)


func _draw_ability_demo_front_fx(bird_pos: Vector2, max_dim: float) -> void:
	var t := clampf(_demo_timer / maxf(0.01, _demo_duration), 0.0, 1.0)
	match _demo_ability_id:
		"aegis_shield":
			var r := max_dim * (0.48 + sin(_time * 5.0) * 0.025)
			draw_circle(bird_pos, r, Color(0.18, 0.90, 1.0, 0.18))
			_draw_hex_ring(bird_pos, r, Color(0.36, 0.98, 1.0, 0.88), 5.0, _time * 0.9)
			_draw_hex_ring(bird_pos, r * 0.86, Color(0.84, 0.98, 1.0, 0.55), 2.5, -_time * 0.6)
		"coin_magnet":
			# Pulsing magenta magnet rings + coins flying smoothly into the bird
			var ring_r := max_dim * (0.58 - fposmod(_time * 1.2, 0.45))
			draw_arc(bird_pos, ring_r, 0.0, TAU, 36, Color(0.96, 0.48, 1.0, 0.72), 4.0, true)
			draw_arc(bird_pos, max_dim * 0.52, 0.0, TAU, 36, Color(0.56, 0.92, 1.0, 0.45), 2.5, true)
			for c in _demo_coins:
				var ct := clampf((_demo_timer - float(c["delay"])) / 1.1, 0.0, 1.0)
				if ct <= 0.0 or ct >= 1.0:
					continue
				var pull := 1.0 - pow(ct, 2.2)
				var cpos := bird_pos + Vector2(float(c["ox"]), float(c["oy"])) * pull
				var csz := max_dim * 0.13 * (0.65 + 0.35 * pull)
				if _coin_tex != null:
					draw_texture_rect(_coin_tex, Rect2(cpos.x - csz * 0.5, cpos.y - csz * 0.5, csz, csz), false, Color(1.0, 1.0, 1.0, 1.0 - ct * 0.3))
				else:
					draw_circle(cpos, csz * 0.45, Color(1.0, 0.86, 0.20, 0.95))
		"coin_aura":
			# Golden 2x aura ring + orbiting coins pulsing bright gold
			var r := max_dim * 0.50
			draw_arc(bird_pos, r, 0.0, TAU, 36, Color(1.0, 0.84, 0.18, 0.85), 4.5, true)
			for i in range(6):
				var ang := _time * 2.4 + (float(i) / 6.0) * TAU
				var cpos := bird_pos + Vector2(cos(ang) * r, sin(ang) * r * 0.75)
				var csz := max_dim * 0.12
				if _coin_tex != null:
					draw_texture_rect(_coin_tex, Rect2(cpos.x - csz * 0.5, cpos.y - csz * 0.5, csz, csz), false, Color(1.0, 0.96, 0.72))
				else:
					draw_circle(cpos, csz * 0.45, Color(1.0, 0.88, 0.24))
		"phoenix_revival":
			# Dramatic fiery phoenix rebirth wave + radiant golden wings halo
			var wave := fposmod(_demo_timer * 0.85, 1.0)
			var r := max_dim * (0.28 + wave * 0.58)
			draw_arc(bird_pos, r, 0.0, TAU, 40, Color(1.0, 0.54, 0.12, (1.0 - wave) * 0.92), 7.0, true)
			draw_arc(bird_pos, r * 0.78, 0.0, TAU, 36, Color(1.0, 0.90, 0.34, (1.0 - wave) * 0.85), 4.0, true)
			if t < 0.35:
				draw_circle(bird_pos, max_dim * 0.55, Color(1.0, 0.76, 0.24, (1.0 - t / 0.35) * 0.55))


func _draw_preview_trail(bird_pos: Vector2, max_dim: float) -> void:
	var trail_data: Dictionary = _preview_trail_override
	if trail_data.is_empty() and SaveManager != null:
		trail_data = SaveManager.get_selected_trail_data()
	var tid := str(trail_data.get("id", "none"))
	if tid == "none":
		# Subtle default air-stream wisps behind the flying bird (like reference image)
		for i in range(3):
			var oy := (float(i) - 1.0) * (max_dim * 0.14)
			var start_x := bird_pos.x - max_dim * 0.22
			var len_x := max_dim * (0.48 + sin(_time * 3.0 + float(i)) * 0.08)
			draw_line(
				Vector2(start_x, bird_pos.y + oy),
				Vector2(start_x - len_x, bird_pos.y + oy + sin(_time * 4.0 + float(i)) * 6.0),
				Color(0.86, 0.98, 1.0, 0.32),
				3.0,
				true
			)
		return

	var colors: Array = trail_data.get("colors", [Color.WHITE])
	if colors.is_empty():
		return
	var trail_len := max_dim * 0.82
	var is_ribbon := (tid == "rainbow" or tid == "aurora_ribbon" or tid == "electric_bolts")
	if is_ribbon:
		var segs := 16
		var prev_pt := bird_pos + Vector2(-max_dim * 0.14, 4.0)
		for i in range(1, segs + 1):
			var frac := float(i) / float(segs)
			var wave_amp := 14.0 if tid != "electric_bolts" else 18.0
			var wave_freq := 6.0 if tid != "electric_bolts" else 14.0
			var px := bird_pos.x - max_dim * 0.14 - frac * trail_len
			var py := bird_pos.y + 4.0 + sin(_time * wave_freq - frac * 5.2) * wave_amp * frac
			var pt := Vector2(px, py)
			var col_idx := int(frac * float(colors.size() - 1) + _time * 1.4) % colors.size()
			var c: Color = colors[col_idx]
			c.a = (1.0 - frac) * 0.90
			draw_line(prev_pt, pt, c, lerpf(18.0, 4.0, frac), true)
			prev_pt = pt
	for i in range(14):
		var phase := fposmod(_time * 1.15 + float(i) / 14.0, 1.0)
		var px := bird_pos.x - max_dim * 0.12 - phase * trail_len
		var py := bird_pos.y + sin(phase * 8.0 + float(i) * 1.7 + _time * 3.0) * (20.0 + phase * 16.0)
		var c: Color = colors[i % colors.size()]
		c.a = (1.0 - phase) * 0.92
		var r := lerpf(10.0, 3.0, phase)
		draw_circle(Vector2(px, py), r, c)


func _draw_hex_ring(center: Vector2, radius: float, color: Color, width: float, rot: float) -> void:
	var pts := PackedVector2Array()
	for i in range(7):
		var ang := rot + (float(i % 6) / 6.0) * TAU
		pts.append(center + Vector2(cos(ang) * radius, sin(ang) * radius))
	draw_polyline(pts, color, width, true)


func _draw_equipped_hat(bird_draw_w: float, alpha: float) -> void:
	var hat_data: Dictionary = _preview_hat_override
	if hat_data.is_empty():
		if SaveManager == null:
			return
		hat_data = SaveManager.get_selected_hat_data()
	if str(hat_data.get("id", "none")) == "none":
		return
	var icon_path := str(hat_data.get("icon_path", ""))
	if icon_path.is_empty() or not ResourceLoader.exists(icon_path):
		return
	var hat_tex := load(icon_path) as Texture2D
	if hat_tex == null:
		return
	var is_floating := bool(hat_data.get("is_floating", false))
	var float_y := sin(_time * 4.5) * 5.0 if is_floating else sin(_time * 6.0) * 1.5
	var hat_sz := bird_draw_w * (0.42 if is_floating else 0.40)
	var aspect := hat_tex.get_size().x / maxf(1.0, hat_tex.get_size().y)
	var hw := hat_sz if aspect >= 1.0 else hat_sz * aspect
	var hh := hat_sz / aspect if aspect >= 1.0 else hat_sz
	var offset_y := -bird_draw_w * (0.33 if is_floating else 0.26) + float_y
	draw_texture_rect(hat_tex, Rect2(-hw * 0.5 + bird_draw_w * 0.04, offset_y - hh * 0.5, hw, hh), false, Color(1.0, 1.0, 1.0, alpha))


func _draw_equipped_accessory(bird_draw_w: float, alpha: float) -> void:
	var acc_data: Dictionary = _preview_accessory_override
	if acc_data.is_empty():
		if SaveManager == null:
			return
		acc_data = SaveManager.get_selected_accessory_data()
	var aid := str(acc_data.get("id", "none"))
	if aid == "none":
		return
	var icon_path := str(acc_data.get("icon_path", ""))
	if icon_path.is_empty() or not ResourceLoader.exists(icon_path):
		return
	var acc_tex := load(icon_path) as Texture2D
	if acc_tex == null:
		return
	var slot := str(acc_data.get("slot", "neck"))
	var acc_sz := bird_draw_w * (0.30 if slot == "eyes" else 0.34)
	var aspect := acc_tex.get_size().x / maxf(1.0, acc_tex.get_size().y)
	var aw := acc_sz if aspect >= 1.0 else acc_sz * aspect
	var ah := acc_sz / aspect if aspect >= 1.0 else acc_sz
	var pos := Vector2(bird_draw_w * 0.14, -bird_draw_w * 0.06) if slot == "eyes" else Vector2(bird_draw_w * 0.08, bird_draw_w * 0.15)
	draw_texture_rect(acc_tex, Rect2(pos.x - aw * 0.5, pos.y - ah * 0.5, aw, ah), false, Color(1.0, 1.0, 1.0, alpha))
