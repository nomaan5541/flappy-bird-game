class_name AmbientWeatherLayer
extends Node2D
## Manages distant ambient birds, weather particles, subtle lighting, and stars.
## Strictly decorative: zero collisions and tuned low-opacity so gameplay obstacles stay 100% readable.

const BIRD_POOL_SIZE := 5

var _bird_nodes: Array[Node2D] = []
var _bird_speeds: PackedFloat32Array = PackedFloat32Array()
var _bird_phases: PackedFloat32Array = PackedFloat32Array()
var _bird_base_y: PackedFloat32Array = PackedFloat32Array()
var _birds_enabled: bool = true

var _ambient_particles: CPUParticles2D
var _weather_particles: CPUParticles2D
var _fog_band: ColorRect
var _storm_flash: ColorRect
var _star_container: Node2D
var _star_nodes: Array[Polygon2D] = []
var _star_phases: PackedFloat32Array = PackedFloat32Array()

var _time: float = 0.0
var _flash_cooldown: float = 5.5
var _current_weather: int = 0
var _viewport_left: float = -180.0
var _viewport_right: float = 900.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_build_stars()
	_build_distant_birds()
	_build_particles()
	_build_weather_overlays()


func _build_stars() -> void:
	_star_container = Node2D.new()
	_star_container.name = "StarField"
	_star_container.z_index = -36
	_star_container.visible = false
	add_child(_star_container)

	_rng.seed = 42077
	for i in range(36):
		var star := Polygon2D.new()
		var r := _rng.randf_range(1.6, 3.6)
		star.polygon = PackedVector2Array([
			Vector2(0, -r), Vector2(r * 0.38, -r * 0.38),
			Vector2(r, 0), Vector2(r * 0.38, r * 0.38),
			Vector2(0, r), Vector2(-r * 0.38, r * 0.38),
			Vector2(-r, 0), Vector2(-r * 0.38, -r * 0.38),
		])
		star.color = Color(1.0, 0.98, 0.88, 0.85)
		star.position = Vector2(_rng.randf_range(-120.0, 860.0), _rng.randf_range(24.0, 560.0))
		_star_container.add_child(star)
		_star_nodes.append(star)
		_star_phases.append(_rng.randf_range(0.0, TAU))


func _build_distant_birds() -> void:
	var birds_root := Node2D.new()
	birds_root.name = "DistantBirds"
	birds_root.z_index = -14
	add_child(birds_root)

	for i in range(BIRD_POOL_SIZE):
		var holder := Node2D.new()
		holder.name = "AmbientBird_%d" % i
		var line := Line2D.new()
		line.name = "Wings"
		line.width = 2.6
		line.default_color = Color(0.14, 0.30, 0.34, 0.55)
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		line.points = PackedVector2Array([Vector2(-9, -3), Vector2(0, 1), Vector2(9, -3)])
		holder.add_child(line)
		birds_root.add_child(holder)
		_bird_nodes.append(holder)
		_bird_speeds.append(55.0)
		_bird_phases.append(0.0)
		_bird_base_y.append(220.0)


func _build_particles() -> void:
	# Gentle drifting ambient leaves / fireflies / sparkles (behind obstacles so readability is untouched)
	_ambient_particles = CPUParticles2D.new()
	_ambient_particles.name = "AmbientParticles"
	_ambient_particles.z_index = -6
	_ambient_particles.position = Vector2(820.0, 540.0)
	_ambient_particles.amount = 20
	_ambient_particles.lifetime = 6.5
	_ambient_particles.preprocess = 3.0
	_ambient_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ambient_particles.emission_rect_extents = Vector2(90.0, 460.0)
	_ambient_particles.direction = Vector2(-1.0, 0.25)
	_ambient_particles.spread = 22.0
	_ambient_particles.gravity = Vector2(-12.0, 14.0)
	_ambient_particles.initial_velocity_min = 65.0
	_ambient_particles.initial_velocity_max = 125.0
	_ambient_particles.angular_velocity_min = -90.0
	_ambient_particles.angular_velocity_max = 90.0
	_ambient_particles.scale_amount_min = 4.0
	_ambient_particles.scale_amount_max = 8.0
	_ambient_particles.color = Color(0.68, 0.94, 0.42, 0.72)
	add_child(_ambient_particles)

	# Weather-specific precipitation (Rain / Snow / Storm) — subtle & lightweight
	_weather_particles = CPUParticles2D.new()
	_weather_particles.name = "WeatherParticles"
	_weather_particles.z_index = 14
	_weather_particles.position = Vector2(460.0, -40.0)
	_weather_particles.amount = 36
	_weather_particles.lifetime = 2.4
	_weather_particles.preprocess = 1.5
	_weather_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_weather_particles.emission_rect_extents = Vector2(560.0, 20.0)
	_weather_particles.emitting = false
	add_child(_weather_particles)


func _build_weather_overlays() -> void:
	# Soft low-altitude atmospheric mist (never hides obstacles)
	_fog_band = ColorRect.new()
	_fog_band.name = "FogHazeBand"
	_fog_band.z_index = -4
	_fog_band.position = Vector2(-360.0, 680.0)
	_fog_band.size = Vector2(1480.0, 460.0)
	_fog_band.color = Color(0.88, 0.95, 0.96, 0.0)
	_fog_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fog_band)

	# Distant sky lightning tint (very brief, subtle, behind foreground)
	_storm_flash = ColorRect.new()
	_storm_flash.name = "StormFlash"
	_storm_flash.z_index = -35
	_storm_flash.position = Vector2(-360.0, -160.0)
	_storm_flash.size = Vector2(1480.0, 1400.0)
	_storm_flash.color = Color(0.88, 0.95, 1.0, 0.0)
	_storm_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_storm_flash)


func set_viewport_bounds(left_x: float, right_x: float) -> void:
	_viewport_left = left_x
	_viewport_right = right_x
	var span_w := (right_x - left_x) + 480.0
	if _ambient_particles != null:
		_ambient_particles.position.x = right_x + 70.0
	if _fog_band != null:
		_fog_band.position.x = left_x - 240.0
		_fog_band.size.x = span_w
	if _storm_flash != null:
		_storm_flash.position.x = left_x - 240.0
		_storm_flash.size.x = span_w


func apply_config(config: WorldEnvironmentConfig, weather: int) -> void:
	_current_weather = weather
	_birds_enabled = config.ambient_distant_birds and weather != EnvironmentManager.WeatherType.STORMY and weather != EnvironmentManager.WeatherType.NIGHTTIME
	for b in _bird_nodes:
		b.visible = _birds_enabled

	if _star_container != null:
		_star_container.visible = config.show_stars or weather == EnvironmentManager.WeatherType.NIGHTTIME

	_configure_ambient_particles(config, weather)
	_configure_weather_particles(weather)


func _configure_ambient_particles(config: WorldEnvironmentConfig, weather: int) -> void:
	if _ambient_particles == null:
		return
	var is_night := (weather == EnvironmentManager.WeatherType.NIGHTTIME)
	var is_windy := (weather == EnvironmentManager.WeatherType.WINDY)
	var style := config.ambient_particle_style

	match style:
		"tropical_sparkles":
			_ambient_particles.amount = 22
			_ambient_particles.lifetime = 4.8
			_ambient_particles.direction = Vector2(-1.0, 0.08)
			_ambient_particles.spread = 28.0
			_ambient_particles.gravity = Vector2(-10.0, 4.0)
			_ambient_particles.initial_velocity_min = 45.0
			_ambient_particles.initial_velocity_max = 95.0
			_ambient_particles.scale_amount_min = 3.5
			_ambient_particles.scale_amount_max = 6.5
			_ambient_particles.color = Color(1.0, 0.94, 0.56, 0.72)
			_ambient_particles.emitting = true
		"snow_crystals":
			_ambient_particles.amount = 28
			_ambient_particles.lifetime = 5.8
			_ambient_particles.direction = Vector2(-0.65, 0.75)
			_ambient_particles.spread = 26.0
			_ambient_particles.gravity = Vector2(-14.0, 22.0)
			_ambient_particles.initial_velocity_min = 50.0
			_ambient_particles.initial_velocity_max = 105.0
			_ambient_particles.scale_amount_min = 3.5
			_ambient_particles.scale_amount_max = 6.8
			_ambient_particles.color = Color(0.92, 0.98, 1.0, 0.78)
			_ambient_particles.emitting = true
		"cyber_sparks":
			_ambient_particles.amount = 24
			_ambient_particles.lifetime = 3.4
			_ambient_particles.direction = Vector2(-1.0, -0.18)
			_ambient_particles.spread = 18.0
			_ambient_particles.gravity = Vector2(-24.0, -6.0)
			_ambient_particles.initial_velocity_min = 120.0
			_ambient_particles.initial_velocity_max = 210.0
			_ambient_particles.scale_amount_min = 2.8
			_ambient_particles.scale_amount_max = 5.2
			_ambient_particles.color = Color(0.22, 0.96, 1.0, 0.80)
			_ambient_particles.emitting = true
		"sunset_embers":
			_ambient_particles.amount = 22
			_ambient_particles.lifetime = 5.4
			_ambient_particles.direction = Vector2(-0.85, -0.45)
			_ambient_particles.spread = 32.0
			_ambient_particles.gravity = Vector2(-12.0, -18.0)
			_ambient_particles.initial_velocity_min = 42.0
			_ambient_particles.initial_velocity_max = 92.0
			_ambient_particles.scale_amount_min = 3.5
			_ambient_particles.scale_amount_max = 6.5
			_ambient_particles.color = Color(1.0, 0.80, 0.30, 0.82)
			_ambient_particles.emitting = true
		"cosmic_dust":
			_ambient_particles.amount = 26
			_ambient_particles.lifetime = 6.2
			_ambient_particles.direction = Vector2(-1.0, 0.04)
			_ambient_particles.spread = 24.0
			_ambient_particles.gravity = Vector2(-6.0, 0.0)
			_ambient_particles.initial_velocity_min = 38.0
			_ambient_particles.initial_velocity_max = 88.0
			_ambient_particles.scale_amount_min = 2.6
			_ambient_particles.scale_amount_max = 5.4
			_ambient_particles.color = Color(0.84, 0.78, 1.0, 0.80)
			_ambient_particles.emitting = true
		_:
			if is_night:
				# Soft warm fireflies drifting gently
				_ambient_particles.amount = 18
				_ambient_particles.lifetime = 5.0
				_ambient_particles.direction = Vector2(-1.0, -0.1)
				_ambient_particles.spread = 35.0
				_ambient_particles.gravity = Vector2(0.0, -4.0)
				_ambient_particles.initial_velocity_min = 30.0
				_ambient_particles.initial_velocity_max = 65.0
				_ambient_particles.scale_amount_min = 3.5
				_ambient_particles.scale_amount_max = 6.5
				_ambient_particles.color = Color(1.0, 0.95, 0.45, 0.78)
				_ambient_particles.emitting = true
			else:
				_ambient_particles.amount = 28 if is_windy else 16
				_ambient_particles.lifetime = 4.5 if is_windy else 6.5
				_ambient_particles.direction = Vector2(-1.0, 0.18)
				_ambient_particles.spread = 20.0
				_ambient_particles.gravity = Vector2(-28.0 if is_windy else -8.0, 12.0)
				_ambient_particles.initial_velocity_min = 135.0 if is_windy else 55.0
				_ambient_particles.initial_velocity_max = 220.0 if is_windy else 105.0
				_ambient_particles.scale_amount_min = 4.0
				_ambient_particles.scale_amount_max = 7.5
				_ambient_particles.color = config.ambient_particle_color
				_ambient_particles.emitting = true


func _configure_weather_particles(weather: int) -> void:
	if _weather_particles == null:
		return
	_fog_band.color.a = 0.0
	_storm_flash.color.a = 0.0

	match weather:
		EnvironmentManager.WeatherType.RAINY, EnvironmentManager.WeatherType.STORMY:
			var heavy := (weather == EnvironmentManager.WeatherType.STORMY)
			_weather_particles.amount = 48 if heavy else 32
			_weather_particles.lifetime = 1.6
			_weather_particles.direction = Vector2(-0.35, 1.0)
			_weather_particles.spread = 4.0
			_weather_particles.gravity = Vector2(-40.0, 420.0)
			_weather_particles.initial_velocity_min = 420.0
			_weather_particles.initial_velocity_max = 560.0
			_weather_particles.scale_amount_min = 2.5
			_weather_particles.scale_amount_max = 4.0
			_weather_particles.color = Color(0.78, 0.90, 1.0, 0.36 if heavy else 0.28)
			_weather_particles.emitting = true
		EnvironmentManager.WeatherType.SNOWY:
			_weather_particles.amount = 34
			_weather_particles.lifetime = 5.5
			_weather_particles.direction = Vector2(-0.28, 1.0)
			_weather_particles.spread = 22.0
			_weather_particles.gravity = Vector2(-18.0, 26.0)
			_weather_particles.initial_velocity_min = 75.0
			_weather_particles.initial_velocity_max = 135.0
			_weather_particles.scale_amount_min = 3.5
			_weather_particles.scale_amount_max = 7.0
			_weather_particles.color = Color(0.96, 0.99, 1.0, 0.58)
			_weather_particles.emitting = true
		EnvironmentManager.WeatherType.FOGGY:
			_weather_particles.emitting = false
			_fog_band.color = Color(0.88, 0.95, 0.95, 0.20)
		_:
			_weather_particles.emitting = false


func reset_ambient(seed_value: int = -1) -> void:
	_time = 0.0
	_flash_cooldown = 4.5
	if seed_value >= 0:
		_rng.seed = seed_value + 9001
	else:
		_rng.randomize()

	for i in range(_bird_nodes.size()):
		var b := _bird_nodes[i]
		b.position = Vector2(
			_rng.randf_range(_viewport_left, _viewport_right + 320.0),
			_rng.randf_range(130.0, 390.0)
		)
		_bird_base_y[i] = b.position.y
		_bird_speeds[i] = _rng.randf_range(42.0, 88.0)
		_bird_phases[i] = _rng.randf_range(0.0, TAU)
		var sc := _rng.randf_range(0.65, 1.15)
		b.scale = Vector2(sc, sc)


func advance(base_speed: float, delta: float) -> void:
	_time += delta

	# Twinkle stars when visible
	if _star_container != null and _star_container.visible:
		for i in range(_star_nodes.size()):
			var a := 0.45 + 0.45 * sin(_time * 2.4 + _star_phases[i])
			_star_nodes[i].modulate.a = a

	# Distant gliding ambient birds
	if _birds_enabled:
		for i in range(_bird_nodes.size()):
			var b := _bird_nodes[i]
			var spd := _bird_speeds[i] + base_speed * 0.12
			b.position.x -= spd * delta
			b.position.y = _bird_base_y[i] + sin(_time * 2.1 + _bird_phases[i]) * 9.0
			var wings := b.get_node_or_null("Wings") as Line2D
			if wings != null:
				var flap_y := sin(_time * 7.5 + _bird_phases[i]) * 4.5
				wings.points = PackedVector2Array([Vector2(-9, flap_y), Vector2(0, 1.5), Vector2(9, flap_y)])
			if b.position.x < _viewport_left - 80.0:
				b.position.x = _viewport_right + _rng.randf_range(80.0, 420.0)
				_bird_base_y[i] = _rng.randf_range(130.0, 390.0)
				b.position.y = _bird_base_y[i]
				_bird_speeds[i] = _rng.randf_range(42.0, 88.0)

	# Subtle distant storm flash
	if _current_weather == EnvironmentManager.WeatherType.STORMY:
		_flash_cooldown -= delta
		if _flash_cooldown <= 0.0:
			_flash_cooldown = _rng.randf_range(5.0, 10.5)
			_storm_flash.color.a = 0.24
		elif _storm_flash.color.a > 0.0:
			_storm_flash.color.a = maxf(0.0, _storm_flash.color.a - delta * 1.1)
