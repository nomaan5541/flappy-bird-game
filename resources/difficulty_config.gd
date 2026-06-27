class_name DifficultyConfig
extends Resource
## Designer-tunable physics, obstacle spacing, and difficulty progression parameters.

@export_group("Bird Physics")
@export var gravity: float = 1520.0
@export var flap_impulse: float = -540.0
@export var max_fall_speed: float = 760.0

@export_group("Obstacle Speed")
@export var base_scroll_speed: float = 245.0
@export var max_scroll_speed: float = 385.0
@export var speed_increase_per_point: float = 3.2

@export_group("Obstacle Gap & Fairness")
@export var base_gap_height: float = 255.0
@export var min_gap_height: float = 185.0
@export var gap_shrink_per_point: float = 1.6
@export var min_gap_center_y: float = 265.0
@export var max_gap_center_y: float = 835.0
@export var max_vertical_step: float = 245.0

@export_group("Spawn Timing & Spacing")
@export var base_spawn_interval: float = 1.72
@export var min_spawn_interval: float = 1.24
@export var spawn_interval_shrink_per_point: float = 0.011
@export var min_horizontal_spacing: float = 355.0
@export var max_horizontal_spacing: float = 455.0
@export var spacing_variation: float = 22.0
@export var coin_spawn_chance: float = 0.55


func get_scroll_speed(score: int) -> float:
	return minf(max_scroll_speed, base_scroll_speed + float(score) * speed_increase_per_point)


func get_gap_height(score: int) -> float:
	return maxf(min_gap_height, base_gap_height - float(score) * gap_shrink_per_point)


func get_spawn_interval(score: int) -> float:
	return maxf(min_spawn_interval, base_spawn_interval - float(score) * spawn_interval_shrink_per_point)


func get_horizontal_spacing(score: int) -> float:
	var ideal := get_scroll_speed(score) * get_spawn_interval(score)
	return clampf(ideal, min_horizontal_spacing, max_horizontal_spacing)

