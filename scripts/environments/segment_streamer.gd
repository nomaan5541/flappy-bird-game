class_name SegmentStreamer
extends Node2D
## Seamless, object-pooled infinite horizontal scenery segment streamer.
## Prevents visible seams via edge cross-fade overlap and prevents repetition via weighted history tracking.

const BLEND_SHADER := preload("res://scripts/environments/segment_blend.gdshader")

@export var pool_size: int = 7
@export var scroll_factor: float = 0.28
@export var edge_fade_uv: float = 0.09
@export var segment_scale: float = 1.05
@export var y_offset: float = -40.0
@export var recent_history_size: int = 2
@export var preload_margin_right: float = 560.0
@export var recycle_margin_left: float = 120.0

var _textures: Array[Texture2D] = []
var _weights: PackedFloat32Array = PackedFloat32Array()
var _y_offsets: PackedFloat32Array = PackedFloat32Array()
var _tint: Color = Color.WHITE
var _pool: Array[Sprite2D] = []
var _active: Array[Sprite2D] = []
var _active_tex_indices: Array[int] = []
var _recent_history: Array[int] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _material: ShaderMaterial
var _total_spawned: int = 0
var _viewport_left: float = -180.0
var _viewport_right: float = 900.0


func _ready() -> void:
	_ensure_material()
	_ensure_pool()


func _ensure_material() -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = BLEND_SHADER
		_material.set_shader_parameter("edge_fade_uv", edge_fade_uv)


func _ensure_pool() -> void:
	if not _pool.is_empty():
		return
	_ensure_material()
	for i in range(pool_size):
		var sp := Sprite2D.new()
		sp.name = "Segment_%d" % i
		sp.centered = false
		sp.visible = false
		sp.material = _material
		add_child(sp)
		_pool.append(sp)


func configure(
	textures: Array[Texture2D],
	weights: PackedFloat32Array,
	p_scroll_factor: float,
	p_scale: float,
	p_y_offset: float,
	p_tint: Color,
	p_history_size: int = 2,
	p_edge_fade_uv: float = 0.13,
	p_y_offsets: PackedFloat32Array = PackedFloat32Array()
) -> void:
	_textures = textures
	_weights = weights
	_y_offsets = p_y_offsets
	scroll_factor = p_scroll_factor
	segment_scale = p_scale
	y_offset = p_y_offset
	_tint = p_tint
	recent_history_size = maxi(0, p_history_size)
	edge_fade_uv = clampf(p_edge_fade_uv, 0.0, 0.22)
	_ensure_material()
	_material.set_shader_parameter("edge_fade_uv", edge_fade_uv)
	_ensure_pool()
	apply_tint(_tint)


func apply_tint(tint_color: Color) -> void:
	_tint = tint_color
	for sp in _pool:
		sp.modulate = _tint


func set_viewport_bounds(left_x: float, right_x: float) -> void:
	_viewport_left = left_x
	_viewport_right = right_x
	if not _active.is_empty() and not _textures.is_empty():
		var target_right: float = _viewport_right + preload_margin_right
		var safety: int = 0
		while _active.size() < _pool.size() and safety < pool_size:
			var last: Sprite2D = _active[_active.size() - 1]
			var next_x := _get_next_anchor_x(last)
			if next_x >= target_right:
				break
			if _spawn_next_at(next_x) == null:
				break
			safety += 1


func reset_stream(seed_value: int = -1) -> void:
	_ensure_pool()
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()

	for sp in _active:
		sp.visible = false
		_clear_segment_fx(sp)
	_active.clear()
	_active_tex_indices.clear()
	_recent_history.clear()
	_total_spawned = 0

	if _textures.is_empty():
		return

	# Fill from left margin well past right preload margin
	var cursor_x: float = _viewport_left - 80.0
	var target_right: float = _viewport_right + preload_margin_right
	var safety: int = 0
	while cursor_x < target_right and safety < pool_size:
		var spawned := _spawn_next_at(cursor_x)
		if spawned == null:
			break
		cursor_x = _get_next_anchor_x(spawned)
		safety += 1


func advance(base_speed: float, delta: float) -> void:
	if _active.is_empty() or _textures.is_empty():
		return

	var dx: float = base_speed * scroll_factor * delta

	# Move all active segments in exact world space & animate attached props (windmill, waterfall)
	for sp in _active:
		sp.position.x -= dx
		_animate_segment_fx(sp, delta)

	# Recycle segments strictly after they leave the left camera margin
	var left_cutoff: float = _viewport_left - recycle_margin_left
	while not _active.is_empty():
		var first: Sprite2D = _active[0]
		var w: float = _get_sprite_width(first)
		if first.position.x + w < left_cutoff:
			first.visible = false
			_clear_segment_fx(first)
			_active.remove_at(0)
			_active_tex_indices.remove_at(0)
		else:
			break

	# Stream upcoming segments ahead of camera before they become visible
	var target_right: float = _viewport_right + preload_margin_right
	var safety: int = 0
	while _active.size() < _pool.size() and safety < pool_size:
		var next_x: float = _viewport_left - 80.0
		if not _active.is_empty():
			var last: Sprite2D = _active[_active.size() - 1]
			next_x = _get_next_anchor_x(last)
		if next_x >= target_right:
			break
		if _spawn_next_at(next_x) == null:
			break
		safety += 1


func _spawn_next_at(world_x: float) -> Sprite2D:
	var sp := _acquire_free_sprite()
	if sp == null:
		return null

	var tex_idx := _pick_next_texture_index()
	var tex := _textures[tex_idx]
	var extra_y: float = (_y_offsets[tex_idx] * segment_scale) if tex_idx < _y_offsets.size() else 0.0
	sp.texture = tex
	sp.scale = Vector2(segment_scale, segment_scale)
	sp.position = Vector2(world_x, y_offset + extra_y)
	sp.modulate = _tint
	sp.flip_h = false
	sp.visible = true
	# Ensure deterministic z-ordering across overlapping edges
	sp.z_index = _total_spawned % 2

	_attach_segment_fx(sp, tex)

	_active.append(sp)
	_active_tex_indices.append(tex_idx)
	_record_history(tex_idx)
	_total_spawned += 1
	return sp


func _clear_segment_fx(sp: Sprite2D) -> void:
	for child in sp.get_children():
		child.queue_free()


func _attach_segment_fx(sp: Sprite2D, tex: Texture2D) -> void:
	_clear_segment_fx(sp)
	if tex == null:
		return
	var res_path := tex.resource_path
	if res_path.contains("windmill"):
		_build_windmill_blades(sp)
	elif res_path.contains("waterfall"):
		_build_waterfall_fx(sp)


func _build_windmill_blades(sp: Sprite2D) -> void:
	# Rotating 4-blade wooden windmill rotor aligned with the windmill hub in emerald_seg_windmill.png
	var rotor := Node2D.new()
	rotor.name = "WindmillRotor"
	rotor.position = Vector2(244.0, 558.0)
	rotor.use_parent_material = false
	for i in range(4):
		var blade_holder := Node2D.new()
		blade_holder.rotation = float(i) * (PI * 0.5) + 0.35
		var rim := Polygon2D.new()
		rim.polygon = PackedVector2Array([
			Vector2(-8, -12), Vector2(8, -12),
			Vector2(17, -96), Vector2(-17, -96),
		])
		rim.color = Color(0.70, 0.44, 0.18, 0.94)
		var sail := Polygon2D.new()
		sail.polygon = PackedVector2Array([
			Vector2(-5, -16), Vector2(5, -16),
			Vector2(13, -92), Vector2(-13, -92),
		])
		sail.color = Color(0.98, 0.87, 0.62, 0.96)
		var spar := Polygon2D.new()
		spar.polygon = PackedVector2Array([
			Vector2(-2.5, -4), Vector2(2.5, -4),
			Vector2(2.5, -95), Vector2(-2.5, -95),
		])
		spar.color = Color(0.62, 0.36, 0.14, 0.96)
		blade_holder.add_child(rim)
		blade_holder.add_child(sail)
		blade_holder.add_child(spar)
		rotor.add_child(blade_holder)
	var hub := Polygon2D.new()
	var pts := PackedVector2Array()
	for j in range(12):
		var a := float(j) / 12.0 * TAU
		pts.append(Vector2(cos(a) * 12.0, sin(a) * 12.0))
	hub.polygon = pts
	hub.color = Color(0.56, 0.32, 0.12, 1.0)
	rotor.add_child(hub)
	sp.add_child(rotor)


func _build_waterfall_fx(sp: Sprite2D) -> void:
	# Shimmering animated water streaks + gentle splash mist particles on emerald_seg_waterfall.png
	var fx_root := Node2D.new()
	fx_root.name = "WaterfallFX"
	fx_root.set_meta("wf_time", 0.0)

	var stream_positions := [Vector2(362.0, 665.0), Vector2(390.0, 690.0), Vector2(44.0, 760.0)]
	for i in range(stream_positions.size()):
		var streak := Polygon2D.new()
		streak.name = "WaterStreak_%d" % i
		streak.polygon = PackedVector2Array([
			Vector2(-5, 0), Vector2(5, 0),
			Vector2(8, 52), Vector2(-8, 52),
		])
		streak.color = Color(0.84, 0.98, 1.0, 0.48)
		streak.position = stream_positions[i]
		streak.set_meta("base_y", stream_positions[i].y)
		streak.set_meta("travel", 220.0 if i < 2 else 160.0)
		streak.set_meta("phase", float(i) * 0.37)
		fx_root.add_child(streak)

	# Splash mist at the base of the main waterfall
	var splash := CPUParticles2D.new()
	splash.name = "WaterfallSplash"
	splash.position = Vector2(382.0, 932.0)
	splash.amount = 14
	splash.lifetime = 0.85
	splash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	splash.emission_rect_extents = Vector2(36.0, 8.0)
	splash.direction = Vector2(0.0, -1.0)
	splash.spread = 68.0
	splash.gravity = Vector2(0.0, 140.0)
	splash.initial_velocity_min = 35.0
	splash.initial_velocity_max = 80.0
	splash.scale_amount_min = 5.0
	splash.scale_amount_max = 11.0
	splash.color = Color(0.88, 0.99, 1.0, 0.65)
	fx_root.add_child(splash)

	sp.add_child(fx_root)


func _animate_segment_fx(sp: Sprite2D, delta: float) -> void:
	var rotor := sp.get_node_or_null("WindmillRotor") as Node2D
	if rotor != null:
		rotor.rotation += 1.05 * delta

	var wf := sp.get_node_or_null("WaterfallFX") as Node2D
	if wf != null:
		var t: float = float(wf.get_meta("wf_time", 0.0)) + delta * 1.35
		wf.set_meta("wf_time", t)
		for child in wf.get_children():
			if child is Polygon2D and child.has_meta("base_y"):
				var base_y: float = float(child.get_meta("base_y"))
				var travel: float = float(child.get_meta("travel"))
				var phase: float = float(child.get_meta("phase"))
				var prog := fmod(t + phase, 1.0)
				child.position.y = base_y + prog * travel
				child.modulate.a = sin(prog * PI) * 0.62


func _acquire_free_sprite() -> Sprite2D:
	for sp in _pool:
		if not sp.visible:
			return sp
	return null


func _get_sprite_width(sp: Sprite2D) -> float:
	if sp != null and sp.texture != null:
		return sp.texture.get_size().x * sp.scale.x
	return 768.0 * segment_scale


func _get_next_anchor_x(prev_sp: Sprite2D) -> float:
	var w := _get_sprite_width(prev_sp)
	var overlap := w * edge_fade_uv * 1.35
	return prev_sp.position.x + w - overlap


func _pick_next_texture_index() -> int:
	var count := _textures.size()
	if count <= 1:
		return 0

	var max_hist := mini(recent_history_size, count - 1)
	var candidates: Array[int] = []
	var candidate_weights: Array[float] = []
	var total_weight: float = 0.0

	for i in range(count):
		var in_recent := false
		var check_count := mini(max_hist, _recent_history.size())
		for h in range(check_count):
			if _recent_history[_recent_history.size() - 1 - h] == i:
				in_recent = true
				break
		if not in_recent:
			var w: float = _weights[i] if i < _weights.size() and _weights[i] > 0.0 else 1.0
			candidates.append(i)
			candidate_weights.append(w)
			total_weight += w

	if candidates.is_empty():
		return _rng.randi_range(0, count - 1)

	var roll := _rng.randf() * total_weight
	var accum: float = 0.0
	for j in range(candidates.size()):
		accum += candidate_weights[j]
		if roll <= accum:
			return candidates[j]
	return candidates[candidates.size() - 1]


func _record_history(tex_idx: int) -> void:
	_recent_history.append(tex_idx)
	var cap := maxi(4, recent_history_size + 2)
	while _recent_history.size() > cap:
		_recent_history.remove_at(0)


func get_debug_stats() -> Dictionary:
	var min_x: float = INF
	var max_right_x: float = -INF
	var max_gap: float = 0.0
	for i in range(_active.size()):
		var sp := _active[i]
		var w := _get_sprite_width(sp)
		min_x = minf(min_x, sp.position.x)
		max_right_x = maxf(max_right_x, sp.position.x + w)
		if i > 0:
			var prev := _active[i - 1]
			var prev_right := prev.position.x + _get_sprite_width(prev)
			var gap := sp.position.x - prev_right
			if gap > max_gap:
				max_gap = gap
	return {
		"active_count": _active.size(),
		"pool_size": _pool.size(),
		"total_spawned": _total_spawned,
		"min_x": min_x,
		"max_right_x": max_right_x,
		"max_gap": max_gap,
		"active_indices": _active_tex_indices.duplicate(),
	}
