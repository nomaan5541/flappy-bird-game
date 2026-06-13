extends Node
## Central EnvironmentManager autoload handling world definitions, weather states,
## unlocking, atmospheric configuration, and clean resets across scenes.

enum WeatherType {
	SUNNY,
	CLOUDY,
	RAINY,
	FOGGY,
	SNOWY,
	WINDY,
	STORMY,
	NIGHTTIME,
}

const WEATHER_NAMES := {
	WeatherType.SUNNY: "Sunny",
	WeatherType.CLOUDY: "Cloudy",
	WeatherType.RAINY: "Rainy",
	WeatherType.FOGGY: "Foggy",
	WeatherType.SNOWY: "Snowy",
	WeatherType.WINDY: "Windy",
	WeatherType.STORMY: "Stormy",
	WeatherType.NIGHTTIME: "Nighttime",
}

signal world_changed(world_config: WorldEnvironmentConfig)
signal weather_changed(weather: int)
signal environment_reset

var _worlds: Array[WorldEnvironmentConfig] = []
var _worlds_by_id: Dictionary = {}
var current_world_id: String = "emerald_valley"
var current_weather: int = WeatherType.SUNNY


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_all_worlds()
	if SaveManager != null:
		SaveManager.save_loaded.connect(_sync_from_save)
		if SaveManager.is_loaded:
			_sync_from_save()


func _sync_from_save() -> void:
	if SaveManager == null:
		return
	var saved_world := SaveManager.get_selected_world_id()
	if _worlds_by_id.has(saved_world) and is_world_unlocked(saved_world):
		current_world_id = saved_world
	else:
		current_world_id = "emerald_valley"
	var world := get_current_world()
	current_weather = world.default_weather
	world_changed.emit(world)


func _register_all_worlds() -> void:
	_worlds.clear()
	_worlds_by_id.clear()

	# 1. Emerald Valley (Starter World — fully art-directed with 4 distinct streaming midground segments)
	var emerald := WorldEnvironmentConfig.new()
	emerald.world_id = "emerald_valley"
	emerald.display_name = "Emerald Valley"
	emerald.subtitle = "EMERALD VALLEY  •  CLASSIC FLIGHT"
	emerald.unlock_score_req = 0
	emerald.unlock_description = "Starter World"
	emerald.default_weather = WeatherType.SUNNY
	emerald.allowed_weathers = PackedInt32Array([
		WeatherType.SUNNY, WeatherType.CLOUDY, WeatherType.WINDY,
		WeatherType.RAINY, WeatherType.FOGGY, WeatherType.NIGHTTIME
	])
	emerald.sky_top_color = Color(0.05, 0.60, 0.96, 1.0)
	emerald.sky_mid_color = Color(0.32, 0.81, 0.98, 1.0)
	emerald.sky_horizon_color = Color(0.84, 0.97, 0.92, 1.0)
	emerald.sky_ground_haze_color = Color(0.95, 0.96, 0.80, 1.0)
	emerald.celestial_type = "sun"
	emerald.celestial_color = Color(1.0, 0.97, 0.78, 1.0)
	emerald.celestial_glow_color = Color(1.0, 0.92, 0.56, 0.42)
	emerald.far_mountain_paths = PackedStringArray([
		"res://assets/backgrounds/emerald_far_mountains_a.png",
		"res://assets/backgrounds/emerald_far_mountains_b.png",
	])
	emerald.far_y_offsets = PackedFloat32Array([165.0, 0.0])
	emerald.far_mountain_tint = Color(1.0, 1.0, 1.0, 0.94)
	emerald.far_scroll_factor = 0.08
	emerald.far_y_offset = 275.0
	emerald.far_scale = 0.95
	emerald.landmark_paths = PackedStringArray([
		"res://assets/environments/floating_island_emerald.png",
	])
	emerald.landmark_tint = Color(0.95, 0.98, 1.0, 0.92)
	emerald.landmark_scroll_factor = 0.15
	emerald.segment_paths = PackedStringArray([
		"res://assets/backgrounds/green_valley_hills.png",
		"res://assets/backgrounds/emerald_seg_waterfall.png",
		"res://assets/backgrounds/emerald_seg_windmill.png",
		"res://assets/backgrounds/emerald_seg_bridge.png",
	])
	emerald.segment_weights = PackedFloat32Array([1.15, 1.0, 1.0, 1.0])
	emerald.segment_y_offsets = PackedFloat32Array([0.0, 95.0, -10.0, 255.0])
	emerald.segment_tint = Color(1.0, 1.0, 1.0, 1.0)
	emerald.midground_scroll_factor = 0.28
	emerald.midground_y_offset = -40.0
	emerald.midground_scale = 1.05
	emerald.midground_base_color = Color(0.16, 0.58, 0.26, 1.0)
	emerald.recent_history_size = 2
	emerald.cloud_paths = PackedStringArray([
		"res://assets/environments/cloud_puff_1.png",
		"res://assets/environments/cloud_puff_2.png",
		"res://assets/environments/cloud_puff_3.png",
	])
	emerald.cloud_tint = Color(1.0, 1.0, 1.0, 0.95)
	emerald.cloud_count = 7
	emerald.cloud_speed_min = 0.05
	emerald.cloud_speed_max = 0.14
	emerald.ground_path = "res://assets/backgrounds/green_valley_ground_strip.png"
	emerald.ground_tint = Color(1.0, 1.0, 1.0, 1.0)
	emerald.ground_soil_color = Color(0.30, 0.50, 0.14, 1.0)
	emerald.ambient_particle_style = "leaves"
	emerald.ambient_particle_color = Color(0.66, 0.95, 0.42, 0.72)
	emerald.ambient_distant_birds = true
	emerald.uses_procedural_scenery = false
	emerald.obstacle_style = "emerald_valley"
	emerald.show_clouds = true
	emerald.dynamic_event_style = "bird_flock"
	emerald.music_path = "res://assets/audio/green_valley_theme.ogg"
	_add_world(emerald)

	# 2. Tropical Paradise — deep-blue ocean, sandy islands, swaying palms, pirate ship, bamboo/tiki obstacles
	var tropical := _make_themed_world(
		"tropical_paradise", "Tropical Paradise", "TROPICAL PARADISE  •  ISLAND BREEZE", 10,
		WeatherType.SUNNY,
		Color(0.02, 0.62, 0.96), Color(0.16, 0.86, 0.96), Color(0.78, 0.96, 0.86), Color(0.98, 0.92, 0.68),
		"sun", Color(1.0, 0.96, 0.62), Color(1.0, 0.84, 0.34, 0.56), false,
		Color.WHITE, Color.WHITE, Color.WHITE, Color(0.84, 0.68, 0.36),
		Color(0.06, 0.50, 0.74), Color(1.0, 0.92, 0.48, 0.82)
	)
	tropical.uses_procedural_scenery = true
	tropical.obstacle_style = "tropical_paradise"
	tropical.show_clouds = true
	tropical.cloud_tint = Color(1.0, 0.99, 0.94, 0.90)
	tropical.cloud_count = 6
	tropical.ambient_particle_style = "tropical_sparkles"
	tropical.ambient_distant_birds = true
	tropical.dynamic_event_style = "tropical_birds"
	_add_world(tropical)

	# 3. Frozen Kingdom — snowy peaks, ice castle, frozen lake, pine trees, aurora sky, icicle obstacles
	var frozen := _make_themed_world(
		"frozen_kingdom", "Frozen Kingdom", "FROZEN KINGDOM  •  GLACIER GLIDE", 25,
		WeatherType.SNOWY,
		Color(0.06, 0.16, 0.42), Color(0.16, 0.42, 0.74), Color(0.62, 0.86, 0.98), Color(0.84, 0.95, 1.0),
		"moon", Color(0.92, 0.98, 1.0), Color(0.54, 0.88, 1.0, 0.52), true,
		Color.WHITE, Color.WHITE, Color.WHITE, Color(0.42, 0.68, 0.88),
		Color(0.56, 0.82, 0.96), Color(0.95, 0.99, 1.0, 0.88)
	)
	frozen.uses_procedural_scenery = true
	frozen.obstacle_style = "frozen_kingdom"
	frozen.show_clouds = true
	frozen.cloud_tint = Color(0.88, 0.95, 1.0, 0.62)
	frozen.cloud_count = 5
	frozen.ambient_particle_style = "snow_crystals"
	frozen.ambient_distant_birds = false
	frozen.dynamic_event_style = "snow_flurry"
	_add_world(frozen)

	# 4. Neon Cyber City — futuristic skyline, glowing windows, billboards, drones, digital grid, laser gates
	var cyber := _make_themed_world(
		"neon_cyber_city", "Neon Cyber City", "NEON CYBER CITY  •  SKYLINE RUN", 45,
		WeatherType.NIGHTTIME,
		Color(0.04, 0.02, 0.16), Color(0.14, 0.05, 0.34), Color(0.46, 0.10, 0.54), Color(0.10, 0.24, 0.48),
		"moon", Color(0.46, 0.98, 1.0), Color(0.18, 0.86, 1.0, 0.50), true,
		Color.WHITE, Color.WHITE, Color.WHITE, Color(0.07, 0.07, 0.18),
		Color(0.08, 0.06, 0.22), Color(0.24, 0.98, 1.0, 0.88)
	)
	cyber.uses_procedural_scenery = true
	cyber.obstacle_style = "neon_cyber_city"
	cyber.show_clouds = false
	cyber.ambient_particle_style = "cyber_sparks"
	cyber.ambient_distant_birds = false
	cyber.dynamic_event_style = "cyber_drones"
	_add_world(cyber)

	# 5. Sunset Kingdom — orange/purple sky, fantasy castles, floating islands, golden clouds, lantern towers
	var sunset := _make_themed_world(
		"sunset_kingdom", "Sunset Kingdom", "SUNSET KINGDOM  •  GOLDEN HORIZON", 70,
		WeatherType.WINDY,
		Color(0.26, 0.10, 0.42), Color(0.84, 0.28, 0.28), Color(1.0, 0.64, 0.22), Color(1.0, 0.84, 0.44),
		"sun", Color(1.0, 0.88, 0.44), Color(1.0, 0.52, 0.16, 0.58), false,
		Color.WHITE, Color.WHITE, Color.WHITE, Color(0.46, 0.20, 0.16),
		Color(0.42, 0.18, 0.24), Color(1.0, 0.82, 0.32, 0.86)
	)
	sunset.uses_procedural_scenery = true
	sunset.obstacle_style = "sunset_kingdom"
	sunset.show_clouds = true
	sunset.cloud_tint = Color(1.0, 0.78, 0.46, 0.86)
	sunset.cloud_count = 7
	sunset.ambient_particle_style = "sunset_embers"
	sunset.ambient_distant_birds = true
	sunset.dynamic_event_style = "sky_lanterns"
	_add_world(sunset)

	# 6. Space Galaxy — deep space nebula, ringed planets, stars, asteroids, space-station pillars
	var space := _make_themed_world(
		"space_galaxy", "Space Galaxy", "SPACE GALAXY  •  STARLIGHT DRIFT", 100,
		WeatherType.NIGHTTIME,
		Color(0.02, 0.01, 0.08), Color(0.08, 0.03, 0.22), Color(0.22, 0.07, 0.40), Color(0.07, 0.05, 0.20),
		"none", Color(0.92, 0.92, 1.0), Color(0.62, 0.48, 1.0, 0.50), true,
		Color.WHITE, Color.WHITE, Color.WHITE, Color(0.10, 0.08, 0.22),
		Color(0.06, 0.04, 0.16), Color(0.82, 0.76, 1.0, 0.90)
	)
	space.uses_procedural_scenery = true
	space.obstacle_style = "space_galaxy"
	space.show_clouds = false
	space.ambient_particle_style = "cosmic_dust"
	space.ambient_distant_birds = false
	space.dynamic_event_style = "shooting_stars"
	_add_world(space)

	_add_world(_make_themed_world(
		"ancient_egypt", "Ancient Egypt", "ANCIENT EGYPT  •  SUNLIT DUNES", 130,
		WeatherType.SUNNY,
		Color(0.16, 0.56, 0.88), Color(0.52, 0.78, 0.94), Color(0.98, 0.88, 0.64), Color(0.96, 0.82, 0.52),
		"sun", Color(1.0, 0.94, 0.64), Color(1.0, 0.82, 0.36, 0.48), false,
		Color(1.0, 0.88, 0.66), Color(0.98, 0.86, 0.62), Color(0.98, 0.84, 0.56), Color(0.78, 0.54, 0.22),
		Color(0.76, 0.58, 0.28), Color(1.0, 0.90, 0.58, 0.72)
	))
	_add_world(_make_themed_world(
		"magical_candy_world", "Magical Candy World", "CANDY WORLD  •  SUGAR SKIES", 165,
		WeatherType.SUNNY,
		Color(0.98, 0.56, 0.80), Color(1.0, 0.76, 0.88), Color(0.98, 0.94, 0.82), Color(0.94, 0.96, 0.88),
		"sun", Color(1.0, 0.96, 0.82), Color(1.0, 0.76, 0.90, 0.46), false,
		Color(1.0, 0.84, 0.94), Color(1.0, 0.88, 0.94), Color(1.0, 0.86, 0.92), Color(0.86, 0.46, 0.64),
		Color(0.86, 0.56, 0.74), Color(1.0, 0.82, 0.94, 0.82)
	))
	_add_world(_make_themed_world(
		"haunted_halloween", "Haunted Halloween", "HAUNTED HALLOWEEN  •  TWILIGHT FLIGHT", 200,
		WeatherType.FOGGY,
		Color(0.09, 0.05, 0.18), Color(0.24, 0.12, 0.32), Color(0.46, 0.24, 0.34), Color(0.24, 0.18, 0.26),
		"moon", Color(1.0, 0.88, 0.58), Color(1.0, 0.62, 0.24, 0.42), true,
		Color(0.58, 0.46, 0.68), Color(0.52, 0.48, 0.58), Color(0.54, 0.46, 0.52), Color(0.26, 0.18, 0.24),
		Color(0.26, 0.22, 0.30), Color(1.0, 0.64, 0.22, 0.78)
	))
	_add_world(_make_themed_world(
		"cloud_kingdom", "Cloud Kingdom", "CLOUD KINGDOM  •  CELESTIAL PEAKS", 250,
		WeatherType.SUNNY,
		Color(0.18, 0.66, 0.98), Color(0.56, 0.86, 1.0), Color(0.94, 0.98, 1.0), Color(1.0, 0.98, 0.92),
		"sun", Color(1.0, 0.99, 0.88), Color(1.0, 0.96, 0.72, 0.48), false,
		Color(0.92, 0.96, 1.0), Color(0.90, 0.96, 1.0), Color(0.94, 0.98, 1.0), Color(0.76, 0.84, 0.92),
		Color(0.74, 0.86, 0.94), Color(1.0, 0.96, 0.74, 0.82)
	))


func _make_themed_world(
	id: String,
	display: String,
	sub: String,
	unlock_req: int,
	def_weather: int,
	sky_top: Color,
	sky_mid: Color,
	sky_hor: Color,
	sky_haze: Color,
	cel_type: String,
	cel_col: Color,
	cel_glow: Color,
	stars: bool,
	far_tint: Color,
	seg_tint: Color,
	gnd_tint: Color,
	soil_col: Color,
	mid_base: Color,
	part_col: Color
) -> WorldEnvironmentConfig:
	var cfg := WorldEnvironmentConfig.new()
	cfg.world_id = id
	cfg.display_name = display
	cfg.subtitle = sub
	cfg.unlock_score_req = unlock_req
	cfg.unlock_description = "Reach Score %d to unlock" % unlock_req
	cfg.default_weather = def_weather
	cfg.allowed_weathers = PackedInt32Array([
		WeatherType.SUNNY, WeatherType.CLOUDY, WeatherType.WINDY,
		WeatherType.RAINY, WeatherType.FOGGY, WeatherType.SNOWY,
		WeatherType.STORMY, WeatherType.NIGHTTIME
	])
	cfg.sky_top_color = sky_top
	cfg.sky_mid_color = sky_mid
	cfg.sky_horizon_color = sky_hor
	cfg.sky_ground_haze_color = sky_haze
	cfg.celestial_type = cel_type
	cfg.celestial_color = cel_col
	cfg.celestial_glow_color = cel_glow
	cfg.show_stars = stars
	cfg.far_mountain_paths = PackedStringArray([
		"res://assets/backgrounds/emerald_far_mountains_a.png",
		"res://assets/backgrounds/emerald_far_mountains_b.png",
	])
	cfg.far_y_offsets = PackedFloat32Array([165.0, 0.0])
	cfg.far_y_offset = 275.0
	cfg.far_scale = 0.95
	cfg.far_mountain_tint = far_tint
	cfg.landmark_paths = PackedStringArray([
		"res://assets/environments/floating_island_emerald.png",
	])
	cfg.landmark_tint = far_tint
	cfg.segment_paths = PackedStringArray([
		"res://assets/backgrounds/green_valley_hills.png",
		"res://assets/backgrounds/emerald_seg_waterfall.png",
		"res://assets/backgrounds/emerald_seg_windmill.png",
		"res://assets/backgrounds/emerald_seg_bridge.png",
	])
	cfg.segment_weights = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
	cfg.segment_y_offsets = PackedFloat32Array([0.0, 95.0, -10.0, 255.0])
	cfg.segment_tint = seg_tint
	cfg.midground_base_color = mid_base
	cfg.cloud_paths = PackedStringArray([
		"res://assets/environments/cloud_puff_1.png",
		"res://assets/environments/cloud_puff_2.png",
		"res://assets/environments/cloud_puff_3.png",
	])
	cfg.cloud_tint = Color(1.0, 1.0, 1.0, 0.92) if not stars else Color(0.68, 0.74, 0.92, 0.62)
	cfg.ground_path = "res://assets/backgrounds/green_valley_ground_strip.png"
	cfg.ground_tint = gnd_tint
	cfg.ground_soil_color = soil_col
	cfg.ambient_particle_color = part_col
	cfg.ambient_distant_birds = not stars
	cfg.music_path = "res://assets/audio/green_valley_theme.ogg"
	return cfg


func _add_world(cfg: WorldEnvironmentConfig) -> void:
	_worlds.append(cfg)
	_worlds_by_id[cfg.world_id] = cfg


func get_all_worlds() -> Array[WorldEnvironmentConfig]:
	return _worlds.duplicate()


func get_world(world_id: String) -> WorldEnvironmentConfig:
	if _worlds_by_id.has(world_id):
		return _worlds_by_id[world_id] as WorldEnvironmentConfig
	return _worlds[0]


func get_current_world() -> WorldEnvironmentConfig:
	return get_world(current_world_id)


func is_world_unlocked(world_id: String) -> bool:
	if world_id == "emerald_valley":
		return true
	var cfg := get_world(world_id)
	if SaveManager != null:
		if SaveManager.get_unlocked_worlds().has(world_id):
			return true
		if SaveManager.get_personal_best() >= cfg.unlock_score_req:
			return true
	return cfg.unlock_score_req <= 0


func unlock_world(world_id: String) -> void:
	if not _worlds_by_id.has(world_id):
		return
	if SaveManager != null:
		SaveManager.unlock_world(world_id)


func select_world(world_id: String, force_allow_locked: bool = false) -> bool:
	if not _worlds_by_id.has(world_id):
		return false
	if not force_allow_locked and not is_world_unlocked(world_id):
		return false
	current_world_id = world_id
	var cfg := get_current_world()
	current_weather = cfg.default_weather
	if SaveManager != null:
		SaveManager.set_selected_world_id(world_id)
	world_changed.emit(cfg)
	weather_changed.emit(current_weather)
	return true


func set_weather(weather: int) -> void:
	var clamped := clampi(weather, WeatherType.SUNNY, WeatherType.NIGHTTIME)
	if current_weather == clamped:
		return
	current_weather = clamped
	weather_changed.emit(current_weather)


func cycle_weather() -> int:
	var next_w := (current_weather + 1) % (WeatherType.NIGHTTIME + 1)
	set_weather(next_w)
	return current_weather


func get_weather_name(weather: int = -1) -> String:
	var w := current_weather if weather < 0 else weather
	return str(WEATHER_NAMES.get(w, "Sunny"))


func get_world_description(world_id: String) -> String:
	match world_id:
		"emerald_valley":
			return "Rolling green hills, waterfalls, spinning windmills & wooden archways."
		"tropical_paradise":
			return "Turquoise ocean waves, swaying palms, pirate ships & bamboo gates."
		"frozen_kingdom":
			return "Snowy peaks, ice castles, glowing aurora skies & glacial icicles."
		"neon_cyber_city":
			return "Midnight skyscrapers, holo billboards, flying drones & laser gates."
		"sunset_kingdom":
			return "Golden twilight castles, floating islands & glowing lantern towers."
		"space_galaxy":
			return "Cosmic nebula, ringed planets, shooting stars & orbital pillars."
		_:
			return "Explore a scenic Skyward realm with unique skies & weather."


func get_world_grade_color(world_id: String) -> Color:
	# The 6 core worlds use bespoke multi-layer scenery and atmospheres instead of flat color filters.
	match world_id:
		"emerald_valley", "tropical_paradise", "frozen_kingdom", "neon_cyber_city", "sunset_kingdom", "space_galaxy":
			return Color(0.0, 0.0, 0.0, 0.0)
		_:
			return Color(0.0, 0.0, 0.0, 0.0)


func notify_environment_reset() -> void:
	environment_reset.emit()
