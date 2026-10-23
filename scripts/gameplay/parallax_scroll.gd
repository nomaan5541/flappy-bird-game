class_name ParallaxScroll
extends Node2D
## Seamless, infinite, non-repetitive multi-layer parallax environment controller.
## Coordinates Layer 1 (Sky & Celestial), Layer 2 (Distant Mountains & Floating Landmarks),
## Layer 2.5 (Independent Clouds), Layer 3 (Streaming Midground Segments),
## Layer 4 (Ambient Particles, Birds & Weather), and Layer 4.5 (Foreground Ground).

const LANDMARK_POOL_SIZE := 3

@export var base_speed: float = 245.0
@export var ground_factor: float = 1.0

var is_scrolling: bool = true

@onready var sky_gradient_rect: TextureRect = $SkyLayer/SkyGradient
@onready var celestial_root: Node2D = $SkyLayer/CelestialRoot
@onready var far_mountains: SegmentStreamer = $DistantMountains
@onready var landmarks_root: Node2D = $DistantLandmarks
@onready var cloud_pool: CloudPool = $CloudLayer
@onready var midground_base: ColorRect = $MidgroundBase
@onready var midground_segments: SegmentStreamer = $MidgroundSegments
@onready var ambient_weather: AmbientWeatherLayer = $AmbientWeather
@onready var ground_soil: ColorRect = $GroundSoilBackdrop
@onready var ground_a: Sprite2D = $GroundLayer/GroundA
@onready var ground_b: Sprite2D = $GroundLayer/GroundB
@onready var ground_c: Sprite2D = $GroundLayer/GroundC

var _world_config: WorldEnvironmentConfig
var _weather: int = 0
var _ground_w: float = 1169.6
var _ground_sprites: Array[Sprite2D] = []
var _landmark_textures: Array[Texture2D] = []
var _landmark_pool: Array[Sprite2D] = []
var _landmark_base_y: PackedFloat32Array = PackedFloat32Array()
var _landmark_phase: PackedFloat32Array = PackedFloat32Array()
var _landmark_scroll_factor: float = 0.15
var _landmark_rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _celestial_glow: Sprite2D
var _celestial_core: Polygon2D
var _celestial_base_pos: Vector2 = Vector2(560.0, 185.0)
var _world_grade_rect: ColorRect
var _world_scenery: WorldSceneryRenderer
var _time: float = 0.0
var _viewport_left: float = -220.0
var _viewport_right: float = 940.0


func _ready() -> void:
	_ground_sprites = [ground_a, ground_b, ground_c]
	_ensure_extra_ground_tiles(5)
	_build_celestial_visuals()
	_build_landmark_pool()
	_build_world_grade_overlay()
	_world_scenery = WorldSceneryRenderer.new()
	_world_scenery.name = "WorldSceneryRenderer"
	add_child(_world_scenery)
	_update_viewport_bounds()

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)

	if EnvironmentManager != null:
		EnvironmentManager.world_changed.connect(_on_world_changed)
		EnvironmentManager.weather_changed.connect(_on_weather_changed)
		EnvironmentManager.environment_reset.connect(_on_environment_reset)
		apply_world(EnvironmentManager.get_current_world(), EnvironmentManager.current_weather)
	else:
		_align_ground()


func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.disconnect(_on_viewport_size_changed)
	if EnvironmentManager != null:
		if EnvironmentManager.world_changed.is_connected(_on_world_changed):
			EnvironmentManager.world_changed.disconnect(_on_world_changed)
		if EnvironmentManager.weather_changed.is_connected(_on_weather_changed):
			EnvironmentManager.weather_changed.disconnect(_on_weather_changed)
		if EnvironmentManager.environment_reset.is_connected(_on_environment_reset):
			EnvironmentManager.environment_reset.disconnect(_on_environment_reset)


func _ensure_extra_ground_tiles(desired_count: int) -> void:
	if ground_a == null or ground_a.get_parent() == null:
		return
	var parent_layer := ground_a.get_parent()
	while _ground_sprites.size() < desired_count:
		var extra := Sprite2D.new()
		extra.name = "GroundExtra_%d" % _ground_sprites.size()
		extra.texture = ground_a.texture
		extra.scale = ground_a.scale
		extra.position = ground_a.position
		extra.centered = false
		parent_layer.add_child(extra)
		_ground_sprites.append(extra)


func _on_viewport_size_changed() -> void:
	_update_viewport_bounds()
	_align_ground()


func _build_celestial_visuals() -> void:
	if celestial_root == null:
		return
	_celestial_base_pos = celestial_root.position

	var glow_grad := Gradient.new()
	glow_grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	glow_grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.92),
		Color(1.0, 1.0, 1.0, 0.36),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var glow_tex := GradientTexture2D.new()
	glow_tex.gradient = glow_grad
	glow_tex.width = 256
	glow_tex.height = 256
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(0.5, 0.0)

	_celestial_glow = Sprite2D.new()
	_celestial_glow.name = "GlowHalo"
	_celestial_glow.texture = glow_tex
	_celestial_glow.scale = Vector2(1.35, 1.35)
	celestial_root.add_child(_celestial_glow)

	_celestial_core = Polygon2D.new()
	_celestial_core.name = "CelestialCore"
	_celestial_core.polygon = _make_circle_poly(44.0, 24)
	celestial_root.add_child(_celestial_core)


func _make_circle_poly(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(segments)
	for i in range(segments):
		var angle := (float(i) / float(segments)) * TAU
		pts[i] = Vector2(cos(angle) * radius, sin(angle) * radius)
	return pts


func _build_landmark_pool() -> void:
	if landmarks_root == null:
		return
	for i in range(LANDMARK_POOL_SIZE):
		var sp := Sprite2D.new()
		sp.name = "Landmark_%d" % i
		sp.centered = true
		sp.visible = false
		landmarks_root.add_child(sp)
		_landmark_pool.append(sp)
		_landmark_base_y.append(280.0)
		_landmark_phase.append(0.0)


func _build_world_grade_overlay() -> void:
	_world_grade_rect = ColorRect.new()
	_world_grade_rect.name = "WorldGradeOverlay"
	_world_grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_grade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_world_grade_rect.z_index = 2
	add_child(_world_grade_rect)


func _update_viewport_bounds() -> void:
	var vp := get_viewport_rect().size
	var half_w := maxf(360.0, vp.x * 0.5)
	var half_h := maxf(640.0, vp.y * 0.5)
	_viewport_left = 360.0 - half_w - 180.0
	_viewport_right = 360.0 + half_w + 180.0
	var pad_left := _viewport_left - 240.0
	var pad_right := _viewport_right + 240.0
	var pad_top := 640.0 - half_h - 240.0
	var pad_bottom := 640.0 + half_h + 360.0

	if sky_gradient_rect != null:
		sky_gradient_rect.offset_left = pad_left
		sky_gradient_rect.offset_right = pad_right
		sky_gradient_rect.offset_top = pad_top
		sky_gradient_rect.offset_bottom = pad_bottom
	if midground_base != null:
		midground_base.offset_left = pad_left
		midground_base.offset_right = pad_right
	if ground_soil != null:
		ground_soil.offset_left = pad_left
		ground_soil.offset_right = pad_right
		ground_soil.offset_bottom = pad_bottom
	if _world_grade_rect != null:
		_world_grade_rect.offset_left = pad_left
		_world_grade_rect.offset_right = pad_right
		_world_grade_rect.offset_top = pad_top
		_world_grade_rect.offset_bottom = pad_bottom

	if far_mountains != null:
		far_mountains.set_viewport_bounds(_viewport_left, _viewport_right)
	if midground_segments != null:
		midground_segments.set_viewport_bounds(_viewport_left, _viewport_right)
	if cloud_pool != null:
		cloud_pool.set_viewport_bounds(_viewport_left, _viewport_right)
	if ambient_weather != null:
		ambient_weather.set_viewport_bounds(_viewport_left, _viewport_right)
	if _world_scenery != null:
		_world_scenery.set_viewport_bounds(_viewport_left, _viewport_right)


func apply_world(config: WorldEnvironmentConfig, weather: int = -1, seed_value: int = -1) -> void:
	if config == null:
		return
	_world_config = config
	_weather = config.default_weather if weather < 0 else weather

	_update_viewport_bounds()
	_apply_sky_and_celestial()
	if _world_grade_rect != null and EnvironmentManager != null:
		_world_grade_rect.color = EnvironmentManager.get_world_grade_color(config.world_id)

	var use_proc := config.uses_procedural_scenery
	if far_mountains != null:
		far_mountains.visible = not use_proc
	if landmarks_root != null:
		landmarks_root.visible = not use_proc
	if midground_segments != null:
		midground_segments.visible = not use_proc
	if midground_base != null:
		midground_base.visible = not use_proc
	var ground_layer_node := get_node_or_null("GroundLayer") as Node2D
	if ground_layer_node != null:
		ground_layer_node.visible = not use_proc
	if cloud_pool != null:
		cloud_pool.visible = config.show_clouds

	if not use_proc:
		# Load Layer 2: Distant mountains
		var far_texs := _load_textures(config.far_mountain_paths)
		far_mountains.configure(
			far_texs,
			PackedFloat32Array(),
			config.far_scroll_factor,
			config.far_scale,
			config.far_y_offset,
			_weather_tint(config.far_mountain_tint, 0.7),
			1,
			0.13,
			config.far_y_offsets
		)

		# Load Layer 2: Distant floating landmarks
		_landmark_textures = _load_textures(config.landmark_paths)
		_landmark_scroll_factor = config.landmark_scroll_factor

		# Load Layer 3: Midground streaming segments
		var seg_texs := _load_textures(config.segment_paths)
		midground_segments.configure(
			seg_texs,
			config.segment_weights,
			config.midground_scroll_factor,
			config.midground_scale,
			config.midground_y_offset,
			_weather_tint(config.segment_tint, 0.6),
			config.recent_history_size,
			0.13,
			config.segment_y_offsets
		)
		if midground_base != null:
			midground_base.color = _weather_tint(config.midground_base_color, 0.6)

		# Load Layer 4.5: Foreground ground strip
		if ResourceLoader.exists(config.ground_path):
			var g_tex: Texture2D = load(config.ground_path)
			for g in _ground_sprites:
				if g != null:
					g.texture = g_tex
					g.modulate = _weather_tint(config.ground_tint, 0.45)

	# Load Layer 2.5: Independent clouds (when enabled for this world)
	if config.show_clouds:
		var cloud_texs := _load_textures(config.cloud_paths)
		cloud_pool.configure(
			cloud_texs,
			config.cloud_count,
			config.cloud_speed_min,
			config.cloud_speed_max,
			_weather_tint(config.cloud_tint, 0.65)
		)

	if ground_soil != null:
		ground_soil.color = _weather_tint(config.ground_soil_color, 0.45)

	if _world_scenery != null:
		_world_scenery.configure_world(config.world_id, seed_value)

	reset_environment(seed_value)
	_apply_weather_visuals()


func _load_textures(paths: PackedStringArray) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for p in paths:
		if ResourceLoader.exists(p):
			var t := load(p) as Texture2D
			if t != null:
				out.append(t)
	return out


func _apply_sky_and_celestial() -> void:
	if _world_config == null:
		return

	var top_c := _world_config.sky_top_color
	var mid_c := _world_config.sky_mid_color
	var hor_c := _world_config.sky_horizon_color
	var haze_c := _world_config.sky_ground_haze_color

	# Subtle weather atmospheric grading on the sky (preserve native night/cosmic worlds' custom palettes)
	match _weather:
		EnvironmentManager.WeatherType.CLOUDY, EnvironmentManager.WeatherType.FOGGY:
			top_c = top_c.lerp(Color(0.46, 0.58, 0.68), 0.35)
			mid_c = mid_c.lerp(Color(0.64, 0.74, 0.80), 0.35)
			hor_c = hor_c.lerp(Color(0.84, 0.90, 0.92), 0.35)
		EnvironmentManager.WeatherType.RAINY:
			top_c = top_c.lerp(Color(0.24, 0.36, 0.50), 0.50)
			mid_c = mid_c.lerp(Color(0.42, 0.54, 0.66), 0.45)
			hor_c = hor_c.lerp(Color(0.68, 0.76, 0.82), 0.40)
		EnvironmentManager.WeatherType.STORMY:
			top_c = top_c.lerp(Color(0.12, 0.16, 0.28), 0.68)
			mid_c = mid_c.lerp(Color(0.22, 0.28, 0.40), 0.62)
			hor_c = hor_c.lerp(Color(0.44, 0.50, 0.58), 0.52)
		EnvironmentManager.WeatherType.NIGHTTIME:
			if not _world_config.show_stars:
				top_c = Color(0.04, 0.07, 0.20, 1.0)
				mid_c = Color(0.09, 0.16, 0.36, 1.0)
				hor_c = Color(0.18, 0.30, 0.50, 1.0)
				haze_c = Color(0.16, 0.28, 0.42, 1.0)
		EnvironmentManager.WeatherType.SNOWY:
			if not _world_config.uses_procedural_scenery:
				top_c = top_c.lerp(Color(0.44, 0.62, 0.82), 0.42)
				mid_c = mid_c.lerp(Color(0.72, 0.84, 0.94), 0.42)
				hor_c = hor_c.lerp(Color(0.92, 0.96, 1.0), 0.45)

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.36, 0.66, 1.0])
	grad.colors = PackedColorArray([top_c, mid_c, hor_c, haze_c])

	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 16
	gtex.height = 512
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	if sky_gradient_rect != null:
		sky_gradient_rect.texture = gtex

	# Celestial body (Sun or Moon)
	if celestial_root != null and _celestial_core != null and _celestial_glow != null:
		var is_night := (_weather == EnvironmentManager.WeatherType.NIGHTTIME)
		var show_cel := (_world_config.celestial_type != "none")
		celestial_root.visible = show_cel
		if is_night and not _world_config.show_stars:
			_celestial_core.color = Color(0.95, 0.97, 1.0, 0.96)
			_celestial_glow.modulate = Color(0.62, 0.80, 1.0, 0.55)
		else:
			var dim := 0.55 if (_weather == EnvironmentManager.WeatherType.RAINY or _weather == EnvironmentManager.WeatherType.STORMY) else 1.0
			_celestial_core.color = _world_config.celestial_color * Color(1, 1, 1, dim)
			_celestial_glow.modulate = _world_config.celestial_glow_color * Color(1, 1, 1, minf(1.0, dim * 1.45))


func _weather_tint(base_color: Color, strength: float) -> Color:
	var target := Color.WHITE
	var blend := 0.0
	match _weather:
		EnvironmentManager.WeatherType.CLOUDY, EnvironmentManager.WeatherType.FOGGY:
			target = Color(0.86, 0.90, 0.94, 1.0)
			blend = 0.25 * strength
		EnvironmentManager.WeatherType.RAINY:
			target = Color(0.72, 0.80, 0.90, 1.0)
			blend = 0.42 * strength
		EnvironmentManager.WeatherType.STORMY:
			target = Color(0.58, 0.64, 0.78, 1.0)
			blend = 0.55 * strength
		EnvironmentManager.WeatherType.NIGHTTIME:
			target = Color(0.46, 0.54, 0.78, 1.0)
			blend = 0.65 * strength
		EnvironmentManager.WeatherType.SNOWY:
			target = Color(0.88, 0.94, 1.0, 1.0)
			blend = 0.32 * strength
	var out := base_color.lerp(base_color * target, blend)
	out.a = base_color.a
	return out


func _apply_weather_visuals() -> void:
	if _world_config == null:
		return
	_apply_sky_and_celestial()
	far_mountains.apply_tint(_weather_tint(_world_config.far_mountain_tint, 0.7))
	midground_segments.apply_tint(_weather_tint(_world_config.segment_tint, 0.6))
	if midground_base != null:
		midground_base.color = _weather_tint(_world_config.midground_base_color, 0.6)
	for g in _ground_sprites:
		if g != null:
			g.modulate = _weather_tint(_world_config.ground_tint, 0.45)
	if ground_soil != null:
		ground_soil.color = _weather_tint(_world_config.ground_soil_color, 0.45)
	for lm in _landmark_pool:
		lm.modulate = _weather_tint(_world_config.landmark_tint, 0.65)

	var cloud_speed_mult := 1.0
	var cloud_alpha_mult := 1.0
	var cloud_bonus := 0
	match _weather:
		EnvironmentManager.WeatherType.CLOUDY:
			cloud_bonus = 3
		EnvironmentManager.WeatherType.WINDY:
			cloud_speed_mult = 1.75
		EnvironmentManager.WeatherType.RAINY:
			cloud_speed_mult = 1.25
			cloud_bonus = 2
		EnvironmentManager.WeatherType.STORMY:
			cloud_speed_mult = 1.85
			cloud_bonus = 3
		EnvironmentManager.WeatherType.NIGHTTIME:
			cloud_alpha_mult = 0.55

	cloud_pool.apply_tint(_weather_tint(_world_config.cloud_tint, 0.65), cloud_alpha_mult)
	cloud_pool.set_weather_modifiers(cloud_speed_mult, cloud_alpha_mult, cloud_bonus)
	if ambient_weather != null:
		ambient_weather.apply_config(_world_config, _weather)


func reset_environment(seed_value: int = -1) -> void:
	_time = 0.0
	_update_viewport_bounds()
	var use_proc := _world_config != null and _world_config.uses_procedural_scenery
	if celestial_root != null:
		celestial_root.position = _celestial_base_pos
	if not use_proc:
		if far_mountains != null:
			far_mountains.reset_stream(seed_value)
		if midground_segments != null:
			midground_segments.reset_stream(seed_value + 101 if seed_value >= 0 else -1)
		_reset_landmarks(seed_value)
		_align_ground()
	if cloud_pool != null and (_world_config == null or _world_config.show_clouds):
		cloud_pool.reset_clouds(seed_value)
	if ambient_weather != null:
		ambient_weather.reset_ambient(seed_value)


func _reset_landmarks(seed_value: int = -1) -> void:
	if seed_value >= 0:
		_landmark_rng.seed = seed_value + 5050
	else:
		_landmark_rng.randomize()

	var cursor_x: float = _viewport_right - 120.0
	for i in range(_landmark_pool.size()):
		var sp := _landmark_pool[i]
		if _landmark_textures.is_empty():
			sp.visible = false
			continue
		sp.texture = _landmark_textures[_landmark_rng.randi_range(0, _landmark_textures.size() - 1)]
		var sc := _landmark_rng.randf_range(0.36, 0.56)
		sp.scale = Vector2(sc, sc)
		sp.flip_h = _landmark_rng.randf() < 0.5
		var y_val := _landmark_rng.randf_range(235.0, 395.0)
		_landmark_base_y[i] = y_val
		_landmark_phase[i] = _landmark_rng.randf_range(0.0, TAU)
		sp.position = Vector2(cursor_x, y_val)
		sp.modulate = _weather_tint(_world_config.landmark_tint, 0.65) if _world_config != null else Color.WHITE
		sp.visible = true
		cursor_x += _landmark_rng.randf_range(680.0, 1180.0)


func _align_ground() -> void:
	if ground_a == null:
		return
	if ground_a.texture != null:
		_ground_w = ground_a.texture.get_size().x * ground_a.scale.x
	else:
		_ground_w = 1169.6
	var start_x := _viewport_left - 40.0
	for i in range(_ground_sprites.size()):
		if _ground_sprites[i] != null:
			_ground_sprites[i].position.x = start_x + float(i) * (_ground_w - 2.0)


func _process(delta: float) -> void:
	if not is_scrolling:
		return
	_time += delta
	var use_proc := _world_config != null and _world_config.uses_procedural_scenery

	# Gentle celestial pulse & slow atmospheric drift
	if celestial_root != null and celestial_root.visible:
		var pulse := 1.35 * (1.0 + sin(_time * 1.4) * 0.055)
		if _celestial_glow != null:
			_celestial_glow.scale = Vector2(pulse, pulse)
		celestial_root.position.y = _celestial_base_pos.y + sin(_time * 0.45) * 4.0

	if not use_proc:
		if far_mountains != null:
			far_mountains.advance(base_speed, delta)
		_advance_landmarks(delta)
		if midground_segments != null:
			midground_segments.advance(base_speed, delta)
		_scroll_ground(base_speed * ground_factor * delta)
	if cloud_pool != null and cloud_pool.visible:
		cloud_pool.advance(base_speed, delta)
	if _world_scenery != null:
		_world_scenery.advance(base_speed, delta)
	if ambient_weather != null:
		ambient_weather.advance(base_speed, delta)


func _advance_landmarks(delta: float) -> void:
	if _landmark_textures.is_empty():
		return
	var dx := base_speed * _landmark_scroll_factor * delta
	var rightmost_x := _viewport_right + 160.0
	for sp in _landmark_pool:
		if sp.visible:
			rightmost_x = maxf(rightmost_x, sp.position.x)

	for i in range(_landmark_pool.size()):
		var sp := _landmark_pool[i]
		if not sp.visible:
			continue
		sp.position.x -= dx
		sp.position.y = _landmark_base_y[i] + sin(_time * 1.15 + _landmark_phase[i]) * 7.0
		var half_w := (sp.texture.get_size().x * sp.scale.x * 0.5) if sp.texture != null else 120.0
		if sp.position.x + half_w < _viewport_left - 90.0:
			var sc := _landmark_rng.randf_range(0.36, 0.56)
			sp.scale = Vector2(sc, sc)
			sp.flip_h = _landmark_rng.randf() < 0.5
			_landmark_base_y[i] = _landmark_rng.randf_range(235.0, 395.0)
			sp.position.y = _landmark_base_y[i]
			var next_x := maxf(_viewport_right + half_w + 120.0, rightmost_x + _landmark_rng.randf_range(640.0, 1180.0))
			sp.position.x = next_x
			rightmost_x = next_x


func _scroll_ground(dx: float) -> void:
	if _ground_w <= 0.0:
		return
	var step := _ground_w - 2.0
	var max_x := -INF
	var sway_y := 1058.0 + sin(_time * 2.2) * 2.5
	for g in _ground_sprites:
		if g != null:
			g.position.x -= dx
			g.position.y = sway_y
			max_x = maxf(max_x, g.position.x)
	for g in _ground_sprites:
		if g != null and g.position.x + _ground_w < _viewport_left - 60.0:
			g.position.x = max_x + step
			max_x = g.position.x


func _on_world_changed(cfg: WorldEnvironmentConfig) -> void:
	apply_world(cfg, EnvironmentManager.current_weather)


func _on_weather_changed(new_weather: int) -> void:
	_weather = new_weather
	_apply_weather_visuals()


func _on_environment_reset() -> void:
	reset_environment()


func get_debug_stats() -> Dictionary:
	return {
		"world_id": _world_config.world_id if _world_config != null else "",
		"weather": _weather,
		"far_mountains": far_mountains.get_debug_stats() if far_mountains != null else {},
		"midground": midground_segments.get_debug_stats() if midground_segments != null else {},
		"ground_positions": [_ground_sprites[0].position.x, _ground_sprites[1].position.x, _ground_sprites[2].position.x],
	}
