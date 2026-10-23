class_name CoinPickup
extends Area2D
## Object-pooled collectible golden feather coin that floats smoothly inside obstacle gaps
## and responds smoothly to Starling's Coin Magnet without teleporting or double-crediting.

signal collected(world_pos: Vector2, was_magnetized: bool)

var scroll_speed: float = 245.0
var is_moving: bool = false
var is_active: bool = false
var despawn_x: float = -320.0
var was_magnetized: bool = false

var _base_y: float = 0.0
var _time: float = 0.0
var _collected: bool = false
var _collect_tween: Tween

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	_base_y = position.y
	body_entered.connect(_on_body_entered)


func activate(p_pos: Vector2, p_scroll_speed: float, p_despawn_x: float) -> void:
	if _collect_tween != null and _collect_tween.is_valid():
		_collect_tween.kill()
	position = p_pos
	_base_y = p_pos.y
	scroll_speed = p_scroll_speed
	despawn_x = p_despawn_x
	_time = randf_range(0.0, TAU)
	_collected = false
	was_magnetized = false
	is_active = true
	is_moving = true
	scale = Vector2(0.25, 0.25)
	rotation = 0.0
	modulate = Color.WHITE
	visible = true
	var pop_tw := create_tween()
	pop_tw.tween_property(self, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)


func deactivate() -> void:
	if _collect_tween != null and _collect_tween.is_valid():
		_collect_tween.kill()
	is_active = false
	is_moving = false
	_collected = false
	was_magnetized = false
	visible = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	position = Vector2(-9999.0, 0.0)


func configure(p_scroll_speed: float) -> void:
	scroll_speed = p_scroll_speed


func step_movement(delta: float) -> bool:
	## Advances coin animation and horizontal scroll.
	## Returns true when completely off-screen left and ready to be recycled.
	if not is_active:
		return false
	if _collected:
		return false
	_time += delta
	if not was_magnetized:
		position.y = _base_y + sin(_time * 4.4) * 11.0
	if sprite != null:
		var base_s := 0.18 + sin(_time * 5.5) * 0.012
		# Lively 3D-style coin spin shimmer
		var spin_x := 0.55 + 0.45 * absf(cos(_time * 4.6))
		sprite.scale = Vector2(base_s * spin_x, base_s)
		sprite.rotation = sin(_time * 2.8) * 0.08
	if is_moving:
		position.x -= scroll_speed * delta
		return position.x < despawn_x
	return false


func attract_toward(target_pos: Vector2, pull_speed: float, delta: float) -> void:
	if not is_active or _collected:
		return
	was_magnetized = true
	var dir := target_pos - position
	var dist := dir.length()
	if dist > 4.0:
		# Smooth magnetic acceleration as the coin draws closer (never teleports)
		var speed_boost := lerpf(1.35, 0.85, clampf(dist / 220.0, 0.0, 1.0))
		var step := dir.normalized() * minf(dist, pull_speed * speed_boost * delta)
		position += step
		_base_y = position.y
		rotation += delta * 9.5


func _on_body_entered(body: Node2D) -> void:
	if not is_active or _collected:
		return
	if body is Bird and not (body as Bird).is_dead:
		_collected = true
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		collected.emit(global_position, was_magnetized)
		_collect_tween = create_tween()
		_collect_tween.set_parallel(true)
		_collect_tween.tween_property(self, "scale", Vector2(1.55, 1.55), 0.14).set_ease(Tween.EASE_OUT)
		_collect_tween.tween_property(self, "modulate:a", 0.0, 0.14)
		_collect_tween.chain().tween_callback(deactivate)
