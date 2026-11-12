class_name WorldEnvironmentConfig
extends Resource
## Data-driven configuration for a multi-layer parallax world in Skyward Feather Quest.

@export var world_id: String = "emerald_valley"
@export var display_name: String = "Emerald Valley"
@export var subtitle: String = "CLASSIC FLIGHT"
@export var unlock_score_req: int = 0
@export var unlock_description: String = "Unlocked by default"
@export var default_weather: int = 0
@export var allowed_weathers: PackedInt32Array = PackedInt32Array([0, 1, 2, 5, 7])
@export var uses_procedural_scenery: bool = false
@export var obstacle_style: String = "emerald_valley"
@export var show_clouds: bool = true
@export var dynamic_event_style: String = "bird_flock"

@export_group("Layer 1 - Sky & Atmosphere")
@export var sky_top_color: Color = Color(0.07, 0.62, 0.96, 1.0)
@export var sky_mid_color: Color = Color(0.32, 0.80, 0.98, 1.0)
@export var sky_horizon_color: Color = Color(0.84, 0.96, 0.90, 1.0)
@export var sky_ground_haze_color: Color = Color(0.95, 0.96, 0.82, 1.0)
@export var celestial_type: String = "sun" # "sun", "moon", "none"
@export var celestial_color: Color = Color(1.0, 0.97, 0.78, 1.0)
@export var celestial_glow_color: Color = Color(1.0, 0.92, 0.55, 0.42)
@export var show_stars: bool = false

@export_group("Layer 2 - Distant Scenery")
@export var far_mountain_paths: PackedStringArray = PackedStringArray()
@export var far_y_offsets: PackedFloat32Array = PackedFloat32Array()
@export var far_mountain_tint: Color = Color(1.0, 1.0, 1.0, 0.94)
@export var far_scroll_factor: float = 0.08
@export var far_y_offset: float = 275.0
@export var far_scale: float = 0.95

@export var landmark_paths: PackedStringArray = PackedStringArray()
@export var landmark_tint: Color = Color(0.94, 0.98, 1.0, 0.9)
@export var landmark_scroll_factor: float = 0.15

@export_group("Layer 3 - Midground Streaming Segments")
@export var segment_paths: PackedStringArray = PackedStringArray()
@export var segment_weights: PackedFloat32Array = PackedFloat32Array()
@export var segment_y_offsets: PackedFloat32Array = PackedFloat32Array()
@export var segment_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var midground_scroll_factor: float = 0.28
@export var midground_y_offset: float = -40.0
@export var midground_scale: float = 1.05
@export var midground_base_color: Color = Color(0.18, 0.60, 0.26, 1.0)
@export var recent_history_size: int = 2

@export_group("Independent Clouds")
@export var cloud_paths: PackedStringArray = PackedStringArray()
@export var cloud_tint: Color = Color(1.0, 1.0, 1.0, 0.95)
@export var cloud_count: int = 7
@export var cloud_speed_min: float = 0.05
@export var cloud_speed_max: float = 0.15

@export_group("Layer 4 - Foreground Ground & Ambient")
@export var ground_path: String = "res://assets/backgrounds/green_valley_ground_strip.png"
@export var ground_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var ground_soil_color: Color = Color(0.76, 0.39, 0.17, 1.0)
@export var ground_scroll_factor: float = 1.0
@export var ambient_particle_style: String = "leaves"
@export var ambient_particle_color: Color = Color(0.68, 0.94, 0.42, 0.78)
@export var ambient_distant_birds: bool = true

@export_group("Audio")
@export var music_path: String = "res://assets/audio/green_valley_theme.ogg"
@export var ambient_audio_path: String = ""
