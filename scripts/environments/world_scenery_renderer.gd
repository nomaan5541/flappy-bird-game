class_name WorldSceneryRenderer
extends Node2D
## Renders genuinely distinct, multi-layer stylized cartoon parallax scenery and
## dynamic world events for all 6 Skyward realms without reusing tinted templates.
## Strictly decorative: zero collisions and balanced contrast so obstacles stay 100% readable.

const TILE_W := 900.0
const TILE_COUNT := 4

var _world_id: String = "emerald_valley"
var _time: float = 0.0
var _viewport_left: float = -220.0
var _viewport_right: float = 940.0
var _rng := RandomNumberGenerator.new()

var _sky_accent_layer: Node2D
var _far_layer: Node2D
var _mid_layer: Node2D
var _event_layer: Node2D
var _ground_layer: Node2D

var _far_tiles: Array[Node2D] = []
var _mid_tiles: Array[Node2D] = []
var _ground_tiles: Array[Node2D] = []
var _far_scroll_factor: float = 0.07
var _mid_scroll_factor: float = 0.24
var _ground_scroll_factor: float = 1.0

# Animated props references
var _aurora_bands: Array[Polygon2D] = []
var _swaying_palms: Array[Node2D] = []
var _bobbing_ships: Array[Node2D] = []
var _ocean_waves: Array[Polygon2D] = []
var _blinking_nodes: Array[Node2D] = []
var _floating_islands: Array[Node2D] = []
var _rotating_nodes: Array[Node2D] = []
var _searchlights: Array[Polygon2D] = []
var _butterflies: Array[Node2D] = []

# Dynamic world event state
var _event_timer: float = 3.5
var _active_event_nodes: Array[Dictionary] = []
var _snow_flurry_particles: CPUParticles2D


func _ready() -> void:
	_sky_accent_layer = _make_layer("SkyAccentLayer", -37)
	_far_layer = _make_layer("ProceduralFarLayer", -30)
	_mid_layer = _make_layer("ProceduralMidLayer", -18)
	_event_layer = _make_layer("DynamicEventLayer", -12)
	_ground_layer = _make_layer("ProceduralGroundLayer", 20)


func _make_layer(layer_name: String, z_val: int) -> Node2D:
	var n := Node2D.new()
	n.name = layer_name
	n.z_index = z_val
	add_child(n)
	return n


func set_viewport_bounds(left_x: float, right_x: float) -> void:
	_viewport_left = left_x
	_viewport_right = right_x


func configure_world(world_id: String, seed_value: int = -1) -> void:
	_world_id = world_id
	_time = 0.0
	if seed_value >= 0:
		_rng.seed = seed_value + hash(world_id)
	else:
		_rng.seed = hash(world_id) + 104729

	_clear_all()
	_event_timer = 3.2

	match world_id:
		"emerald_valley":
			_build_emerald_extras()
		"tropical_paradise":
			_build_tropical_paradise()
		"frozen_kingdom":
			_build_frozen_kingdom()
		"neon_cyber_city":
			_build_neon_cyber_city()
		"sunset_kingdom":
			_build_sunset_kingdom()
		"space_galaxy":
			_build_space_galaxy()
		_:
			pass


func reset_scenery(seed_value: int = -1) -> void:
	configure_world(_world_id, seed_value)


func _clear_all() -> void:
	for layer in [_sky_accent_layer, _far_layer, _mid_layer, _event_layer, _ground_layer]:
		if layer == null:
			continue
		for child in layer.get_children():
			child.queue_free()
	_far_tiles.clear()
	_mid_tiles.clear()
	_ground_tiles.clear()
	_aurora_bands.clear()
	_swaying_palms.clear()
	_bobbing_ships.clear()
	_ocean_waves.clear()
	_blinking_nodes.clear()
	_floating_islands.clear()
	_rotating_nodes.clear()
	_searchlights.clear()
	_butterflies.clear()
	_active_event_nodes.clear()
	_snow_flurry_particles = null


func advance(base_speed: float, delta: float) -> void:
	_time += delta
	_scroll_tile_row(_far_tiles, base_speed * _far_scroll_factor * delta)
	_scroll_tile_row(_mid_tiles, base_speed * _mid_scroll_factor * delta)
	_scroll_tile_row(_ground_tiles, base_speed * _ground_scroll_factor * delta)
	_animate_props(base_speed, delta)
	_update_dynamic_events(base_speed, delta)


func _scroll_tile_row(tiles: Array[Node2D], dx: float) -> void:
	if tiles.is_empty():
		return
	var max_x := -INF
	for t in tiles:
		t.position.x -= dx
		max_x = maxf(max_x, t.position.x)
	for t in tiles:
		if t.position.x + TILE_W < _viewport_left - 180.0:
			t.position.x = max_x + TILE_W
			max_x = t.position.x


func _animate_props(base_speed: float, delta: float) -> void:
	# Aurora borealis undulating waves
	for i in range(_aurora_bands.size()):
		var band := _aurora_bands[i]
		if not is_instance_valid(band):
			continue
		var phase := float(i) * 1.9
		band.position.y = float(band.get_meta("base_y", 200.0)) + sin(_time * 0.65 + phase) * 18.0
		band.modulate.a = 0.24 + 0.14 * sin(_time * 0.95 + phase * 1.3)

	# Swaying palm crowns
	for i in range(_swaying_palms.size()):
		var crown := _swaying_palms[i]
		if is_instance_valid(crown):
			crown.rotation = sin(_time * 2.1 + float(i) * 1.35) * 0.085

	# Bobbing pirate ships
	for i in range(_bobbing_ships.size()):
		var ship := _bobbing_ships[i]
		if is_instance_valid(ship):
			var by := float(ship.get_meta("base_y", 720.0))
			ship.position.y = by + sin(_time * 1.8 + float(i) * 2.0) * 5.0
			ship.rotation = sin(_time * 1.4 + float(i) * 1.6) * 0.04

	# Rolling ocean wave crests
	for i in range(_ocean_waves.size()):
		var wave := _ocean_waves[i]
		if is_instance_valid(wave):
			var by := float(wave.get_meta("base_y", 860.0))
			wave.position.y = by + sin(_time * 2.4 + float(i) * 0.9) * 6.0

	# Blinking cyber beacons / holo signs / docking lights
	for i in range(_blinking_nodes.size()):
		var n := _blinking_nodes[i]
		if is_instance_valid(n):
			var spd := float(n.get_meta("blink_speed", 3.0))
			var ph := float(n.get_meta("blink_phase", float(i)))
			n.modulate.a = 0.42 + 0.58 * (0.5 + 0.5 * sin(_time * spd + ph))

	# Floating islands gentle bob
	for i in range(_floating_islands.size()):
		var isl := _floating_islands[i]
		if is_instance_valid(isl):
			var by := float(isl.get_meta("base_y", 360.0))
			isl.position.y = by + sin(_time * 1.05 + float(i) * 1.7) * 9.0

	# Rotating space station rings / asteroids
	for i in range(_rotating_nodes.size()):
		var rn := _rotating_nodes[i]
		if is_instance_valid(rn):
			var rspd := float(rn.get_meta("rot_speed", 0.25))
			rn.rotation += rspd * delta

	# Cyber searchlight sweep
	for i in range(_searchlights.size()):
		var sl := _searchlights[i]
		if is_instance_valid(sl):
			var base_rot := float(sl.get_meta("base_rot", 0.0))
			sl.rotation = base_rot + sin(_time * 0.65 + float(i) * 2.1) * 0.26

	# Emerald Valley fluttering butterflies
	for i in range(_butterflies.size()):
		var bf := _butterflies[i]
		if is_instance_valid(bf):
			var spd := float(bf.get_meta("spd", 46.0)) + base_speed * 0.14
			var ph := float(bf.get_meta("phase", 0.0))
			var by := float(bf.get_meta("base_y", 820.0))
			bf.position.x -= spd * delta
			bf.position.y = by + sin(_time * 3.4 + ph) * 26.0
			bf.scale.y = 0.45 + 0.55 * absf(sin(_time * 11.0 + ph))
			if bf.position.x < _viewport_left - 60.0:
				bf.position.x = _viewport_right + _rng.randf_range(60.0, 280.0)
				bf.set_meta("base_y", _rng.randf_range(640.0, 960.0))


# ==============================================================================
# HELPER GEOMETRY BUILDERS
# ==============================================================================
func _poly(pts: Array, col: Color, pos: Vector2 = Vector2.ZERO) -> Polygon2D:
	var p := Polygon2D.new()
	var packed := PackedVector2Array()
	packed.resize(pts.size())
	for i in range(pts.size()):
		packed[i] = pts[i]
	p.polygon = packed
	p.color = col
	p.position = pos
	return p


func _rect_poly(w: float, h: float, col: Color, pos: Vector2 = Vector2.ZERO) -> Polygon2D:
	return _poly([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)], col, pos)


func _circle_poly(radius: float, col: Color, segments: int = 20, pos: Vector2 = Vector2.ZERO, y_scale: float = 1.0) -> Polygon2D:
	var pts := PackedVector2Array()
	pts.resize(segments)
	for i in range(segments):
		var a := (float(i) / float(segments)) * TAU
		pts[i] = Vector2(cos(a) * radius, sin(a) * radius * y_scale)
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = col
	p.position = pos
	return p


func _make_radial_glow(radius: float, col: Color, pos: Vector2) -> Sprite2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	grad.colors = PackedColorArray([col, Color(col.r, col.g, col.b, col.a * 0.35), Color(col.r, col.g, col.b, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.position = pos
	var s := (radius * 2.0) / 128.0
	sp.scale = Vector2(s, s)
	return sp


# ==============================================================================
# WORLD 1: EMERALD VALLEY EXTRAS (Keeps PNG art, adds butterflies + bird flock)
# ==============================================================================
func _build_emerald_extras() -> void:
	var colors := [
		Color(1.0, 0.86, 0.24, 0.88),
		Color(1.0, 0.56, 0.34, 0.86),
		Color(0.54, 0.90, 1.0, 0.86),
		Color(1.0, 0.96, 0.72, 0.86),
	]
	for i in range(4):
		var bf := Node2D.new()
		bf.name = "Butterfly_%d" % i
		var c: Color = colors[i % colors.size()]
		bf.add_child(_poly([Vector2(-9, -6), Vector2(-1, -1), Vector2(-8, 5)], c))
		bf.add_child(_poly([Vector2(9, -6), Vector2(1, -1), Vector2(8, 5)], c))
		bf.position = Vector2(_rng.randf_range(-120.0, 880.0), _rng.randf_range(680.0, 960.0))
		bf.set_meta("base_y", bf.position.y)
		bf.set_meta("spd", _rng.randf_range(34.0, 62.0))
		bf.set_meta("phase", _rng.randf_range(0.0, TAU))
		_event_layer.add_child(bf)
		_butterflies.append(bf)


# ==============================================================================
# WORLD 2: TROPICAL PARADISE
# ==============================================================================
func _build_tropical_paradise() -> void:
	_far_scroll_factor = 0.06
	_mid_scroll_factor = 0.24
	_ground_scroll_factor = 1.0

	# Sky accent: warm tropical sunbeams
	for i in range(3):
		var ray := _poly([
			Vector2(-26, 0), Vector2(26, 0),
			Vector2(150, 740), Vector2(-150, 740),
		], Color(1.0, 0.96, 0.70, 0.09), Vector2(560.0, 185.0))
		ray.rotation = -0.55 + float(i) * 0.42
		_sky_accent_layer.add_child(ray)

	var start_x := _viewport_left - 240.0

	# Far layer: deep-blue ocean horizon, volcanic islands, bobbing pirate ship
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 0.0)
		_far_layer.add_child(tile)
		_far_tiles.append(tile)

		# Deep tropical ocean band
		tile.add_child(_rect_poly(TILE_W + 4.0, 420.0, Color(0.03, 0.44, 0.78, 1.0), Vector2(-2.0, 760.0)))
		tile.add_child(_rect_poly(TILE_W + 4.0, 16.0, Color(0.46, 0.92, 0.98, 0.45), Vector2(-2.0, 760.0)))

		# Distant volcanic island silhouette
		tile.add_child(_poly([
			Vector2(40, 768), Vector2(145, 618), Vector2(182, 578), Vector2(215, 578),
			Vector2(262, 624), Vector2(365, 768),
		], Color(0.14, 0.48, 0.62, 0.88)))
		# Sunlit slope highlight
		tile.add_child(_poly([
			Vector2(182, 578), Vector2(215, 578), Vector2(262, 624), Vector2(315, 768), Vector2(205, 768),
		], Color(0.24, 0.62, 0.72, 0.72)))
		# Soft volcanic steam wisp
		tile.add_child(_circle_poly(22.0, Color(1.0, 0.98, 0.94, 0.36), 14, Vector2(198, 550), 0.65))
		tile.add_child(_circle_poly(30.0, Color(1.0, 0.98, 0.94, 0.24), 14, Vector2(224, 522), 0.60))

		# Distant low emerald atoll
		tile.add_child(_poly([
			Vector2(620, 768), Vector2(690, 706), Vector2(790, 698), Vector2(860, 768),
		], Color(0.12, 0.56, 0.58, 0.82)))

		# Pirate ship silhouette on alternating tiles
		if t_idx % 2 == 0:
			var ship := Node2D.new()
			ship.position = Vector2(510.0, 756.0)
			ship.set_meta("base_y", 756.0)
			# Hull
			ship.add_child(_poly([
				Vector2(-48, -6), Vector2(54, -6), Vector2(38, 14), Vector2(-36, 14),
			], Color(0.24, 0.14, 0.10, 0.92)))
			# Mast & sails
			ship.add_child(_rect_poly(5.0, 72.0, Color(0.24, 0.14, 0.10, 0.92), Vector2(-4, -76)))
			ship.add_child(_rect_poly(4.0, 52.0, Color(0.24, 0.14, 0.10, 0.92), Vector2(22, -56)))
			ship.add_child(_poly([
				Vector2(-2, -68), Vector2(26, -54), Vector2(18, -22), Vector2(-2, -24),
			], Color(0.98, 0.93, 0.82, 0.90)))
			ship.add_child(_poly([
				Vector2(24, -50), Vector2(44, -38), Vector2(38, -16), Vector2(24, -18),
			], Color(0.96, 0.90, 0.78, 0.86)))
			# Small flag
			ship.add_child(_poly([Vector2(-4, -76), Vector2(-22, -71), Vector2(-4, -65)], Color(0.92, 0.24, 0.22, 0.92)))
			tile.add_child(ship)
			_bobbing_ships.append(ship)

	# Midground layer: turquoise lagoon waves, sandy islands, swaying palm trees
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 0.0)
		_mid_layer.add_child(tile)
		_mid_tiles.append(tile)

		# Turquoise animated wave strip
		var wave_pts := []
		for w_i in range(19):
			var wx := float(w_i) * (TILE_W / 18.0)
			var wy := 845.0 + sin(float(w_i) * 1.1) * 12.0
			wave_pts.append(Vector2(wx, wy))
		wave_pts.append(Vector2(TILE_W + 4.0, 1140.0))
		wave_pts.append(Vector2(-4.0, 1140.0))
		var wave := _poly(wave_pts, Color(0.06, 0.68, 0.84, 0.96))
		wave.set_meta("base_y", 0.0)
		tile.add_child(wave)
		_ocean_waves.append(wave)

		# Sunlit turquoise shimmer streaks on water
		for s_i in range(5):
			tile.add_child(_rect_poly(
				_rng.randf_range(50.0, 110.0), 6.0,
				Color(0.62, 0.98, 1.0, 0.42),
				Vector2(60.0 + float(s_i) * 170.0, 882.0 + float(s_i % 2) * 32.0)
			))

		# Sandy tropical island #1
		tile.add_child(_poly([
			Vector2(60, 1080), Vector2(120, 955), Vector2(240, 932), Vector2(360, 958), Vector2(420, 1080),
		], Color(0.96, 0.84, 0.50, 1.0)))
		tile.add_child(_poly([
			Vector2(140, 962), Vector2(240, 938), Vector2(340, 962), Vector2(300, 984), Vector2(180, 984),
		], Color(0.20, 0.72, 0.34, 1.0)))
		_add_palm_tree(tile, Vector2(215, 954), 1.05, -0.18)
		_add_palm_tree(tile, Vector2(290, 960), 0.82, 0.22)

		# Sandy tropical island #2
		tile.add_child(_poly([
			Vector2(540, 1080), Vector2(610, 976), Vector2(720, 956), Vector2(830, 980), Vector2(885, 1080),
		], Color(0.94, 0.80, 0.46, 1.0)))
		tile.add_child(_poly([
			Vector2(620, 980), Vector2(720, 962), Vector2(815, 982), Vector2(775, 1004), Vector2(660, 1004),
		], Color(0.18, 0.68, 0.30, 1.0)))
		_add_palm_tree(tile, Vector2(725, 972), 0.95, 0.14)

	# Ground layer: golden sandy beach & turquoise foam
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 1072.0)
		_ground_layer.add_child(tile)
		_ground_tiles.append(tile)

		# Turquoise foam lip
		tile.add_child(_rect_poly(TILE_W + 4.0, 26.0, Color(0.24, 0.88, 0.94, 0.92), Vector2(-2.0, 0.0)))
		tile.add_child(_rect_poly(TILE_W + 4.0, 10.0, Color(0.92, 0.99, 1.0, 0.82), Vector2(-2.0, 16.0)))
		# Warm golden sand body
		tile.add_child(_rect_poly(TILE_W + 4.0, 175.0, Color(0.96, 0.80, 0.44, 1.0), Vector2(-2.0, 24.0)))
		tile.add_child(_rect_poly(TILE_W + 4.0, 32.0, Color(0.88, 0.68, 0.32, 1.0), Vector2(-2.0, 118.0)))
		# Decorative seashells & starfish
		for d_i in range(5):
			var sx := 70.0 + float(d_i) * 180.0
			if d_i % 2 == 0:
				tile.add_child(_circle_poly(10.0, Color(1.0, 0.44, 0.34, 0.92), 5, Vector2(sx, 62.0)))
			else:
				tile.add_child(_circle_poly(9.0, Color(1.0, 0.94, 0.86, 0.92), 8, Vector2(sx, 54.0), 0.72))


func _add_palm_tree(parent: Node2D, base_pos: Vector2, sc: float, lean: float) -> void:
	var tree := Node2D.new()
	tree.position = base_pos
	tree.scale = Vector2(sc, sc)
	# Curved trunk segments
	var tip := Vector2(lean * 120.0, -142.0)
	var mid := Vector2(lean * 50.0, -72.0)
	tree.add_child(_poly([
		Vector2(-10, 0), Vector2(10, 0),
		mid + Vector2(8, 0), mid + Vector2(-8, 0),
	], Color(0.56, 0.34, 0.16, 1.0)))
	tree.add_child(_poly([
		mid + Vector2(-8, 2), mid + Vector2(8, 2),
		tip + Vector2(5, 0), tip + Vector2(-5, 0),
	], Color(0.64, 0.40, 0.20, 1.0)))
	# Swaying palm frond crown
	var crown := Node2D.new()
	crown.position = tip
	var frond_angles := [-2.6, -2.0, -1.2, -0.35, 0.35, 1.15, 2.05]
	for fa in frond_angles:
		var f := _poly([
			Vector2(0, -4), Vector2(46, -18), Vector2(84, -4), Vector2(48, 8),
		], Color(0.14, 0.72, 0.26, 0.96) if fa < 0.0 else Color(0.22, 0.80, 0.32, 0.96))
		f.rotation = fa
		crown.add_child(f)
	# Coconuts
	crown.add_child(_circle_poly(7.0, Color(0.42, 0.24, 0.10, 1.0), 10, Vector2(-6, 8)))
	crown.add_child(_circle_poly(7.0, Color(0.36, 0.20, 0.08, 1.0), 10, Vector2(7, 10)))
	tree.add_child(crown)
	_swaying_palms.append(crown)
	parent.add_child(tree)


# ==============================================================================
# WORLD 3: FROZEN KINGDOM
# ==============================================================================
func _build_frozen_kingdom() -> void:
	_far_scroll_factor = 0.07
	_mid_scroll_factor = 0.24
	_ground_scroll_factor = 1.0

	# Sky accent: shimmering Aurora Borealis ribbons
	var aurora_colors := [
		Color(0.20, 0.98, 0.74, 0.42),
		Color(0.30, 0.86, 1.0, 0.36),
		Color(0.68, 0.48, 1.0, 0.30),
	]
	for i in range(3):
		var pts := []
		var base_y := 125.0 + float(i) * 56.0
		for k in range(13):
			var ax := -360.0 + float(k) * 140.0
			var ay := sin(float(k) * 0.72 + float(i) * 1.4) * 34.0
			pts.append(Vector2(ax, ay - 40.0))
		for k in range(12, -1, -1):
			var ax := -360.0 + float(k) * 140.0
			var ay := sin(float(k) * 0.72 + float(i) * 1.4) * 34.0
			pts.append(Vector2(ax, ay + 52.0))
		var band := _poly(pts, aurora_colors[i], Vector2(0.0, base_y))
		band.set_meta("base_y", base_y)
		_sky_accent_layer.add_child(band)
		_aurora_bands.append(band)

	var start_x := _viewport_left - 240.0

	# Far layer: jagged snowy mountain peaks & distant Ice Castle silhouette
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 0.0)
		_far_layer.add_child(tile)
		_far_tiles.append(tile)

		# Snowy mountain peaks (shadow face + sunlit snow face)
		var peaks := [
			[Vector2(-20, 880), Vector2(150, 480), Vector2(340, 880)],
			[Vector2(220, 880), Vector2(440, 430), Vector2(650, 880)],
			[Vector2(540, 880), Vector2(760, 500), Vector2(930, 880)],
		]
		for pk in peaks:
			var p0: Vector2 = pk[0]
			var apex: Vector2 = pk[1]
			var p2: Vector2 = pk[2]
			tile.add_child(_poly([p0, apex, p2], Color(0.36, 0.58, 0.82, 0.94)))
			tile.add_child(_poly([apex, p2, Vector2(apex.x + 24.0, p2.y)], Color(0.82, 0.94, 1.0, 0.94)))
			# Snow cap ridge
			var cap_l := p0.lerp(apex, 0.68)
			var cap_r := p2.lerp(apex, 0.68)
			tile.add_child(_poly([cap_l, apex, cap_r, apex + Vector2(0, 62)], Color(0.95, 0.99, 1.0, 0.96)))

		# Ice Castle silhouette placed so one is immediately visible in the initial viewport
		if t_idx % 2 == 1:
			var castle := Node2D.new()
			castle.position = Vector2(165.0, 650.0)
			var c_col := Color(0.56, 0.82, 0.98, 0.96)
			var c_hi := Color(0.86, 0.97, 1.0, 0.98)
			# Central citadel & crystal spires
			castle.add_child(_rect_poly(96.0, 120.0, c_col, Vector2(-48, -40)))
			castle.add_child(_poly([Vector2(-24, -40), Vector2(0, -145), Vector2(24, -40)], c_hi))
			castle.add_child(_poly([Vector2(-58, -10), Vector2(-42, -96), Vector2(-26, -10)], c_col))
			castle.add_child(_poly([Vector2(26, -10), Vector2(42, -96), Vector2(58, -10)], c_col))
			# Glowing ice windows
			for wx in [-26.0, 0.0, 26.0]:
				castle.add_child(_rect_poly(10.0, 22.0, Color(0.70, 0.98, 1.0, 0.95), Vector2(wx - 5.0, -14.0)))
			tile.add_child(castle)

	# Midground layer: frozen glacial lake, snow banks, snow-draped pine trees
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 0.0)
		_mid_layer.add_child(tile)
		_mid_tiles.append(tile)

		# Frozen lake sheet
		tile.add_child(_rect_poly(TILE_W + 4.0, 240.0, Color(0.46, 0.78, 0.96, 0.96), Vector2(-2.0, 860.0)))
		# Specular ice sheen streaks
		for s_i in range(4):
			var sx := 70.0 + float(s_i) * 215.0
			tile.add_child(_poly([
				Vector2(sx, 872), Vector2(sx + 56, 872),
				Vector2(sx + 20, 1020), Vector2(sx - 26, 1020),
			], Color(0.88, 0.98, 1.0, 0.34)))

		# Snow-covered banks
		tile.add_child(_poly([
			Vector2(-4, 1080), Vector2(0, 930), Vector2(180, 900), Vector2(360, 945),
			Vector2(560, 910), Vector2(760, 940), Vector2(904, 920), Vector2(904, 1080),
		], Color(0.86, 0.95, 1.0, 1.0)))

		# Snow-draped pine trees
		var tree_xs := [95.0, 165.0, 240.0, 520.0, 610.0, 790.0]
		for k in range(tree_xs.size()):
			var sc := 0.85 + float(k % 3) * 0.22
			_add_snow_pine(tile, Vector2(tree_xs[k], 935.0 + float(k % 2) * 18.0), sc)

	# Ground layer: snowdrifts & faceted ice shelf
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 1072.0)
		_ground_layer.add_child(tile)
		_ground_tiles.append(tile)

		tile.add_child(_rect_poly(TILE_W + 4.0, 38.0, Color(0.94, 0.98, 1.0, 1.0), Vector2(-2.0, 0.0)))
		tile.add_child(_rect_poly(TILE_W + 4.0, 150.0, Color(0.46, 0.76, 0.94, 1.0), Vector2(-2.0, 34.0)))
		tile.add_child(_rect_poly(TILE_W + 4.0, 72.0, Color(0.32, 0.58, 0.80, 1.0), Vector2(-2.0, 114.0)))
		# Faceted ice crystals along the lip
		for c_i in range(6):
			var cx := 55.0 + float(c_i) * 150.0
			tile.add_child(_poly([
				Vector2(cx, 32), Vector2(cx + 22, 8), Vector2(cx + 48, 34), Vector2(cx + 22, 56),
			], Color(0.76, 0.94, 1.0, 0.88)))


func _add_snow_pine(parent: Node2D, pos: Vector2, sc: float) -> void:
	var p := Node2D.new()
	p.position = pos
	p.scale = Vector2(sc, sc)
	p.add_child(_rect_poly(12.0, 28.0, Color(0.32, 0.24, 0.22, 1.0), Vector2(-6, -24)))
	for tier in range(3):
		var ty := -22.0 - float(tier) * 28.0
		var w := 42.0 - float(tier) * 9.0
		p.add_child(_poly([Vector2(-w, ty), Vector2(0, ty - 42.0), Vector2(w, ty)], Color(0.14, 0.42, 0.48, 1.0)))
		p.add_child(_poly([Vector2(-w * 0.65, ty - 14.0), Vector2(0, ty - 42.0), Vector2(w * 0.65, ty - 14.0)], Color(0.92, 0.98, 1.0, 0.96)))
	parent.add_child(p)


# ==============================================================================
# WORLD 4: NEON CYBER CITY
# ==============================================================================
func _build_neon_cyber_city() -> void:
	_far_scroll_factor = 0.08
	_mid_scroll_factor = 0.26
	_ground_scroll_factor = 1.0

	# Sky accent: sweeping searchlights & horizon neon bloom
	for i in range(2):
		var sl := _poly([
			Vector2(-12, 0), Vector2(12, 0),
			Vector2(72, -680), Vector2(-72, -680),
		], Color(0.24, 0.94, 1.0, 0.09) if i == 0 else Color(0.96, 0.26, 0.82, 0.09), Vector2(180.0 + float(i) * 380.0, 960.0))
		var base_r := 0.28 if i == 0 else -0.24
		sl.rotation = base_r
		sl.set_meta("base_rot", base_r)
		_sky_accent_layer.add_child(sl)
		_searchlights.append(sl)

	var start_x := _viewport_left - 240.0

	# Far layer: futuristic skyscraper skyline with glowing windows & antennas
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 0.0)
		_far_layer.add_child(tile)
		_far_tiles.append(tile)

		var bx := 10.0
		var b_idx := 0
		while bx < TILE_W - 20.0:
			var bw := 66.0 + float((b_idx * 29 + t_idx * 17) % 48)
			var bh := 240.0 + float((b_idx * 73 + t_idx * 41) % 240)
			var by := 920.0 - bh
			tile.add_child(_rect_poly(bw, bh + 180.0, Color(0.08, 0.07, 0.22, 0.98), Vector2(bx, by)))
			# Neon roof accent
			var accent_c := Color(0.16, 0.94, 1.0, 0.85) if (b_idx % 2 == 0) else Color(1.0, 0.24, 0.78, 0.85)
			tile.add_child(_rect_poly(bw, 4.0, accent_c, Vector2(bx, by)))
			# Window grid
			var cols := int((bw - 16.0) / 14.0)
			var rows := mini(12, int((bh - 24.0) / 22.0))
			for r in range(rows):
				for c in range(cols):
					if ((r * 7 + c * 13 + b_idx * 5 + t_idx) % 3) != 0:
						var wc := accent_c if ((r + c) % 4 == 0) else Color(0.74, 0.92, 1.0, 0.55)
						tile.add_child(_rect_poly(7.0, 10.0, wc, Vector2(bx + 8.0 + float(c) * 14.0, by + 16.0 + float(r) * 22.0)))
			# Spire antenna with blinking beacon on taller towers
			if bh > 360.0:
				var ant_x := bx + bw * 0.5
				tile.add_child(_rect_poly(3.0, 48.0, Color(0.36, 0.44, 0.72, 0.9), Vector2(ant_x - 1.5, by - 48.0)))
				var beacon := _circle_poly(4.5, Color(1.0, 0.24, 0.46, 1.0), 8, Vector2(ant_x, by - 50.0))
				beacon.set_meta("blink_speed", 4.0)
				beacon.set_meta("blink_phase", float(b_idx) * 1.1)
				tile.add_child(beacon)
				_blinking_nodes.append(beacon)
			bx += bw + 12.0
			b_idx += 1

	# Midground layer: closer cyber blocks, glowing neon billboards, digital grid horizon
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 0.0)
		_mid_layer.add_child(tile)
		_mid_tiles.append(tile)

		# Digital perspective grid horizon
		tile.add_child(_rect_poly(TILE_W + 4.0, 210.0, Color(0.05, 0.04, 0.16, 0.96), Vector2(-2.0, 895.0)))
		for g_row in range(5):
			var gy := 902.0 + float(g_row) * 34.0
			tile.add_child(_rect_poly(TILE_W + 4.0, 2.5, Color(0.86, 0.22, 0.92, 0.42), Vector2(-2.0, gy)))
		for g_col in range(10):
			var gx := float(g_col) * 90.0
			var line := Line2D.new()
			line.width = 2.0
			line.default_color = Color(0.18, 0.90, 1.0, 0.34)
			line.points = PackedVector2Array([Vector2(gx, 898.0), Vector2(gx - 35.0, 1080.0)])
			tile.add_child(line)

		# Closer cyber buildings with glowing neon billboards
		var spots := [Vector2(70, 770), Vector2(360, 740), Vector2(670, 785)]
		var bb_colors := [Color(0.16, 0.96, 1.0, 0.92), Color(1.0, 0.22, 0.72, 0.92), Color(1.0, 0.86, 0.20, 0.92)]
		for s_i in range(spots.size()):
			var sp: Vector2 = spots[s_i]
			var col: Color = bb_colors[(s_i + t_idx) % bb_colors.size()]
			tile.add_child(_rect_poly(148.0, 320.0, Color(0.10, 0.09, 0.26, 0.98), sp))
			tile.add_child(_rect_poly(148.0, 5.0, col, sp))
			# Glowing neon billboard frame
			var bb := Node2D.new()
			bb.position = sp + Vector2(18.0, 24.0)
			bb.add_child(_rect_poly(112.0, 62.0, Color(0.04, 0.06, 0.16, 0.95)))
			bb.add_child(_rect_poly(112.0, 4.0, col, Vector2(0, 0)))
			bb.add_child(_rect_poly(112.0, 4.0, col, Vector2(0, 58)))
			bb.add_child(_rect_poly(4.0, 62.0, col, Vector2(0, 0)))
			bb.add_child(_rect_poly(4.0, 62.0, col, Vector2(108, 0)))
			# Stylized neon equalizer bars inside billboard
			for bar in range(5):
				var bh := 16.0 + float((bar * 11 + s_i * 7) % 30)
				bb.add_child(_rect_poly(12.0, bh, col, Vector2(14.0 + float(bar) * 18.0, 50.0 - bh)))
			bb.set_meta("blink_speed", 2.2 + float(s_i) * 0.7)
			bb.set_meta("blink_phase", float(s_i + t_idx))
			tile.add_child(bb)
			_blinking_nodes.append(bb)

	# Ground layer: dark metallic cyber highway with glowing neon trim
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 1072.0)
		_ground_layer.add_child(tile)
		_ground_tiles.append(tile)

		tile.add_child(_rect_poly(TILE_W + 4.0, 190.0, Color(0.08, 0.08, 0.20, 1.0), Vector2(-2.0, 0.0)))
		tile.add_child(_rect_poly(TILE_W + 4.0, 8.0, Color(0.18, 0.96, 1.0, 0.98), Vector2(-2.0, 0.0)))
		tile.add_child(_rect_poly(TILE_W + 4.0, 4.0, Color(1.0, 0.24, 0.78, 0.85), Vector2(-2.0, 18.0)))
		for c_i in range(6):
			var cx := 40.0 + float(c_i) * 150.0
			tile.add_child(_rect_poly(78.0, 10.0, Color(0.16, 0.84, 1.0, 0.65), Vector2(cx, 54.0)))
			tile.add_child(_rect_poly(34.0, 6.0, Color(1.0, 0.24, 0.78, 0.55), Vector2(cx + 22.0, 84.0)))


# ==============================================================================
# WORLD 5: SUNSET KINGDOM
# ==============================================================================
func _build_sunset_kingdom() -> void:
	_far_scroll_factor = 0.07
	_mid_scroll_factor = 0.23
	_ground_scroll_factor = 1.0

	# Sky accent: low radiant golden sunset halo on horizon
	_sky_accent_layer.add_child(_make_radial_glow(280.0, Color(1.0, 0.62, 0.20, 0.42), Vector2(360.0, 740.0)))

	var start_x := _viewport_left - 240.0

	# Far layer: fantasy castle silhouettes on purple-crimson cliffs + floating sky islands
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 0.0)
		_far_layer.add_child(tile)
		_far_tiles.append(tile)

		# Warm sunset mountain ridge
		tile.add_child(_poly([
			Vector2(-4, 980), Vector2(120, 740), Vector2(280, 680), Vector2(460, 760),
			Vector2(640, 660), Vector2(820, 740), Vector2(904, 710), Vector2(904, 980),
		], Color(0.42, 0.16, 0.34, 0.94)))

		# Fantasy Castle silhouette perched on ridge
		var castle := Node2D.new()
		castle.position = Vector2(280.0 if t_idx % 2 == 0 else 640.0, 680.0 if t_idx % 2 == 0 else 660.0)
		var sil := Color(0.32, 0.12, 0.30, 0.98)
		var rim := Color(1.0, 0.72, 0.28, 0.90)
		castle.add_child(_rect_poly(112.0, 90.0, sil, Vector2(-56, -46)))
		# Three fairy-tale spires
		castle.add_child(_rect_poly(26.0, 82.0, sil, Vector2(-62, -92)))
		castle.add_child(_poly([Vector2(-68, -92), Vector2(-49, -142), Vector2(-30, -92)], sil))
		castle.add_child(_rect_poly(32.0, 110.0, sil, Vector2(-16, -124)))
		castle.add_child(_poly([Vector2(-22, -124), Vector2(0, -184), Vector2(22, -124)], sil))
		castle.add_child(_rect_poly(26.0, 82.0, sil, Vector2(36, -92)))
		castle.add_child(_poly([Vector2(30, -92), Vector2(49, -142), Vector2(68, -92)], sil))
		# Warm golden glowing castle windows
		for wx in [-49.0, 0.0, 49.0]:
			castle.add_child(_rect_poly(8.0, 18.0, rim, Vector2(wx - 4.0, -76.0)))
		tile.add_child(castle)

		# Floating sky island with golden waterfall
		var isl := Node2D.new()
		var iy := 320.0 + float(t_idx % 2) * 75.0
		isl.position = Vector2(650.0 if t_idx % 2 == 0 else 250.0, iy)
		isl.set_meta("base_y", iy)
		isl.add_child(_poly([
			Vector2(-68, 0), Vector2(68, 0), Vector2(42, 34), Vector2(0, 64), Vector2(-38, 36),
		], Color(0.46, 0.20, 0.30, 0.92)))
		isl.add_child(_poly([
			Vector2(-72, 0), Vector2(-24, -18), Vector2(28, -14), Vector2(72, 0),
		], Color(0.96, 0.56, 0.24, 0.94)))
		# Tiny golden waterfall mist
		isl.add_child(_rect_poly(8.0, 74.0, Color(1.0, 0.84, 0.42, 0.45), Vector2(18, 0)))
		tile.add_child(isl)
		_floating_islands.append(isl)

	# Midground layer: silhouetted sunset hills with golden rim, ancient arches, glowing lanterns
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 0.0)
		_mid_layer.add_child(tile)
		_mid_tiles.append(tile)

		# Rolling twilight hills with amber rim-light
		tile.add_child(_poly([
			Vector2(-4, 1080), Vector2(0, 880), Vector2(220, 845), Vector2(460, 895),
			Vector2(700, 840), Vector2(904, 880), Vector2(904, 1080),
		], Color(0.28, 0.11, 0.22, 0.98)))
		# Golden rim edge
		var rim_line := Line2D.new()
		rim_line.width = 5.0
		rim_line.default_color = Color(1.0, 0.68, 0.24, 0.72)
		rim_line.points = PackedVector2Array([
			Vector2(0, 880), Vector2(220, 845), Vector2(460, 895), Vector2(700, 840), Vector2(900, 880),
		])
		tile.add_child(rim_line)

		# Ancient viaduct arches
		for a_i in range(3):
			var ax := 140.0 + float(a_i) * 290.0
			tile.add_child(_rect_poly(22.0, 120.0, Color(0.22, 0.08, 0.18, 0.98), Vector2(ax, 840)))
			tile.add_child(_rect_poly(22.0, 120.0, Color(0.22, 0.08, 0.18, 0.98), Vector2(ax + 78.0, 840)))
			tile.add_child(_rect_poly(104.0, 20.0, Color(0.26, 0.10, 0.20, 0.98), Vector2(ax - 2.0, 830)))
			# Hanging warm lantern in arch
			var lan := _circle_poly(9.0, Color(1.0, 0.84, 0.34, 0.95), 10, Vector2(ax + 50.0, 868.0))
			lan.set_meta("blink_speed", 2.4)
			lan.set_meta("blink_phase", float(a_i + t_idx))
			tile.add_child(lan)
			_blinking_nodes.append(lan)

	# Ground layer: sandstone castle parapet with glowing golden lanterns
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 1072.0)
		_ground_layer.add_child(tile)
		_ground_tiles.append(tile)

		tile.add_child(_rect_poly(TILE_W + 4.0, 190.0, Color(0.36, 0.15, 0.16, 1.0), Vector2(-2.0, 12.0)))
		tile.add_child(_rect_poly(TILE_W + 4.0, 14.0, Color(0.96, 0.62, 0.24, 0.94), Vector2(-2.0, 8.0)))
		# Castle battlements
		for b_i in range(10):
			var bx := float(b_i) * 90.0
			tile.add_child(_rect_poly(52.0, 18.0, Color(0.54, 0.24, 0.20, 1.0), Vector2(bx, -6.0)))
			tile.add_child(_rect_poly(52.0, 4.0, Color(1.0, 0.78, 0.36, 0.92), Vector2(bx, -6.0)))


# ==============================================================================
# WORLD 6: SPACE GALAXY
# ==============================================================================
func _build_space_galaxy() -> void:
	_far_scroll_factor = 0.05
	_mid_scroll_factor = 0.22
	_ground_scroll_factor = 1.0

	# Sky accent: vibrant deep-space nebula clouds
	_sky_accent_layer.add_child(_make_radial_glow(310.0, Color(0.82, 0.22, 0.94, 0.42), Vector2(180.0, 320.0)))
	_sky_accent_layer.add_child(_make_radial_glow(340.0, Color(0.16, 0.60, 1.0, 0.36), Vector2(560.0, 480.0)))
	_sky_accent_layer.add_child(_make_radial_glow(260.0, Color(0.96, 0.34, 0.64, 0.30), Vector2(360.0, 720.0)))

	var start_x := _viewport_left - 240.0

	# Far layer: ringed Saturn-like planets, turquoise ice moons, distant spiral galaxies
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 0.0)
		_far_layer.add_child(tile)
		_far_tiles.append(tile)

		if t_idx % 2 == 1:
			# Large Ringed Planet prominently framed in the upper-right sky
			var planet := Node2D.new()
			planet.position = Vector2(130.0, 420.0)
			planet.add_child(_make_radial_glow(135.0, Color(0.64, 0.42, 1.0, 0.32), Vector2.ZERO))
			# Back ring arc
			var ring_back := _circle_poly(142.0, Color(0.84, 0.72, 1.0, 0.38), 28, Vector2.ZERO, 0.26)
			ring_back.rotation = -0.22
			planet.add_child(ring_back)
			# Planet sphere + sunlit crescent
			planet.add_child(_circle_poly(74.0, Color(0.46, 0.30, 0.88, 0.98), 28))
			planet.add_child(_circle_poly(66.0, Color(0.74, 0.52, 1.0, 0.58), 24, Vector2(-10.0, -10.0), 0.92))
			# Front glowing ring band
			var ring_front := Line2D.new()
			ring_front.width = 13.0
			ring_front.default_color = Color(0.94, 0.86, 1.0, 0.82)
			var rpts := PackedVector2Array()
			for k in range(15):
				var a := float(k) / 14.0 * PI
				rpts.append(Vector2(cos(a) * 140.0, sin(a) * 36.0).rotated(-0.22))
			ring_front.points = rpts
			planet.add_child(ring_front)
			tile.add_child(planet)
		else:
			# Turquoise ice planet + small magenta moon in upper-left sky
			var p2 := Node2D.new()
			p2.position = Vector2(610.0, 320.0)
			p2.add_child(_make_radial_glow(115.0, Color(0.24, 0.86, 1.0, 0.34), Vector2.ZERO))
			p2.add_child(_circle_poly(54.0, Color(0.18, 0.70, 0.94, 0.98), 24))
			p2.add_child(_circle_poly(44.0, Color(0.52, 0.94, 1.0, 0.58), 20, Vector2(-8, -8)))
			p2.add_child(_circle_poly(18.0, Color(0.96, 0.44, 0.80, 0.96), 16, Vector2(82, -34)))
			tile.add_child(p2)

	# Midground layer: drifting asteroid silhouettes & space station silhouettes
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 0.0)
		_mid_layer.add_child(tile)
		_mid_tiles.append(tile)

		# Craggy asteroids gently tumbling
		var ast_spots := [Vector2(140, 760), Vector2(470, 845), Vector2(760, 735)]
		for a_i in range(ast_spots.size()):
			var ast := Node2D.new()
			ast.position = ast_spots[a_i]
			var r := 32.0 + float((a_i + t_idx) % 3) * 14.0
			var pts := []
			for v in range(8):
				var ang := float(v) / 8.0 * TAU
				var rad := r * (0.76 + 0.30 * fmod(sin(float(v * 3 + a_i * 5)) * 10.0, 1.0))
				pts.append(Vector2(cos(ang) * rad, sin(ang) * rad))
			ast.add_child(_poly(pts, Color(0.22, 0.18, 0.36, 0.94)))
			ast.add_child(_circle_poly(r * 0.24, Color(0.14, 0.11, 0.26, 0.85), 10, Vector2(-r * 0.22, -r * 0.14)))
			ast.set_meta("rot_speed", 0.16 if a_i % 2 == 0 else -0.14)
			tile.add_child(ast)
			_rotating_nodes.append(ast)

		# Space station silhouette on alternating tiles
		if t_idx % 2 == 1:
			var st := Node2D.new()
			st.position = Vector2(310.0, 810.0)
			st.add_child(_rect_poly(140.0, 14.0, Color(0.32, 0.38, 0.56, 0.94), Vector2(-70, -7)))
			st.add_child(_circle_poly(26.0, Color(0.42, 0.48, 0.68, 0.96), 16))
			st.add_child(_rect_poly(32.0, 68.0, Color(0.18, 0.64, 0.92, 0.86), Vector2(-84, -34)))
			st.add_child(_rect_poly(32.0, 68.0, Color(0.18, 0.64, 0.92, 0.86), Vector2(52, -34)))
			var dock := _circle_poly(5.5, Color(0.26, 1.0, 0.96, 1.0), 8, Vector2(0, 0))
			dock.set_meta("blink_speed", 3.5)
			dock.set_meta("blink_phase", float(t_idx))
			st.add_child(dock)
			_blinking_nodes.append(dock)
			tile.add_child(st)

	# Ground layer: sci-fi orbital hull & lunar asteroid deck
	for t_idx in range(TILE_COUNT):
		var tile := Node2D.new()
		tile.position = Vector2(start_x + float(t_idx) * TILE_W, 1072.0)
		_ground_layer.add_child(tile)
		_ground_tiles.append(tile)

		tile.add_child(_rect_poly(TILE_W + 4.0, 190.0, Color(0.14, 0.12, 0.28, 1.0), Vector2(-2.0, 4.0)))
		tile.add_child(_rect_poly(TILE_W + 4.0, 8.0, Color(0.58, 0.44, 0.98, 0.92), Vector2(-2.0, 0.0)))
		tile.add_child(_rect_poly(TILE_W + 4.0, 4.0, Color(0.24, 0.92, 1.0, 0.80), Vector2(-2.0, 14.0)))
		for p_i in range(5):
			var px := 45.0 + float(p_i) * 180.0
			tile.add_child(_circle_poly(22.0, Color(0.10, 0.08, 0.22, 0.92), 12, Vector2(px + 30.0, 62.0), 0.55))
			tile.add_child(_rect_poly(54.0, 6.0, Color(0.32, 0.88, 1.0, 0.55), Vector2(px + 85.0, 42.0)))


# ==============================================================================
# DYNAMIC WORLD EVENTS (Subtle, periodic, strictly non-colliding)
# ==============================================================================
func _update_dynamic_events(base_speed: float, delta: float) -> void:
	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = _rng.randf_range(8.5, 13.5)
		_trigger_world_event()

	var i := _active_event_nodes.size() - 1
	while i >= 0:
		var ev: Dictionary = _active_event_nodes[i]
		var node: Node2D = ev["node"] as Node2D
		if not is_instance_valid(node):
			_active_event_nodes.remove_at(i)
			i -= 1
			continue
		var vel: Vector2 = ev["vel"]
		var kind: String = str(ev["kind"])
		var life: float = float(ev["life"]) - delta
		ev["life"] = life

		if kind == "bird_flock" or kind == "tropical_birds":
			node.position += (vel + Vector2(-base_speed * 0.16, 0.0)) * delta
			var ph := float(ev["phase"])
			node.position.y += sin(_time * 3.0 + ph) * 16.0 * delta
			for ch in node.get_children():
				if ch is Line2D:
					var flap := sin(_time * 9.5 + ph + ch.position.x * 0.05) * 6.0
					(ch as Line2D).points = PackedVector2Array([Vector2(-10, flap), Vector2(0, 1), Vector2(10, flap)])
		elif kind == "cyber_drones":
			node.position += (vel + Vector2(-base_speed * 0.25, 0.0)) * delta
			node.position.y += sin(_time * 4.2 + float(ev["phase"])) * 12.0 * delta
		elif kind == "sky_lanterns":
			node.position += (vel + Vector2(-base_speed * 0.10, 0.0)) * delta
			node.position.x += sin(_time * 1.8 + float(ev["phase"])) * 14.0 * delta
			node.modulate.a = clampf(life * 0.45, 0.0, 0.88)
		elif kind == "shooting_stars":
			node.position += vel * delta
			node.modulate.a = clampf(life * 1.4, 0.0, 1.0)
		elif kind == "snow_flurry":
			if life < 1.0 and node is CPUParticles2D:
				(node as CPUParticles2D).emitting = false

		if life <= 0.0 or node.position.x < _viewport_left - 240.0 or node.position.y < -180.0:
			node.queue_free()
			_active_event_nodes.remove_at(i)
		i -= 1


func _trigger_world_event() -> void:
	match _world_id:
		"emerald_valley":
			_spawn_bird_flock(Color(0.14, 0.30, 0.36, 0.62), "bird_flock")
		"tropical_paradise":
			_spawn_bird_flock(Color(1.0, 0.38, 0.24, 0.82), "tropical_birds")
		"frozen_kingdom":
			_spawn_snow_flurry()
		"neon_cyber_city":
			_spawn_cyber_drones()
		"sunset_kingdom":
			_spawn_sky_lanterns()
		"space_galaxy":
			_spawn_shooting_stars()


func _spawn_bird_flock(col: Color, kind: String) -> void:
	var flock := Node2D.new()
	var base_y := _rng.randf_range(160.0, 360.0)
	flock.position = Vector2(_viewport_right + 90.0, base_y)
	# V-formation of 5 birds
	var offsets := [Vector2(0, 0), Vector2(26, -18), Vector2(28, 18), Vector2(54, -34), Vector2(58, 34)]
	for off in offsets:
		var wing := Line2D.new()
		wing.width = 3.2
		wing.default_color = col
		wing.begin_cap_mode = Line2D.LINE_CAP_ROUND
		wing.end_cap_mode = Line2D.LINE_CAP_ROUND
		wing.points = PackedVector2Array([Vector2(-10, -4), Vector2(0, 1), Vector2(10, -4)])
		wing.position = off
		flock.add_child(wing)
	_event_layer.add_child(flock)
	_active_event_nodes.append({
		"node": flock,
		"vel": Vector2(-135.0, -8.0),
		"kind": kind,
		"life": 12.0,
		"phase": _rng.randf_range(0.0, TAU),
	})


func _spawn_snow_flurry() -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(_viewport_right + 60.0, 420.0)
	p.amount = 32
	p.lifetime = 3.2
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(40.0, 380.0)
	p.direction = Vector2(-1.0, 0.32)
	p.spread = 14.0
	p.gravity = Vector2(-30.0, 24.0)
	p.initial_velocity_min = 240.0
	p.initial_velocity_max = 360.0
	p.scale_amount_min = 3.5
	p.scale_amount_max = 7.0
	p.color = Color(0.94, 0.99, 1.0, 0.62)
	p.emitting = true
	_event_layer.add_child(p)
	_active_event_nodes.append({
		"node": p,
		"vel": Vector2.ZERO,
		"kind": "snow_flurry",
		"life": 4.8,
		"phase": 0.0,
	})


func _spawn_cyber_drones() -> void:
	var count := 3
	var start_y := _rng.randf_range(220.0, 520.0)
	for i in range(count):
		var drone := Node2D.new()
		drone.position = Vector2(_viewport_right + 80.0 + float(i) * 78.0, start_y + float(i - 1) * 42.0)
		var col := Color(0.18, 0.96, 1.0, 0.92) if i % 2 == 0 else Color(1.0, 0.24, 0.78, 0.92)
		# Sleek drone silhouette + neon light trail
		drone.add_child(_poly([Vector2(-16, 0), Vector2(0, -7), Vector2(16, 0), Vector2(0, 7)], Color(0.14, 0.16, 0.30, 0.95)))
		drone.add_child(_circle_poly(4.5, col, 8, Vector2(-10, 0)))
		var trail := Line2D.new()
		trail.width = 4.0
		trail.default_color = Color(col.r, col.g, col.b, 0.58)
		trail.points = PackedVector2Array([Vector2(14, 0), Vector2(88, 0)])
		drone.add_child(trail)
		_event_layer.add_child(drone)
		_active_event_nodes.append({
			"node": drone,
			"vel": Vector2(-260.0, 0.0),
			"kind": "cyber_drones",
			"life": 8.0,
			"phase": float(i) * 1.4,
		})


func _spawn_sky_lanterns() -> void:
	for i in range(5):
		var lan := Node2D.new()
		lan.position = Vector2(_rng.randf_range(_viewport_left + 120.0, _viewport_right + 40.0), _rng.randf_range(860.0, 1020.0))
		lan.add_child(_make_radial_glow(22.0, Color(1.0, 0.74, 0.24, 0.45), Vector2.ZERO))
		lan.add_child(_poly([
			Vector2(-7, -10), Vector2(7, -10), Vector2(9, 4), Vector2(5, 10), Vector2(-5, 10), Vector2(-9, 4),
		], Color(1.0, 0.86, 0.38, 0.92)))
		_event_layer.add_child(lan)
		_active_event_nodes.append({
			"node": lan,
			"vel": Vector2(-18.0, -58.0 - float(i) * 6.0),
			"kind": "sky_lanterns",
			"life": 9.5,
			"phase": _rng.randf_range(0.0, TAU),
		})


func _spawn_shooting_stars() -> void:
	for i in range(2):
		var star := Node2D.new()
		star.position = Vector2(_rng.randf_range(260.0, _viewport_right + 140.0), _rng.randf_range(40.0, 260.0))
		var tail := Line2D.new()
		tail.width = 4.0
		tail.default_color = Color(0.76, 0.94, 1.0, 0.88) if i == 0 else Color(1.0, 0.86, 0.54, 0.86)
		tail.points = PackedVector2Array([Vector2(0, 0), Vector2(115, -52)])
		star.add_child(tail)
		star.add_child(_circle_poly(5.0, Color(1.0, 1.0, 1.0, 0.98), 8))
		_event_layer.add_child(star)
		_active_event_nodes.append({
			"node": star,
			"vel": Vector2(-540.0, 245.0),
			"kind": "shooting_stars",
			"life": 2.2,
			"phase": 0.0,
		})
