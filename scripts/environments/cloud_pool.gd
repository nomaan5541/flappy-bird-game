class_name CloudPool
extends Node2D
## Object-pooled independent cloud system with varied shapes, scales, altitudes, and drift speeds.
## Clouds spawn strictly offscreen right and recycle strictly after leaving offscreen left.

@export var max_clouds: int = 10
@export var min_y: float = 75.0
@export var max_y: float = 470.0
@export var ambient_breeze_px: float = 14.0

var _textures: Array[Texture2D] = []
var _pool: Array[Sprite2D] = []
var _speed_factors: PackedFloat32Array = PackedFloat32Array()
var _breeze_speeds: PackedFloat32Array = PackedFloat32Array()
var _base_y: PackedFloat32Array = PackedFloat32Array()
var _bob_phase: PackedFloat32Array = PackedFloat32Array()
var _active_count: int = 7
var _speed_min: float = 0.05
var _speed_max: float = 0.15
var _tint: Color = Color.WHITE
var _weather_speed_mult: float = 1.0
var _weather_alpha_mult: float = 1.0
var _time: float = 0.0
var _viewport_left: float = -180.0
var _viewport_right: float = 900.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_ensure_pool()


func _ensure_pool() -> void:
	if not _pool.is_empty():
		return
	for i in range(max_clouds):
		var sp := Sprite2D.new()
		sp.name = "Cloud_%d" % i
		sp.centered = true
		sp.visible = false
		add_child(sp)
		_pool.append(sp)
		_speed_factors.append(0.1)
		_breeze_speeds.append(12.0)
		_base_y.append(200.0)
		_bob_phase.append(0.0)


func configure(
	textures: Array[Texture2D],
	count: int,
	speed_min: float,
	speed_max: float,
	tint: Color
) -> void:
	_ensure_pool()
	_textures = textures
	_active_count = clampi(count, 0, max_clouds)
	_speed_min = speed_min
	_speed_max = speed_max
	_tint = tint
	apply_tint(_tint, _weather_alpha_mult)


func set_weather_modifiers(speed_mult: float, alpha_mult: float, density_bonus: int = 0) -> void:
	_weather_speed_mult = maxf(0.2, speed_mult)
	_weather_alpha_mult = clampf(alpha_mult, 0.0, 1.0)
	var desired := clampi(_active_count + density_bonus, 0, max_clouds)
	for i in range(_pool.size()):
		var should_show := i < desired and not _textures.is_empty() and _weather_alpha_mult > 0.02
		if should_show and not _pool[i].visible:
			_randomize_cloud(i, true)
		_pool[i].visible = should_show
	apply_tint(_tint, _weather_alpha_mult)


func apply_tint(tint: Color, alpha_mult: float = 1.0) -> void:
	_tint = tint
	_weather_alpha_mult = alpha_mult
	for i in range(_pool.size()):
		var depth_alpha := lerpf(0.76, 0.96, float(i % 3) / 2.0)
		var c := _tint
		c.a = _tint.a * depth_alpha * _weather_alpha_mult
		_pool[i].modulate = c


func set_viewport_bounds(left_x: float, right_x: float) -> void:
	_viewport_left = left_x
	_viewport_right = right_x


func reset_clouds(seed_value: int = -1) -> void:
	_ensure_pool()
	_time = 0.0
	if seed_value >= 0:
		_rng.seed = seed_value + 1337
	else:
		_rng.randomize()

	if _textures.is_empty():
		for sp in _pool:
			sp.visible = false
		return

	var span := (_viewport_right - _viewport_left) + 320.0
	var count := mini(_active_count, _pool.size())
	for i in range(_pool.size()):
		if i < count:
			_randomize_cloud(i, false)
			var slot_x := _viewport_left - 80.0 + (float(i) + _rng.randf_range(0.15, 0.85)) * (span / maxf(1.0, float(count)))
			_pool[i].position.x = slot_x
			_pool[i].visible = _weather_alpha_mult > 0.02
		else:
			_pool[i].visible = false


func advance(base_speed: float, delta: float) -> void:
	if _textures.is_empty():
		return
	_time += delta
	for i in range(_pool.size()):
		var sp := _pool[i]
		if not sp.visible:
			continue
		var spd := (base_speed * _speed_factors[i] + _breeze_speeds[i]) * _weather_speed_mult
		sp.position.x -= spd * delta
		sp.position.y = _base_y[i] + sin(_time * 0.75 + _bob_phase[i]) * 5.0

		var half_w := _get_half_width(sp)
		if sp.position.x + half_w < _viewport_left - 50.0:
			_randomize_cloud(i, true)


func _randomize_cloud(index: int, spawn_offscreen_right: bool) -> void:
	if _textures.is_empty():
		return
	var sp := _pool[index]
	var tex := _textures[_rng.randi_range(0, _textures.size() - 1)]
	sp.texture = tex
	var sc := _rng.randf_range(0.42, 0.92)
	sp.scale = Vector2(sc, sc)
	sp.flip_h = _rng.randf() < 0.5

	# Spread across vertical altitude bands so clouds don't clump
	var band := index % 3
	var band_h := (max_y - min_y) / 3.0
	var y_val := min_y + float(band) * band_h + _rng.randf_range(10.0, band_h - 10.0)
	_base_y[index] = y_val
	_bob_phase[index] = _rng.randf_range(0.0, TAU)
	_speed_factors[index] = _rng.randf_range(_speed_min, _speed_max)
	_breeze_speeds[index] = _rng.randf_range(ambient_breeze_px * 0.5, ambient_breeze_px * 1.4)

	var depth_alpha := lerpf(0.76, 0.96, (sc - 0.42) / 0.50)
	var c := _tint
	c.a = _tint.a * depth_alpha * _weather_alpha_mult
	sp.modulate = c

	sp.position.y = y_val
	if spawn_offscreen_right:
		var half_w := _get_half_width(sp)
		sp.position.x = _viewport_right + half_w + _rng.randf_range(40.0, 260.0)


func _get_half_width(sp: Sprite2D) -> float:
	if sp != null and sp.texture != null:
		return sp.texture.get_size().x * sp.scale.x * 0.5
	return 160.0
