class_name PowerupPickup
extends Area2D
## Object-pooled in-run collectible power-up orb (Shield, Magnet, Slow-Mo, 2x Coin)
## with glowing animated icon, pulsing particle ring, orbiting sparkles, and bobbing motion.

signal collected(powerup_type: String, world_pos: Vector2)

const POWERUP_META := {
	"shield": {
		"name": "SHIELD",
		"icon": "res://assets/icons/powerup_shield.png",
		"color": Color(0.22, 0.94, 1.0, 0.95),
		"bg_color": Color(0.08, 0.45, 0.62, 0.55),
	},
	"magnet": {
		"name": "MAGNET",
		"icon": "res://assets/icons/powerup_magnet.png",
		"color": Color(0.94, 0.36, 0.96, 0.95),
		"bg_color": Color(0.45, 0.14, 0.58, 0.55),
	},
	"slowmo": {
		"name": "SLOW-MO",
		"icon": "res://assets/icons/powerup_slowmo.png",
		"color": Color(0.48, 0.88, 1.0, 0.95),
		"bg_color": Color(0.14, 0.38, 0.64, 0.55),
	},
	"2x_coin": {
		"name": "2x COINS",
		"icon": "res://assets/icons/powerup_2xcoin.png",
		"color": Color(1.0, 0.82, 0.18, 0.95),
		"bg_color": Color(0.62, 0.40, 0.04, 0.55),
	},
}

static var _tex_cache: Dictionary = {}

var powerup_type: String = "shield"
var scroll_speed: float = 245.0
var is_moving: bool = false
var is_active: bool = false
var despawn_x: float = -320.0

var _base_y: float = 0.0
var _time: float = 0.0
var _collected: bool = false
var _accent: Color = Color(0.22, 0.94, 1.0, 0.95)
var _collect_tween: Tween

var _outer_ring: Line2D
var _inner_disc: Polygon2D
var _orbit_dots: Array[Polygon2D] = []
var _sparkles: CPUParticles2D

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	_base_y = position.y
	body_entered.connect(_on_body_entered)
	_build_orb_visuals()


func _build_orb_visuals() -> void:
	# Soft glowing backdrop disc
	_inner_disc = Polygon2D.new()
	_inner_disc.name = "GlowDisc"
	var disc_pts := PackedVector2Array()
	for i in range(20):
		var ang := (float(i) / 20.0) * TAU
		disc_pts.append(Vector2(cos(ang) * 34.0, sin(ang) * 34.0))
	_inner_disc.polygon = disc_pts
	_inner_disc.color = Color(0.14, 0.52, 0.68, 0.45)
	_inner_disc.z_index = -2
	add_child(_inner_disc)

	# Pulsing glowing outer ring
	_outer_ring = Line2D.new()
	_outer_ring.name = "PulseRing"
	_outer_ring.width = 4.5
	_outer_ring.closed = true
	_outer_ring.z_index = -1
	var ring_pts := PackedVector2Array()
	for i in range(24):
		var ang := (float(i) / 24.0) * TAU
		ring_pts.append(Vector2(cos(ang) * 38.0, sin(ang) * 38.0))
	_outer_ring.points = ring_pts
	add_child(_outer_ring)

	# 3 orbiting glowing sparkle diamonds
	for i in range(3):
		var dot := Polygon2D.new()
		dot.name = "OrbitSpark_%d" % i
		dot.polygon = PackedVector2Array([
			Vector2(0, -5), Vector2(4, 0), Vector2(0, 5), Vector2(-4, 0),
		])
		dot.z_index = 2
		add_child(dot)
		_orbit_dots.append(dot)

	# Ambient particle ring
	_sparkles = CPUParticles2D.new()
	_sparkles.name = "OrbSparkles"
	_sparkles.amount = 8
	_sparkles.lifetime = 0.65
	_sparkles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_sparkles.emission_sphere_radius = 28.0
	_sparkles.direction = Vector2(-1.0, 0.0)
	_sparkles.spread = 180.0
	_sparkles.gravity = Vector2.ZERO
	_sparkles.initial_velocity_min = 12.0
	_sparkles.initial_velocity_max = 36.0
	_sparkles.scale_amount_min = 2.5
	_sparkles.scale_amount_max = 5.0
	_sparkles.z_index = -1
	_sparkles.emitting = false
	add_child(_sparkles)


func activate(p_type: String, p_pos: Vector2, p_scroll_speed: float, p_despawn_x: float) -> void:
	if _collect_tween != null and _collect_tween.is_valid():
		_collect_tween.kill()
	powerup_type = p_type if POWERUP_META.has(p_type) else "shield"
	position = p_pos
	_base_y = p_pos.y
	scroll_speed = p_scroll_speed
	despawn_x = p_despawn_x
	_time = randf_range(0.0, TAU)
	_collected = false
	is_active = true
	is_moving = true
	scale = Vector2(0.25, 0.25)
	rotation = 0.0
	modulate = Color.WHITE
	visible = true
	var pop_tw := create_tween()
	pop_tw.tween_property(self, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var meta: Dictionary = POWERUP_META[powerup_type]
	_accent = meta.get("color", Color.CYAN)
	var bg_col: Color = meta.get("bg_color", Color(0.1, 0.4, 0.6, 0.5))
	var icon_path := str(meta.get("icon", ""))

	if sprite != null and not icon_path.is_empty():
		if not _tex_cache.has(icon_path) and ResourceLoader.exists(icon_path):
			_tex_cache[icon_path] = load(icon_path)
		if _tex_cache.has(icon_path):
			sprite.texture = _tex_cache[icon_path]
		sprite.scale = Vector2(0.46, 0.46)
		sprite.rotation = 0.0

	if _inner_disc != null:
		_inner_disc.color = bg_col
	if _outer_ring != null:
		_outer_ring.default_color = _accent
	for dot in _orbit_dots:
		dot.color = Color(1.0, 1.0, 1.0, 0.92).lerp(_accent, 0.45)
	if _sparkles != null:
		_sparkles.color = _accent
		_sparkles.emitting = true

	set_deferred("monitoring", true)
	set_deferred("monitorable", true)


func deactivate() -> void:
	if _collect_tween != null and _collect_tween.is_valid():
		_collect_tween.kill()
	is_active = false
	is_moving = false
	_collected = false
	visible = false
	if _sparkles != null:
		_sparkles.emitting = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	position = Vector2(-9999.0, 0.0)


func step_movement(delta: float) -> bool:
	if not is_active:
		return false
	if _collected:
		return false
	_time += delta
	position.y = _base_y + sin(_time * 3.8) * 14.0
	var pulse := 1.0 + sin(_time * 6.0) * 0.10
	if sprite != null:
		sprite.scale = Vector2(0.46 * pulse, 0.46 * pulse)
		sprite.rotation = sin(_time * 3.0) * 0.10
	if _outer_ring != null:
		var r_pulse := 1.0 + sin(_time * 5.2) * 0.14
		_outer_ring.scale = Vector2(r_pulse, r_pulse)
		_outer_ring.rotation += delta * 1.8
	if _inner_disc != null:
		var d_pulse := 1.0 + cos(_time * 5.2) * 0.08
		_inner_disc.scale = Vector2(d_pulse, d_pulse)
	for i in range(_orbit_dots.size()):
		var ang := _time * 3.6 + (float(i) / float(_orbit_dots.size())) * TAU
		_orbit_dots[i].position = Vector2(cos(ang) * 42.0, sin(ang) * 42.0)
		_orbit_dots[i].rotation = ang

	if is_moving:
		position.x -= scroll_speed * delta
		return position.x < despawn_x
	return false


func _on_body_entered(body: Node2D) -> void:
	if not is_active or _collected:
		return
	if body is Bird and not (body as Bird).is_dead:
		_collected = true
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		collected.emit(powerup_type, global_position)
		_collect_tween = create_tween().set_parallel(true)
		_collect_tween.tween_property(self, "scale", Vector2(1.75, 1.75), 0.18).set_ease(Tween.EASE_OUT)
		_collect_tween.tween_property(self, "modulate:a", 0.0, 0.18)
		_collect_tween.chain().tween_callback(deactivate)
