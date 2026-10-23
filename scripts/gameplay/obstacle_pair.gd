class_name ObstaclePair
extends Node2D
## A pair of friendly carved wooden Green Valley archway pillars with a fair vertical gap,
## object-pool lifecycle, stable collision geometry, and subtle decorative foliage sway.

signal scored(is_perfect: bool, is_near_miss: bool)
signal bird_hit

const PERFECT_MARGIN_Y := 44.0
const NEAR_MISS_EDGE_MARGIN_Y := 52.0

# Exact visual height of scaled pillar sprites so caps align precisely with the gap edges.
# wood_pillar_top.png is 122x508 -> scaled 1.15 => 140x584
# wood_pillar_bottom.png is 170x631 -> scaled 0.78 => 133x492
const TOP_VISUAL_HEIGHT := 584.0
const BOTTOM_VISUAL_HEIGHT := 492.0
const HALF_VISUAL_WIDTH := 85.0

const EMERGE_OFFSET_Y := 380.0
const EMERGE_DURATION := 0.44

var scroll_speed: float = 245.0
var gap_center_y: float = 540.0
var gap_height: float = 250.0
var is_moving: bool = false
var is_active: bool = false
var despawn_x: float = -320.0
var emerge_trigger_x: float = 760.0

var _has_scored: bool = false
var _sway_time: float = 0.0
var _sway_phase: float = 0.0
var _emerge_started: bool = false
var _emerge_elapsed: float = 0.0
var _emerge_done: bool = true
var _top_visual_base_y: Dictionary = {}
var _bot_visual_base_y: Dictionary = {}
var _top_vines: Array[Polygon2D] = []
var _bot_leaves: Array[Polygon2D] = []
var _leaf_particles: CPUParticles2D
var _ground_dust: CPUParticles2D
var _nightmare_mode: bool = false
var _nightmare_glow_lines: Array[Line2D] = []
var _world_style: String = "emerald_valley"
var _themed_top_root: Node2D
var _themed_bot_root: Node2D
var _swaying_decor: Array[Node2D] = []
var _pulsing_decor: Array[Node2D] = []

@onready var top_pillar: Area2D = $TopPillar
@onready var bottom_pillar: Area2D = $BottomPillar
@onready var score_zone: Area2D = $ScoreZone
@onready var score_shape: CollisionShape2D = $ScoreZone/CollisionShape2D


func _ready() -> void:
	top_pillar.body_entered.connect(_on_pillar_body_entered)
	bottom_pillar.body_entered.connect(_on_pillar_body_entered)
	score_zone.body_entered.connect(_on_score_zone_body_entered)
	_build_decorative_foliage()
	_themed_top_root = Node2D.new()
	_themed_top_root.name = "ThemedTopVisuals"
	_themed_top_root.visible = false
	top_pillar.add_child(_themed_top_root)
	_themed_bot_root = Node2D.new()
	_themed_bot_root.name = "ThemedBotVisuals"
	_themed_bot_root.visible = false
	bottom_pillar.add_child(_themed_bot_root)
	if EnvironmentManager != null and EnvironmentManager.get_current_world() != null:
		apply_world_theme(EnvironmentManager.get_current_world().obstacle_style)
	else:
		_cache_visual_base_positions()
	_apply_gap_layout()


func _cache_visual_base_positions() -> void:
	_top_visual_base_y.clear()
	for child in top_pillar.get_children():
		if child is Node2D and not (child is CollisionShape2D):
			_top_visual_base_y[child] = (child as Node2D).position.y
	_bot_visual_base_y.clear()
	for child in bottom_pillar.get_children():
		if child is Node2D and not (child is CollisionShape2D):
			_bot_visual_base_y[child] = (child as Node2D).position.y


func _set_visual_emerge_offset(top_dy: float, bot_dy: float) -> void:
	for node in _top_visual_base_y.keys():
		if is_instance_valid(node):
			(node as Node2D).position.y = float(_top_visual_base_y[node]) + top_dy
	for node in _bot_visual_base_y.keys():
		if is_instance_valid(node):
			(node as Node2D).position.y = float(_bot_visual_base_y[node]) + bot_dy


func _ease_out_back(t: float) -> float:
	var c1 := 1.15
	var c3 := c1 + 1.0
	var u := t - 1.0
	return 1.0 + c3 * u * u * u + c1 * u * u


func _build_decorative_foliage() -> void:
	# Subtle decorative hanging ivy sprigs on top pillar cap (strictly visual, zero collision change)
	var top_offsets := [Vector2(-46.0, TOP_VISUAL_HEIGHT * 0.5 - 12.0), Vector2(44.0, TOP_VISUAL_HEIGHT * 0.5 - 16.0)]
	for i in range(top_offsets.size()):
		var vine := Polygon2D.new()
		vine.name = "HangingVine_%d" % i
		vine.polygon = PackedVector2Array([
			Vector2(-4, 0), Vector2(4, 0),
			Vector2(7, 16), Vector2(0, 30), Vector2(-7, 16),
		])
		vine.color = Color(0.24, 0.72, 0.28, 0.92) if i == 0 else Color(0.32, 0.80, 0.34, 0.90)
		vine.position = top_offsets[i]
		top_pillar.add_child(vine)
		_top_vines.append(vine)

	# Subtle decorative moss leaf tufts on bottom pillar cap
	var bot_offsets := [Vector2(-48.0, -BOTTOM_VISUAL_HEIGHT * 0.5 + 14.0), Vector2(48.0, -BOTTOM_VISUAL_HEIGHT * 0.5 + 16.0)]
	for i in range(bot_offsets.size()):
		var leaf := Polygon2D.new()
		leaf.name = "MossLeaf_%d" % i
		leaf.polygon = PackedVector2Array([
			Vector2(-6, 0), Vector2(0, -18), Vector2(6, 0), Vector2(0, 6),
		])
		leaf.color = Color(0.34, 0.82, 0.32, 0.90)
		leaf.position = bot_offsets[i]
		bottom_pillar.add_child(leaf)
		_bot_leaves.append(leaf)

	# Nightmare Mode glowing energy edges along the top & bottom gap caps
	var top_glow := Line2D.new()
	top_glow.name = "NightmareTopGlow"
	top_glow.width = 6.0
	top_glow.default_color = Color(1.0, 0.26, 0.54, 0.92)
	top_glow.points = PackedVector2Array([
		Vector2(-66.0, TOP_VISUAL_HEIGHT * 0.5 - 4.0),
		Vector2(66.0, TOP_VISUAL_HEIGHT * 0.5 - 4.0),
	])
	top_glow.visible = false
	top_glow.z_index = 4
	top_pillar.add_child(top_glow)
	_nightmare_glow_lines.append(top_glow)

	var bot_glow := Line2D.new()
	bot_glow.name = "NightmareBottomGlow"
	bot_glow.width = 6.0
	bot_glow.default_color = Color(1.0, 0.26, 0.54, 0.92)
	bot_glow.points = PackedVector2Array([
		Vector2(-66.0, -BOTTOM_VISUAL_HEIGHT * 0.5 + 4.0),
		Vector2(66.0, -BOTTOM_VISUAL_HEIGHT * 0.5 + 4.0),
	])
	bot_glow.visible = false
	bot_glow.z_index = 4
	bottom_pillar.add_child(bot_glow)
	_nightmare_glow_lines.append(bot_glow)

	# Occasional tiny falling leaf particles near the gap
	_leaf_particles = CPUParticles2D.new()
	_leaf_particles.name = "PillarLeaves"
	_leaf_particles.amount = 3
	_leaf_particles.lifetime = 2.6
	_leaf_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_leaf_particles.emission_rect_extents = Vector2(52.0, 24.0)
	_leaf_particles.direction = Vector2(-0.6, 1.0)
	_leaf_particles.spread = 35.0
	_leaf_particles.gravity = Vector2(-15.0, 28.0)
	_leaf_particles.initial_velocity_min = 18.0
	_leaf_particles.initial_velocity_max = 42.0
	_leaf_particles.angular_velocity_min = -120.0
	_leaf_particles.angular_velocity_max = 120.0
	_leaf_particles.scale_amount_min = 3.0
	_leaf_particles.scale_amount_max = 5.5
	_leaf_particles.color = Color(0.42, 0.86, 0.36, 0.72)
	_leaf_particles.emitting = false
	add_child(_leaf_particles)

	# Ground dust/grass puff when the bottom pillar rises up from the ground
	_ground_dust = CPUParticles2D.new()
	_ground_dust.name = "GroundEmergeDust"
	_ground_dust.one_shot = true
	_ground_dust.explosiveness = 0.78
	_ground_dust.amount = 14
	_ground_dust.lifetime = 0.55
	_ground_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ground_dust.emission_rect_extents = Vector2(64.0, 10.0)
	_ground_dust.direction = Vector2(0.0, -1.0)
	_ground_dust.spread = 58.0
	_ground_dust.gravity = Vector2(0.0, 320.0)
	_ground_dust.initial_velocity_min = 85.0
	_ground_dust.initial_velocity_max = 185.0
	_ground_dust.scale_amount_min = 5.0
	_ground_dust.scale_amount_max = 10.5
	_ground_dust.color = Color(0.56, 0.84, 0.42, 0.86)
	_ground_dust.position = Vector2(0.0, 1118.0)
	_ground_dust.z_index = 6
	_ground_dust.emitting = false
	add_child(_ground_dust)


func apply_world_theme(world_style: String) -> void:
	_world_style = world_style
	if not is_node_ready():
		return
	_swaying_decor.clear()
	_pulsing_decor.clear()
	for ch in _themed_top_root.get_children():
		ch.queue_free()
	for ch in _themed_bot_root.get_children():
		ch.queue_free()

	var use_wood := (world_style == "emerald_valley" or world_style.is_empty())
	for n in [
		top_pillar.get_node_or_null("Sprite2D"),
		top_pillar.get_node_or_null("ShaftExtension"),
		bottom_pillar.get_node_or_null("Sprite2D"),
		bottom_pillar.get_node_or_null("ShaftExtension"),
	]:
		if n is CanvasItem:
			(n as CanvasItem).visible = use_wood
	for v in _top_vines:
		v.visible = use_wood
	for l in _bot_leaves:
		l.visible = use_wood
	_themed_top_root.visible = not use_wood
	_themed_bot_root.visible = not use_wood

	if not use_wood:
		_build_themed_pillar(_themed_top_root, true, world_style)
		_build_themed_pillar(_themed_bot_root, false, world_style)

	_apply_theme_particle_colors()
	_cache_visual_base_positions()


func _obs_rect(x: float, y: float, w: float, h: float, col: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([
		Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h),
	])
	p.color = col
	return p


func _obs_poly(pts: Array, col: Color, pos: Vector2 = Vector2.ZERO) -> Polygon2D:
	var p := Polygon2D.new()
	var arr := PackedVector2Array()
	arr.resize(pts.size())
	for i in range(pts.size()):
		arr[i] = pts[i]
	p.polygon = arr
	p.color = col
	p.position = pos
	return p


func _build_themed_pillar(root: Node2D, is_top: bool, style: String) -> void:
	# Exact visual bounds: top cap edge at +292 extending up to -900; bottom cap edge at -246 extending down to +900.
	var cap_y := TOP_VISUAL_HEIGHT * 0.5 if is_top else -BOTTOM_VISUAL_HEIGHT * 0.5
	var dir := -1.0 if is_top else 1.0 # Direction going away from the gap
	var shaft_start := cap_y + dir * 48.0
	var shaft_len := 1120.0
	var sy0 := minf(shaft_start, shaft_start + dir * shaft_len)
	var sh := shaft_len

	match style:
		"tropical_paradise":
			# Bamboo / Tiki Totem with lashed rope rings & swaying palm fronds
			root.add_child(_obs_rect(-54, sy0, 108, sh, Color(0.54, 0.72, 0.24)))
			root.add_child(_obs_rect(-54, sy0, 26, sh, Color(0.70, 0.88, 0.34)))
			root.add_child(_obs_rect(26, sy0, 28, sh, Color(0.36, 0.52, 0.16)))
			# Bamboo segment joints
			for k in range(1, 10):
				var jy := cap_y + dir * (48.0 + float(k) * 110.0)
				root.add_child(_obs_rect(-58, jy - 5, 116, 10, Color(0.76, 0.62, 0.30)))
				root.add_child(_obs_rect(-58, jy + 3, 116, 3, Color(0.40, 0.30, 0.12)))
			# Carved Tiki Totem cap
			var cy0 := cap_y - 54.0 if is_top else cap_y
			root.add_child(_obs_rect(-66, cy0, 132, 54, Color(0.58, 0.34, 0.16)))
			root.add_child(_obs_rect(-66, cy0, 24, 54, Color(0.74, 0.48, 0.24)))
			root.add_child(_obs_rect(42, cy0, 24, 54, Color(0.38, 0.20, 0.08)))
			# Glowing tiki eyes & tribal band
			var eye_y := cy0 + 26.0
			root.add_child(_obs_poly([Vector2(-34, eye_y - 7), Vector2(-12, eye_y - 3), Vector2(-24, eye_y + 7)], Color(0.24, 0.96, 0.92)))
			root.add_child(_obs_poly([Vector2(34, eye_y - 7), Vector2(12, eye_y - 3), Vector2(24, eye_y + 7)], Color(0.24, 0.96, 0.92)))
			root.add_child(_obs_rect(-68, cy0 + (0.0 if is_top else 46.0), 136, 8, Color(0.84, 0.66, 0.30)))
			# Swaying palm fronds at cap sides
			for side in [-1.0, 1.0]:
				var frond := _obs_poly([
					Vector2(0, -4), Vector2(side * 28, -14), Vector2(side * 46, 0), Vector2(side * 24, 10),
				], Color(0.18, 0.78, 0.28), Vector2(side * 54.0, cap_y + dir * 20.0))
				root.add_child(frond)
				_swaying_decor.append(frond)

		"frozen_kingdom":
			# Faceted Glacial Ice Pillar with snow-draped cap & icicle teeth
			root.add_child(_obs_rect(-54, sy0, 108, sh, Color(0.42, 0.78, 0.96)))
			root.add_child(_obs_rect(-54, sy0, 30, sh, Color(0.74, 0.94, 1.0)))
			root.add_child(_obs_rect(26, sy0, 28, sh, Color(0.24, 0.56, 0.80)))
			# Diagonal ice crystal facets
			for k in range(6):
				var fy := cap_y + dir * (95.0 + float(k) * 145.0)
				root.add_child(_obs_poly([
					Vector2(-46, fy - 18), Vector2(18, fy - 42), Vector2(44, fy + 10), Vector2(-18, fy + 34),
				], Color(0.86, 0.98, 1.0, 0.34)))
			# Snow & frosted crystal cap
			var cy0 := cap_y - 52.0 if is_top else cap_y
			root.add_child(_obs_rect(-66, cy0, 132, 52, Color(0.62, 0.88, 1.0)))
			root.add_child(_obs_rect(-66, cy0, 28, 52, Color(0.90, 0.98, 1.0)))
			root.add_child(_obs_rect(-68, cy0 + (0.0 if is_top else 0.0), 136, 14, Color(0.96, 0.99, 1.0)))
			# Crystalline icicle teeth flush along gap edge
			for ic in range(5):
				var ix := -48.0 + float(ic) * 24.0
				var tip_y := cap_y + (-10.0 if is_top else 10.0)
				root.add_child(_obs_poly([
					Vector2(ix - 11, cap_y + dir * 12.0), Vector2(ix + 11, cap_y + dir * 12.0), Vector2(ix, tip_y),
				], Color(0.84, 0.97, 1.0, 0.95)))

		"neon_cyber_city":
			# Sleek Gunmetal Cyber-Pylon with Neon Rails & Pulsing Laser Core
			root.add_child(_obs_rect(-54, sy0, 108, sh, Color(0.11, 0.12, 0.24)))
			root.add_child(_obs_rect(-54, sy0, 18, sh, Color(0.20, 0.22, 0.38)))
			root.add_child(_obs_rect(36, sy0, 18, sh, Color(0.06, 0.06, 0.14)))
			# Glowing cyan edge strips
			root.add_child(_obs_rect(-56, sy0, 6, sh, Color(0.16, 0.96, 1.0, 0.95)))
			root.add_child(_obs_rect(50, sy0, 6, sh, Color(1.0, 0.22, 0.78, 0.95)))
			# Pulsing central energy conduit
			var core := _obs_rect(-8, sy0, 16, sh, Color(0.20, 0.92, 1.0, 0.65))
			root.add_child(core)
			_pulsing_decor.append(core)
			# Cyber emitter cap
			var cy0 := cap_y - 52.0 if is_top else cap_y
			root.add_child(_obs_rect(-68, cy0, 136, 52, Color(0.14, 0.16, 0.30)))
			root.add_child(_obs_rect(-68, cy0 + (42.0 if is_top else 0.0), 136, 10, Color(0.18, 0.96, 1.0, 0.98)))
			var emitter := _obs_rect(-42, cy0 + (14.0 if is_top else 20.0), 84, 16, Color(1.0, 0.24, 0.78, 0.92))
			root.add_child(emitter)
			_pulsing_decor.append(emitter)

		"sunset_kingdom":
			# Ancient Sandstone Castle Tower with Gilded Battlements & Hanging Lantern
			root.add_child(_obs_rect(-54, sy0, 108, sh, Color(0.56, 0.28, 0.26)))
			root.add_child(_obs_rect(-54, sy0, 26, sh, Color(0.84, 0.46, 0.30)))
			root.add_child(_obs_rect(26, sy0, 28, sh, Color(0.34, 0.16, 0.20)))
			# Stone brick bands
			for k in range(1, 9):
				var by := cap_y + dir * (60.0 + float(k) * 120.0)
				root.add_child(_obs_rect(-54, by, 108, 4, Color(0.30, 0.13, 0.18, 0.65)))
			# Gilded castle battlement cap
			var cy0 := cap_y - 56.0 if is_top else cap_y
			root.add_child(_obs_rect(-66, cy0, 132, 56, Color(0.68, 0.34, 0.26)))
			root.add_child(_obs_rect(-68, cy0 + (46.0 if is_top else 0.0), 136, 10, Color(1.0, 0.76, 0.28)))
			# Glowing warm arched window in tower
			var win := _obs_rect(-16, cy0 + 14.0, 32, 26, Color(1.0, 0.84, 0.34, 0.95))
			root.add_child(win)
			_pulsing_decor.append(win)
			# Small swaying golden lantern on cap side
			var lan := _obs_poly([
				Vector2(-7, 0), Vector2(7, 0), Vector2(9, 14), Vector2(0, 20), Vector2(-9, 14),
			], Color(1.0, 0.86, 0.36, 0.96), Vector2(54.0, cap_y + dir * 24.0))
			root.add_child(lan)
			_swaying_decor.append(lan)

		"space_galaxy":
			# Space-Station Girder & Asteroid Cap with Plasma Conduits
			root.add_child(_obs_rect(-52, sy0, 104, sh, Color(0.24, 0.26, 0.42)))
			root.add_child(_obs_rect(-52, sy0, 22, sh, Color(0.38, 0.42, 0.62)))
			root.add_child(_obs_rect(30, sy0, 22, sh, Color(0.14, 0.14, 0.26)))
			# Glowing violet-cyan plasma conduits
			var plasma := _obs_rect(-12, sy0, 24, sh, Color(0.58, 0.38, 1.0, 0.72))
			root.add_child(plasma)
			_pulsing_decor.append(plasma)
			# Station cross-trusses
			for k in range(1, 9):
				var ty := cap_y + dir * (65.0 + float(k) * 115.0)
				root.add_child(_obs_rect(-56, ty, 112, 10, Color(0.32, 0.36, 0.54)))
			# Craggy Asteroid / Docking Cap
			var cy0 := cap_y - 54.0 if is_top else cap_y
			root.add_child(_obs_poly([
				Vector2(-68, cy0 + 12), Vector2(-56, cy0), Vector2(56, cy0), Vector2(68, cy0 + 12),
				Vector2(66, cy0 + 44), Vector2(52, cy0 + 54), Vector2(-52, cy0 + 54), Vector2(-66, cy0 + 44),
			], Color(0.28, 0.24, 0.44)))
			root.add_child(_obs_rect(-46, cy0 + (42.0 if is_top else 4.0), 92, 8, Color(0.26, 0.94, 1.0, 0.92)))
			var beacon := _obs_rect(-10, cy0 + 20.0, 20, 12, Color(0.92, 0.42, 1.0, 0.95))
			root.add_child(beacon)
			_pulsing_decor.append(beacon)


func _apply_theme_particle_colors() -> void:
	if _nightmare_mode:
		if _leaf_particles != null:
			_leaf_particles.color = Color(0.95, 0.28, 0.58, 0.78)
		if _ground_dust != null:
			_ground_dust.color = Color(0.74, 0.36, 0.86, 0.86)
		return
	var gap_col := Color(0.42, 0.86, 0.36, 0.72)
	var dust_col := Color(0.56, 0.84, 0.42, 0.86)
	match _world_style:
		"tropical_paradise":
			gap_col = Color(0.24, 0.88, 0.42, 0.78)
			dust_col = Color(0.98, 0.84, 0.46, 0.86)
		"frozen_kingdom":
			gap_col = Color(0.88, 0.98, 1.0, 0.82)
			dust_col = Color(0.84, 0.95, 1.0, 0.88)
		"neon_cyber_city":
			gap_col = Color(0.18, 0.96, 1.0, 0.86)
			dust_col = Color(1.0, 0.24, 0.78, 0.86)
		"sunset_kingdom":
			gap_col = Color(1.0, 0.80, 0.30, 0.84)
			dust_col = Color(0.96, 0.54, 0.24, 0.86)
		"space_galaxy":
			gap_col = Color(0.76, 0.58, 1.0, 0.84)
			dust_col = Color(0.32, 0.88, 1.0, 0.86)
	if _leaf_particles != null:
		_leaf_particles.color = gap_col
	if _ground_dust != null:
		_ground_dust.color = dust_col


func set_nightmare_style(enabled: bool) -> void:
	_nightmare_mode = enabled
	var pillar_tint := Color(0.62, 0.50, 0.76, 1.0) if enabled else Color.WHITE
	if top_pillar != null:
		top_pillar.modulate = pillar_tint
	if bottom_pillar != null:
		bottom_pillar.modulate = pillar_tint
	for gl in _nightmare_glow_lines:
		gl.visible = enabled
	_apply_theme_particle_colors()


func activate(p_x: float, p_gap_center_y: float, p_gap_height: float, p_scroll_speed: float, p_despawn_x: float, p_emerge_trigger_x: float = 760.0) -> void:
	position = Vector2(p_x, 0.0)
	gap_center_y = p_gap_center_y
	gap_height = p_gap_height
	scroll_speed = p_scroll_speed
	despawn_x = p_despawn_x
	emerge_trigger_x = p_emerge_trigger_x
	_has_scored = false
	_sway_phase = randf_range(0.0, TAU)
	is_active = true
	is_moving = true
	visible = true
	_set_monitoring_enabled(true)
	if is_node_ready():
		_apply_gap_layout()
		if _top_visual_base_y.is_empty() or _bot_visual_base_y.is_empty():
			_cache_visual_base_positions()
		# Prepare smooth emergence from ground (bottom) & sky edge (top) as pillar enters viewport
		_emerge_started = false
		_emerge_elapsed = 0.0
		_emerge_done = false
		_set_visual_emerge_offset(-EMERGE_OFFSET_Y, EMERGE_OFFSET_Y)
		if _leaf_particles != null:
			_leaf_particles.position = Vector2(0.0, gap_center_y - gap_height * 0.5)
			_leaf_particles.emitting = false
		if _ground_dust != null:
			_ground_dust.emitting = false


func deactivate() -> void:
	is_active = false
	is_moving = false
	visible = false
	_has_scored = false
	_emerge_started = false
	_emerge_done = true
	_set_visual_emerge_offset(0.0, 0.0)
	_set_monitoring_enabled(false)
	if _leaf_particles != null:
		_leaf_particles.emitting = false
	if _ground_dust != null:
		_ground_dust.emitting = false
	# Park safely far off-screen when pooled
	position = Vector2(-9999.0, 0.0)


func configure(p_gap_center_y: float, p_gap_height: float, p_scroll_speed: float) -> void:
	gap_center_y = p_gap_center_y
	gap_height = p_gap_height
	scroll_speed = p_scroll_speed
	if is_node_ready():
		_apply_gap_layout()


func _set_monitoring_enabled(enabled: bool) -> void:
	if top_pillar != null:
		top_pillar.set_deferred("monitoring", enabled)
		top_pillar.set_deferred("monitorable", enabled)
	if bottom_pillar != null:
		bottom_pillar.set_deferred("monitoring", enabled)
		bottom_pillar.set_deferred("monitorable", enabled)
	if score_zone != null:
		score_zone.set_deferred("monitoring", enabled)
		score_zone.set_deferred("monitorable", enabled)


func _apply_gap_layout() -> void:
	var half_gap := gap_height * 0.5
	# Top pillar's bottom edge (with ivy cap) sits at gap_center_y - half_gap
	top_pillar.position.y = gap_center_y - half_gap - TOP_VISUAL_HEIGHT * 0.5
	# Bottom pillar's top edge (with moss cap) sits at gap_center_y + half_gap
	bottom_pillar.position.y = gap_center_y + half_gap + BOTTOM_VISUAL_HEIGHT * 0.5
	# Center score gate inside the gap
	score_zone.position.y = gap_center_y
	if score_shape.shape is RectangleShape2D:
		var rect := (score_shape.shape as RectangleShape2D).duplicate() as RectangleShape2D
		rect.size = Vector2(26.0, gap_height + 40.0)
		score_shape.shape = rect


func step_movement(delta: float) -> bool:
	## Advances the obstacle horizontally using delta time and drives smooth pillar emergence.
	## Returns true if the obstacle has completely exited past despawn_x and should be recycled.
	if not is_active:
		return false
	_sway_time += delta
	for i in range(_top_vines.size()):
		_top_vines[i].rotation = sin(_sway_time * 3.1 + _sway_phase + float(i) * 1.3) * 0.22
	for i in range(_bot_leaves.size()):
		_bot_leaves[i].rotation = sin(_sway_time * 2.8 + _sway_phase + float(i) * 1.7) * 0.18
	for i in range(_swaying_decor.size()):
		if is_instance_valid(_swaying_decor[i]):
			_swaying_decor[i].rotation = sin(_sway_time * 3.0 + _sway_phase + float(i) * 1.4) * 0.16
	for i in range(_pulsing_decor.size()):
		if is_instance_valid(_pulsing_decor[i]):
			_pulsing_decor[i].modulate.a = 0.68 + 0.32 * sin(_sway_time * 5.2 + _sway_phase + float(i) * 1.1)
	if _nightmare_mode:
		var glow_pulse := 0.72 + 0.28 * sin(_sway_time * 7.5 + _sway_phase)
		for gl in _nightmare_glow_lines:
			gl.default_color = Color(1.0, 0.24, 0.54, glow_pulse)

	if not is_moving:
		return false
	position.x -= scroll_speed * delta

	# Trigger smooth rise-from-ground & extend-from-top animation as pillar enters right edge
	if not _emerge_done:
		if not _emerge_started and position.x <= emerge_trigger_x:
			_emerge_started = true
			_emerge_elapsed = 0.0
			if _ground_dust != null:
				_ground_dust.restart()
				_ground_dust.emitting = true
		if _emerge_started:
			_emerge_elapsed += delta
			var t := clampf(_emerge_elapsed / EMERGE_DURATION, 0.0, 1.0)
			var eased := _ease_out_back(t)
			var rem := 1.0 - eased
			_set_visual_emerge_offset(-EMERGE_OFFSET_Y * rem, EMERGE_OFFSET_Y * rem)
			if t >= 1.0:
				_emerge_done = true
				_set_visual_emerge_offset(0.0, 0.0)
				if _leaf_particles != null:
					_leaf_particles.emitting = true

	return (position.x + HALF_VISUAL_WIDTH) < despawn_x


func is_point_in_pillar(world_pt: Vector2, margin: float = 34.0) -> bool:
	if not is_active:
		return false
	var dx := absf(world_pt.x - global_position.x)
	if dx > (HALF_VISUAL_WIDTH * 0.72 + margin):
		return false
	var half_gap := gap_height * 0.5
	var gap_top := gap_center_y - half_gap + margin
	var gap_bottom := gap_center_y + half_gap - margin
	return world_pt.y < gap_top or world_pt.y > gap_bottom


func _on_pillar_body_entered(body: Node2D) -> void:
	if not is_active:
		return
	if body is Bird:
		bird_hit.emit()


func _on_score_zone_body_entered(body: Node2D) -> void:
	if not is_active or _has_scored:
		return
	if body is Bird:
		var bird := body as Bird
		if bird.is_dead:
			return
		_has_scored = true
		var dist_from_center := absf(bird.position.y - gap_center_y)
		var is_perfect := dist_from_center <= PERFECT_MARGIN_Y
		var half_gap := gap_height * 0.5
		var is_near_miss := (not is_perfect) and (dist_from_center >= maxf(PERFECT_MARGIN_Y + 12.0, half_gap - NEAR_MISS_EDGE_MARGIN_Y))
		scored.emit(is_perfect, is_near_miss)
