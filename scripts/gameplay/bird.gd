class_name Bird
extends CharacterBody2D
## Player bird controller with smooth gravity, one-touch flap impulse, rotation,
## unique per-bird visual sprites, spritesheet animation, lively showcase idle,
## and the full 8-bird configurable ability state machine & VFX suite.

enum AbilityState {
	UNAVAILABLE,
	READY,
	ACTIVATING,
	ACTIVE,
	ENDING,
	COOLDOWN,
	USED,
}

signal died
signal ability_hud_updated(info: Dictionary)
signal ability_triggered(popup_text: String, popup_color: Color)
signal phoenix_revival_started(safe_y: float)
signal phoenix_revival_completed
signal frost_intensity_changed(intensity: float)
signal powerups_hud_updated(info: Dictionary)
signal time_attack_hit(from_ground: bool)

const SHEET_PATH := "res://assets/birds/sky_robin_flap_5x5.png"
const FRAME_WIDTH := 492
const FRAME_HEIGHT := 492
const GRID_COLS := 5
const TOTAL_FRAMES := 25

static var _sprite_frames_cache: Dictionary = {}

@export var gravity: float = 1520.0
@export var flap_impulse: float = -540.0
@export var max_fall_speed: float = 760.0
@export var ceiling_y: float = 40.0
@export var ground_limit_y: float = 1112.0

var is_flying: bool = false
var is_dead: bool = false
var is_showcase_mode: bool = false

# Active bird identity & ability state machine
var active_bird_id: String = "sky_robin"
var active_ability_id: String = "balanced_flight"
var active_ability_name: String = "Balanced Flight"
var active_ability_type: String = "PASSIVE"
var active_bird_icon_path: String = "res://assets/birds/sky_robin.png"
var active_accent_color: Color = Color(0.22, 0.78, 0.76)

var ability_state: AbilityState = AbilityState.UNAVAILABLE
var ability_active_timer: float = 0.0
var ability_max_duration: float = 0.0
var ability_cooldown_timer: float = 0.0
var ability_max_cooldown: float = 0.0

# In-run collectible power-ups (independent of bird ability)
var pu_shield_active: bool = false
var pu_magnet_timer: float = 0.0
var pu_slowmo_timer: float = 0.0
var pu_2x_coin_timer: float = 0.0
var _pu_hud_sync_timer: float = 0.0

# Equipped cosmetics
var active_hat_id: String = "none"
var _hat_base_offset: Vector2 = Vector2(0.0, -34.0)
var _hat_base_scale: float = 0.46
var _hat_is_floating: bool = false
var _hat_bounce_y: float = 0.0
var _hat_bounce_vel: float = 0.0
var active_trail_id: String = "none"
var _trail_colors: Array = []
var _trail_ribbon_points: PackedVector2Array = PackedVector2Array()
var _trail_ribbon_timer: float = 0.0

var post_hit_grace_timer: float = 0.0
var _phoenix_used: bool = false
var _phoenix_revive_timer: float = 0.0
var _phoenix_safe_y: float = 520.0
var _ghost_reform_timer: float = 0.0
var _ghost_safety_extend_used: float = 0.0
var _afterimage_timer: float = 0.0
var _magnet_pulse_phase: float = 0.0
var _coin_aura_orbit_phase: float = 0.0
var _frost_overlay_alpha: float = 0.0

# Optional callback provided by gameplay.gd: func(pos: Vector2) -> Dictionary {"overlapping": bool, "gap_y": float}
var obstacle_safety_checker: Callable

var _config: AbilityEconomyConfig
var _base_gravity: float = 1520.0
var _hover_time: float = 0.0
var _hover_origin_y: float = 540.0
var _flap_boost_timer: float = 0.0
var _blink_timer: float = 2.6
var _blink_duration: float = 0.0
var _playful_timer: float = 4.2
var _ambient_feather_timer: float = 1.6
var _hop_offset_y: float = 0.0
var _hop_vel_y: float = 0.0
var _using_spritesheet: bool = true
var _visual_base_scale: Vector2 = Vector2(0.26, 0.26)
var _hud_sync_timer: float = 0.0
var _flap_base_fps: float = 14.0
var _flap_boost_fps: float = 20.0
var _reaction_tint: Color = Color.WHITE
var _reaction_tint_timer: float = 0.0
var _death_spin_speed: float = 0.0
var _death_landed: bool = false
var _squash_tween: Tween

var _custom_sprite: Sprite2D
var _hat_sprite: Sprite2D
var _accessory_sprite: Sprite2D
var _trail_particles: CPUParticles2D
var _trail_ribbon: Line2D
var _aura_ring: Line2D
var _hex_shield: Line2D
var _magnet_ring: Line2D
var _burst_ring: Line2D
var _coin_aura_nodes: Array[Polygon2D] = []
var _ability_particles: CPUParticles2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var feather_particles: CPUParticles2D = $FeatherParticles


func _ready() -> void:
	_config = AbilityEconomyConfig.load_default()
	_hover_origin_y = position.y
	_base_gravity = gravity
	_setup_visual_layers()
	apply_selected_cosmetic()
	if _using_spritesheet and sprite != null:
		sprite.play("flap")


func _setup_visual_layers() -> void:
	_custom_sprite = Sprite2D.new()
	_custom_sprite.name = "CustomBirdSprite"
	_custom_sprite.visible = false
	_custom_sprite.scale = Vector2(0.27, 0.27)
	add_child(_custom_sprite)

	# Equipped cosmetic hat sprite synced to bird head & rotation
	_hat_sprite = Sprite2D.new()
	_hat_sprite.name = "CosmeticHatSprite"
	_hat_sprite.visible = false
	_hat_sprite.z_index = 5
	add_child(_hat_sprite)

	# Equipped cosmetic accessory sprite synced to bird body
	_accessory_sprite = Sprite2D.new()
	_accessory_sprite.name = "CosmeticAccessorySprite"
	_accessory_sprite.visible = false
	_accessory_sprite.z_index = 4
	add_child(_accessory_sprite)

	# Equipped cosmetic trail particles
	_trail_particles = CPUParticles2D.new()
	_trail_particles.name = "CosmeticTrailParticles"
	_trail_particles.emitting = false
	_trail_particles.amount = 24
	_trail_particles.lifetime = 0.65
	_trail_particles.local_coords = false
	_trail_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail_particles.emission_sphere_radius = 12.0
	_trail_particles.direction = Vector2(-1.0, 0.0)
	_trail_particles.spread = 28.0
	_trail_particles.gravity = Vector2(-40.0, 10.0)
	_trail_particles.initial_velocity_min = 70.0
	_trail_particles.initial_velocity_max = 140.0
	_trail_particles.scale_amount_min = 4.0
	_trail_particles.scale_amount_max = 9.0
	_trail_particles.z_index = -1
	add_child(_trail_particles)

	# Rainbow ribbon trail (world-space top_level Line2D)
	_trail_ribbon = Line2D.new()
	_trail_ribbon.name = "RainbowTrailRibbon"
	_trail_ribbon.top_level = true
	_trail_ribbon.width = 16.0
	_trail_ribbon.joint_mode = Line2D.LINE_JOINT_ROUND
	_trail_ribbon.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_ribbon.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_ribbon.z_index = 11
	_trail_ribbon.visible = false
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.28, 0.34, 0.88),
		Color(1.0, 0.68, 0.16, 0.85),
		Color(1.0, 0.94, 0.24, 0.80),
		Color(0.24, 0.90, 0.46, 0.70),
		Color(0.24, 0.72, 1.0, 0.45),
		Color(0.72, 0.36, 1.0, 0.0),
	])
	_trail_ribbon.gradient = grad
	add_child(_trail_ribbon)

	# Generic circular aura ring (Dash / Ghost / Coin Aura / Frost / Phoenix / 2x Coin)
	_aura_ring = _make_ring_line("AbilityAuraRing", 28, 52.0, 5.0)
	add_child(_aura_ring)

	# Neon Jay hexagonal Aegis Shield / Power-Up Shield bubble
	_hex_shield = _make_ring_line("HexShieldRing", 6, 56.0, 6.0)
	add_child(_hex_shield)

	# Starling / Power-Up pulsing Coin Magnet ring
	_magnet_ring = _make_ring_line("MagnetPulseRing", 32, 70.0, 4.0)
	add_child(_magnet_ring)

	# One-shot expanding shockwave burst ring (Dash, Shield, Frost, Phoenix, Magnet)
	_burst_ring = _make_ring_line("AbilityBurstRing", 28, 42.0, 7.0)
	add_child(_burst_ring)

	# Golden Finch / 2x Coin orbiting mini coin diamonds
	for i in range(4):
		var gem := Polygon2D.new()
		gem.name = "CoinAuraOrb_%d" % i
		gem.polygon = PackedVector2Array([
			Vector2(0, -9), Vector2(7, 0), Vector2(0, 9), Vector2(-7, 0)
		])
		gem.color = Color(1.0, 0.88, 0.22, 0.95)
		gem.visible = false
		gem.z_index = 4
		add_child(gem)
		_coin_aura_nodes.append(gem)

	# Dedicated continuous ability particle emitter (wind streaks, sparks, embers, snow, gold dust, shadow mist)
	_ability_particles = CPUParticles2D.new()
	_ability_particles.name = "AbilityParticles"
	_ability_particles.emitting = false
	_ability_particles.amount = 16
	_ability_particles.lifetime = 0.55
	_ability_particles.one_shot = false
	_ability_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_ability_particles.emission_sphere_radius = 28.0
	_ability_particles.direction = Vector2(-1.0, 0.0)
	_ability_particles.spread = 45.0
	_ability_particles.gravity = Vector2(0.0, 40.0)
	_ability_particles.initial_velocity_min = 60.0
	_ability_particles.initial_velocity_max = 150.0
	_ability_particles.scale_amount_min = 4.0
	_ability_particles.scale_amount_max = 8.5
	_ability_particles.z_index = 3
	add_child(_ability_particles)


func _make_ring_line(node_name: String, segments: int, radius: float, width: float) -> Line2D:
	var line := Line2D.new()
	line.name = node_name
	line.width = width
	line.closed = true
	line.visible = false
	line.z_index = 3
	var pts := PackedVector2Array()
	for i in range(segments):
		var ang := (float(i) / float(segments)) * TAU
		pts.append(Vector2(cos(ang) * radius, sin(ang) * radius))
	line.points = pts
	return line


func apply_selected_cosmetic() -> void:
	if SaveManager == null:
		return
	_config = SaveManager.get_economy_config()
	var data := SaveManager.get_selected_bird_data()
	active_bird_id = str(data.get("id", "sky_robin"))
	active_ability_id = str(data.get("ability_id", "balanced_flight"))
	active_ability_name = str(data.get("ability_name", "Balanced Flight"))
	active_ability_type = str(data.get("ability_type", "PASSIVE"))
	active_bird_icon_path = str(data.get("icon_path", "res://assets/birds/sky_robin.png"))
	active_accent_color = data.get("accent_color", Color(0.22, 0.78, 0.76))
	_flap_base_fps = float(data.get("flap_fps", 14.0))
	_flap_boost_fps = float(data.get("flap_boost_fps", 20.0))

	var sheet_path := str(data.get("sheet_path", ""))
	_using_spritesheet = bool(data.get("use_spritesheet", false)) and not sheet_path.is_empty() and ResourceLoader.exists(sheet_path)

	var vscale := float(data.get("visual_scale", 0.27))
	_visual_base_scale = Vector2(vscale, vscale)

	if _using_spritesheet:
		_setup_animations_for_bird(data)
		if sprite != null:
			sprite.visible = true
			sprite.modulate = data.get("tint", Color.WHITE)
			sprite.scale = _visual_base_scale
			sprite.play("flap")
			sprite.speed_scale = 0.88 if is_showcase_mode else 1.0
		if _custom_sprite != null:
			_custom_sprite.visible = false
	else:
		if _custom_sprite != null and ResourceLoader.exists(active_bird_icon_path):
			_custom_sprite.texture = load(active_bird_icon_path)
			_custom_sprite.scale = _visual_base_scale
			_custom_sprite.modulate = data.get("tint", Color.WHITE)
			_custom_sprite.visible = true
		if sprite != null:
			sprite.visible = false

	if feather_particles != null:
		feather_particles.color = data.get("feather_color", Color(0.25, 0.84, 0.82, 0.92))

	_apply_equipped_hat_and_trail()
	_reset_ability_for_run()


func _apply_equipped_hat_and_trail() -> void:
	if SaveManager == null:
		return
	var hat_data := SaveManager.get_selected_hat_data()
	active_hat_id = str(hat_data.get("id", "none"))
	_hat_base_offset = hat_data.get("offset", Vector2(0.0, -34.0))
	_hat_base_scale = float(hat_data.get("scale", 0.46))
	_hat_is_floating = bool(hat_data.get("is_floating", false))
	var hat_icon := str(hat_data.get("icon_path", ""))
	if _hat_sprite != null:
		if active_hat_id != "none" and not hat_icon.is_empty() and ResourceLoader.exists(hat_icon):
			_hat_sprite.texture = load(hat_icon)
			_hat_sprite.position = _hat_base_offset
			_hat_sprite.scale = Vector2(_hat_base_scale, _hat_base_scale)
			_hat_sprite.visible = true
		else:
			_hat_sprite.visible = false

	var trail_data := SaveManager.get_selected_trail_data()
	active_trail_id = str(trail_data.get("id", "none"))
	_trail_colors = trail_data.get("colors", [])
	_configure_cosmetic_trail()

	if _accessory_sprite != null:
		var acc_data := SaveManager.get_selected_accessory_data()
		var acc_id := str(acc_data.get("id", "none"))
		var acc_icon := str(acc_data.get("icon_path", ""))
		if acc_id != "none" and not acc_icon.is_empty() and ResourceLoader.exists(acc_icon):
			_accessory_sprite.texture = load(acc_icon)
			_accessory_sprite.position = acc_data.get("offset", Vector2(10.0, 12.0))
			var acc_sc := float(acc_data.get("scale", 0.34))
			_accessory_sprite.scale = Vector2(acc_sc, acc_sc)
			_accessory_sprite.visible = true
		else:
			_accessory_sprite.visible = false


func _configure_cosmetic_trail() -> void:
	if _trail_particles == null or _trail_ribbon == null:
		return
	_trail_ribbon_points.clear()
	_trail_ribbon.clear_points()
	_trail_ribbon.visible = false
	_trail_particles.emitting = false

	if active_trail_id == "none":
		return

	match active_trail_id:
		"emerald_leaves":
			_trail_particles.color = Color(0.28, 0.88, 0.42, 0.92)
			_trail_particles.amount = 24
			_trail_particles.lifetime = 0.78
			_trail_particles.gravity = Vector2(-38.0, 26.0)
			_trail_particles.scale_amount_min = 4.5
			_trail_particles.scale_amount_max = 9.0
		"bubble":
			_trail_particles.color = Color(0.55, 0.92, 1.0, 0.85)
			_trail_particles.amount = 22
			_trail_particles.lifetime = 0.72
			_trail_particles.gravity = Vector2(-35.0, -45.0)
			_trail_particles.scale_amount_min = 5.0
			_trail_particles.scale_amount_max = 11.0
		"frost_crystals":
			_trail_particles.color = Color(0.72, 0.95, 1.0, 0.94)
			_trail_particles.amount = 26
			_trail_particles.lifetime = 0.74
			_trail_particles.gravity = Vector2(-42.0, 22.0)
			_trail_particles.scale_amount_min = 4.0
			_trail_particles.scale_amount_max = 8.5
		"fire":
			_trail_particles.color = Color(1.0, 0.52, 0.12, 0.95)
			_trail_particles.amount = 28
			_trail_particles.lifetime = 0.50
			_trail_particles.gravity = Vector2(-60.0, -25.0)
			_trail_particles.scale_amount_min = 4.5
			_trail_particles.scale_amount_max = 9.5
		"electric_bolts":
			_trail_particles.color = Color(0.22, 0.96, 1.0, 0.96)
			_trail_particles.amount = 26
			_trail_particles.lifetime = 0.42
			_trail_particles.gravity = Vector2(-70.0, 0.0)
			_trail_particles.scale_amount_min = 3.5
			_trail_particles.scale_amount_max = 7.5
			_set_ribbon_gradient([
				Color(0.18, 0.98, 1.0, 0.92),
				Color(0.46, 0.56, 1.0, 0.80),
				Color(0.84, 0.34, 1.0, 0.0),
			], 12.0)
		"sakura_petals":
			_trail_particles.color = Color(1.0, 0.68, 0.84, 0.94)
			_trail_particles.amount = 26
			_trail_particles.lifetime = 0.82
			_trail_particles.gravity = Vector2(-32.0, 20.0)
			_trail_particles.scale_amount_min = 5.0
			_trail_particles.scale_amount_max = 9.5
		"starlight":
			_trail_particles.color = Color(0.96, 0.80, 1.0, 0.95)
			_trail_particles.amount = 26
			_trail_particles.lifetime = 0.65
			_trail_particles.gravity = Vector2(-45.0, 12.0)
			_trail_particles.scale_amount_min = 4.0
			_trail_particles.scale_amount_max = 8.5
		"rainbow":
			_trail_particles.color = Color(1.0, 0.88, 0.35, 0.90)
			_trail_particles.amount = 16
			_trail_particles.lifetime = 0.45
			_trail_particles.gravity = Vector2(-40.0, 0.0)
			_trail_particles.scale_amount_min = 3.5
			_trail_particles.scale_amount_max = 7.0
			_set_ribbon_gradient([
				Color(1.0, 0.28, 0.34, 0.88),
				Color(1.0, 0.68, 0.16, 0.85),
				Color(1.0, 0.94, 0.24, 0.80),
				Color(0.24, 0.90, 0.46, 0.70),
				Color(0.24, 0.72, 1.0, 0.45),
				Color(0.72, 0.36, 1.0, 0.0),
			], 16.0)
		"aurora_ribbon":
			_trail_particles.color = Color(0.24, 0.96, 0.78, 0.92)
			_trail_particles.amount = 20
			_trail_particles.lifetime = 0.56
			_trail_particles.gravity = Vector2(-38.0, -8.0)
			_trail_particles.scale_amount_min = 4.0
			_trail_particles.scale_amount_max = 8.0
			_set_ribbon_gradient([
				Color(0.18, 0.98, 0.78, 0.90),
				Color(0.22, 0.78, 1.0, 0.82),
				Color(0.62, 0.38, 1.0, 0.58),
				Color(1.0, 0.46, 0.84, 0.0),
			], 18.0)


func _set_ribbon_gradient(cols: Array, width_px: float) -> void:
	if _trail_ribbon == null or cols.is_empty():
		return
	_trail_ribbon.width = width_px
	var grad := Gradient.new()
	var offs := PackedFloat32Array()
	var pcols := PackedColorArray()
	var count := cols.size()
	for i in range(count):
		offs.append(float(i) / maxf(1.0, float(count - 1)))
		pcols.append(cols[i])
	grad.offsets = offs
	grad.colors = pcols
	_trail_ribbon.gradient = grad


func _reset_ability_for_run() -> void:
	_config = SaveManager.get_economy_config() if SaveManager != null else AbilityEconomyConfig.load_default()
	ability_active_timer = 0.0
	ability_cooldown_timer = 0.0
	ability_max_duration = _config.get_ability_duration(active_ability_id)
	ability_max_cooldown = _config.get_ability_cooldown(active_ability_id)
	pu_shield_active = false
	pu_magnet_timer = 0.0
	pu_slowmo_timer = 0.0
	pu_2x_coin_timer = 0.0
	post_hit_grace_timer = 0.0
	_phoenix_used = false
	_phoenix_revive_timer = 0.0
	_ghost_reform_timer = 0.0
	_ghost_safety_extend_used = 0.0
	_frost_overlay_alpha = 0.0
	frost_intensity_changed.emit(0.0)

	# Sky Robin is the standard balanced reference bird (1.0x gravity, no active ability)
	gravity = _base_gravity

	if active_ability_type == "PASSIVE":
		ability_state = AbilityState.UNAVAILABLE
	else:
		ability_state = AbilityState.READY

	_stop_ability_particles()
	_update_ability_visuals(0.0)
	emit_ability_hud_state()
	emit_powerups_hud_state()


# --- Gameplay Queries ---

func is_ability_active(ability_id_check: String = "") -> bool:
	if ability_state != AbilityState.ACTIVE:
		return false
	if ability_id_check.is_empty():
		return true
	return active_ability_id == ability_id_check


func is_reviving() -> bool:
	return active_ability_id == "phoenix_revival" and ability_state == AbilityState.ACTIVATING


func is_dashing() -> bool:
	return active_ability_id == "feather_dash" and ability_state == AbilityState.ACTIVE


func is_ghost_phasing() -> bool:
	return active_ability_id == "ghost_phase" and (ability_state == AbilityState.ACTIVE or ability_state == AbilityState.ENDING)


func is_chill_breeze_active() -> bool:
	return (active_ability_id == "chill_breeze" and ability_state == AbilityState.ACTIVE) or pu_slowmo_timer > 0.0


func get_coin_magnet_radius() -> float:
	if (active_ability_id == "coin_magnet" and ability_state == AbilityState.ACTIVE) or pu_magnet_timer > 0.0:
		return _config.coin_magnet_radius
	return 0.0


func get_coin_magnet_pull_speed() -> float:
	return _config.coin_magnet_pull_speed


func get_coin_value_multiplier() -> int:
	var mult := 1
	if active_ability_id == "coin_aura" and ability_state == AbilityState.ACTIVE:
		mult *= maxi(1, _config.coin_aura_multiplier)
	if pu_2x_coin_timer > 0.0:
		mult *= 2
	return mult


func get_scroll_speed_multiplier() -> float:
	if is_reviving():
		return 0.18
	if is_dashing():
		return _config.dash_speed_multiplier
	if is_chill_breeze_active():
		return 0.60
	return 1.0


func grant_powerup(pu_type: String) -> void:
	if is_dead:
		return
	match pu_type:
		"shield":
			pu_shield_active = true
			_play_activation_pose(Vector2(1.16, 1.16), 0.0, 0.16)
			_trigger_burst_ring(Color(0.22, 0.96, 1.0, 0.95), 2.5, 0.32)
			_spawn_burst(12)
			if AudioManager != null:
				AudioManager.play_ability_shield()
			ability_triggered.emit("SHIELD ORB!", Color(0.24, 0.96, 1.0))
		"magnet":
			pu_magnet_timer = 8.0
			_magnet_pulse_phase = 0.0
			_play_activation_pose(Vector2(1.15, 1.15), 0.0, 0.15)
			_trigger_burst_ring(Color(0.94, 0.36, 0.98, 0.95), 3.0, 0.36)
			_spawn_burst(12)
			if AudioManager != null:
				AudioManager.play_ability_magnet()
			ability_triggered.emit("MAGNET 8s!", Color(0.94, 0.44, 1.0))
		"slowmo":
			pu_slowmo_timer = 5.0
			_play_activation_pose(Vector2(1.18, 1.10), 0.0, 0.16)
			_trigger_burst_ring(Color(0.56, 0.92, 1.0, 0.95), 3.4, 0.44)
			_spawn_burst(14)
			if AudioManager != null:
				AudioManager.play_ability_frost()
			ability_triggered.emit("SLOW-MO 5s!", Color(0.54, 0.92, 1.0))
		"2x_coin":
			pu_2x_coin_timer = 10.0
			_play_activation_pose(Vector2(1.18, 1.12), 0.0, 0.16)
			_trigger_burst_ring(Color(1.0, 0.84, 0.20, 0.95), 2.8, 0.38)
			_spawn_burst(14)
			if AudioManager != null:
				AudioManager.play_ability_coin_aura()
			ability_triggered.emit("2x COINS 10s!", Color(1.0, 0.88, 0.24))
	_update_ability_visuals(0.0)
	emit_powerups_hud_state()


func emit_powerups_hud_state() -> void:
	powerups_hud_updated.emit({
		"shield": pu_shield_active,
		"magnet": pu_magnet_timer,
		"slowmo": pu_slowmo_timer,
		"2x_coin": pu_2x_coin_timer,
	})


func apply_time_attack_hit_recovery(from_ground: bool = false) -> void:
	post_hit_grace_timer = 1.5
	if from_ground:
		position.y = ground_limit_y - 68.0
		velocity.y = flap_impulse * 0.85
	else:
		velocity.y = flap_impulse * 0.52
	_play_squash_pop(Vector2(1.24, 0.78), 0.22)
	_reaction_tint = Color(1.0, 0.56, 0.48, 1.0)
	_reaction_tint_timer = 0.24
	_trigger_burst_ring(Color(1.0, 0.36, 0.28, 0.95), 2.8, 0.30)
	_spawn_burst(16)
	if AudioManager != null:
		AudioManager.play_hit()


func on_obstacle_passed() -> void:
	if SaveManager == null:
		return
	if is_dashing():
		SaveManager.record_ability_stat(active_bird_id, "dashObstacles", 1)
	elif is_ghost_phasing():
		SaveManager.record_ability_stat(active_bird_id, "ghostObstacles", 1)
	elif is_chill_breeze_active():
		SaveManager.record_ability_stat(active_bird_id, "chillObstacles", 1)


func on_coin_collected(amount_credited: int, was_magnetized: bool) -> void:
	if SaveManager == null:
		return
	if active_ability_id == "coin_aura" and ability_state == AbilityState.ACTIVE:
		SaveManager.record_ability_stat(active_bird_id, "auraCoins", amount_credited)
	if was_magnetized and active_ability_id == "coin_magnet":
		SaveManager.record_ability_stat(active_bird_id, "magnetCoins", 1)


# --- Unified Activation Entry Point (Button + E + Shift) ---

func try_activate_ability() -> bool:
	if is_dead or not is_flying or is_showcase_mode:
		return false
	if GameManager != null and GameManager.state != GameManager.GameState.PLAYING:
		return false
	if active_ability_type != "ACTIVE":
		return false
	if ability_state != AbilityState.READY:
		return false

	ability_state = AbilityState.ACTIVE
	ability_max_duration = _config.get_ability_duration(active_ability_id)
	ability_active_timer = ability_max_duration
	ability_max_cooldown = _config.get_ability_cooldown(active_ability_id)

	if SaveManager != null:
		SaveManager.record_ability_stat(active_bird_id, "activations", 1)
		SaveManager.record_ability_used()

	match active_ability_id:
		"feather_dash":
			velocity.y *= 0.25
			_play_activation_pose(Vector2(1.24, 0.80), deg_to_rad(10.0), 0.14)
			_trigger_burst_ring(Color(0.32, 0.86, 1.0, 0.95), 2.8, 0.34)
			_configure_ability_particles(Color(0.45, 0.88, 1.0, 0.92), 20, Vector2(-1.0, 0.0), 18.0, 260.0, 380.0, Vector2.ZERO)
			_spawn_burst(14)
			if AudioManager != null:
				AudioManager.play_ability_dash()
			ability_triggered.emit("FEATHER DASH!", Color(0.32, 0.88, 1.0))

		"aegis_shield":
			_play_activation_pose(Vector2(1.16, 1.16), 0.0, 0.16)
			_trigger_burst_ring(Color(0.20, 0.96, 1.0, 0.95), 2.4, 0.32)
			_configure_ability_particles(Color(0.30, 0.96, 1.0, 0.90), 14, Vector2(0.0, -1.0), 180.0, 55.0, 120.0, Vector2.ZERO)
			_spawn_burst(12)
			if AudioManager != null:
				AudioManager.play_ability_shield()
			ability_triggered.emit("SHIELD ACTIVATED!", Color(0.24, 0.96, 1.0))

		"ghost_phase":
			_ghost_safety_extend_used = 0.0
			_play_activation_pose(Vector2(1.18, 0.88), 0.0, 0.16)
			_trigger_burst_ring(Color(0.68, 0.38, 1.0, 0.95), 2.5, 0.36)
			_configure_ability_particles(Color(0.64, 0.34, 0.98, 0.82), 18, Vector2(-1.0, 0.0), 65.0, 45.0, 110.0, Vector2(0.0, -25.0))
			_spawn_burst(12)
			if AudioManager != null:
				AudioManager.play_ability_ghost()
			ability_triggered.emit("GHOST PHASE!", Color(0.76, 0.50, 1.0))

		"coin_aura":
			_play_activation_pose(Vector2(1.18, 1.12), 0.0, 0.16)
			_trigger_burst_ring(Color(1.0, 0.86, 0.20, 0.95), 2.6, 0.38)
			_configure_ability_particles(Color(1.0, 0.86, 0.24, 0.95), 18, Vector2(-0.6, -0.4), 180.0, 40.0, 105.0, Vector2(0.0, 30.0))
			_spawn_burst(14)
			if AudioManager != null:
				AudioManager.play_ability_coin_aura()
			ability_triggered.emit("COIN AURA!", Color(1.0, 0.88, 0.24))

		"chill_breeze":
			_play_activation_pose(Vector2(1.22, 1.12), 0.0, 0.18)
			_trigger_burst_ring(Color(0.62, 0.94, 1.0, 0.95), 3.6, 0.48)
			_configure_ability_particles(Color(0.82, 0.96, 1.0, 0.92), 22, Vector2(-0.4, 1.0), 90.0, 40.0, 110.0, Vector2(-20.0, 45.0))
			_spawn_burst(14)
			if AudioManager != null:
				AudioManager.play_ability_frost()
			ability_triggered.emit("CHILL BREEZE!", Color(0.56, 0.92, 1.0))

		"coin_magnet":
			_magnet_pulse_phase = 0.0
			_play_activation_pose(Vector2(1.15, 1.15), 0.0, 0.15)
			_trigger_burst_ring(Color(0.92, 0.42, 0.98, 0.95), 3.2, 0.38)
			_configure_ability_particles(Color(0.90, 0.46, 0.98, 0.90), 16, Vector2(0.0, 0.0), 180.0, 50.0, 115.0, Vector2.ZERO)
			_spawn_burst(12)
			if AudioManager != null:
				AudioManager.play_ability_magnet()
			ability_triggered.emit("MAGNET ACTIVATED!", Color(0.94, 0.48, 1.0))

	_update_ability_visuals(0.0)
	emit_ability_hud_state()
	return true


# --- Collision Handling ---

func try_absorb_hit(from_ground: bool = false) -> String:
	## Returns non-empty string if collision was absorbed/avoided, or "" if fatal.
	if is_dead:
		return "dead"

	# 1. Ember Phoenix currently transforming during 1.2s revival delay
	if is_reviving():
		return "reviving"

	# 2. Post-revival invulnerability (Ember Phoenix 2.0s) or brief post-shield-break knock-clear grace
	if (active_ability_id == "phoenix_revival" and ability_state == AbilityState.ACTIVE) or post_hit_grace_timer > 0.0:
		if from_ground:
			position.y = ground_limit_y - 44.0
			velocity.y = flap_impulse * 0.72
		return "invulnerable"

	# 3. Shadow Wing Ghost Phase — obstacle collision disabled; ground bounces gently so bird stays in play
	if is_ghost_phasing():
		if from_ground:
			position.y = ground_limit_y - 36.0
			velocity.y = flap_impulse * 0.65
		return "ghost"

	# 4. Neon Jay Aegis Shield — absorbs EXACTLY ONE obstacle collision, shatters, and immediately starts cooldown
	if active_ability_id == "aegis_shield" and ability_state == AbilityState.ACTIVE and not from_ground:
		ability_active_timer = 0.0
		ability_state = AbilityState.COOLDOWN
		ability_cooldown_timer = ability_max_cooldown
		post_hit_grace_timer = _config.shield_post_break_grace
		velocity.y = flap_impulse * 0.62
		_stop_ability_particles()
		_trigger_burst_ring(Color(0.35, 0.98, 1.0, 1.0), 3.0, 0.28)
		_spawn_burst(22)
		if AudioManager != null:
			AudioManager.play_ability_shield_break()
		if SaveManager != null:
			SaveManager.record_ability_stat(active_bird_id, "shieldBlocks", 1)
		ability_triggered.emit("SHIELD SAVED!", Color(0.32, 0.96, 1.0))
		_update_ability_visuals(0.0)
		emit_ability_hud_state()
		return "shield"

	# 4b. Collectible Power-Up Shield — absorbs ONE obstacle collision with cyan shatter
	if pu_shield_active and not from_ground:
		pu_shield_active = false
		post_hit_grace_timer = _config.shield_post_break_grace
		velocity.y = flap_impulse * 0.62
		_trigger_burst_ring(Color(0.24, 0.98, 1.0, 1.0), 3.0, 0.28)
		_spawn_burst(22)
		if AudioManager != null:
			AudioManager.play_ability_shield_break()
		ability_triggered.emit("SHIELD BLOCKED!", Color(0.24, 0.96, 1.0))
		_update_ability_visuals(0.0)
		emit_powerups_hud_state()
		return "shield"

	# 5. Ember Phoenix automatic revival — ONCE per run, never twice
	if active_ability_id == "phoenix_revival" and ability_state == AbilityState.READY and not _phoenix_used:
		_start_phoenix_revival()
		return "revive"

	return ""


func _start_phoenix_revival() -> void:
	_phoenix_used = true
	ability_state = AbilityState.ACTIVATING
	_phoenix_revive_timer = _config.phoenix_revival_delay
	_phoenix_safe_y = clampf(position.y, 380.0, 660.0)
	if position.y >= ground_limit_y - 80.0:
		_phoenix_safe_y = 520.0
	velocity = Vector2.ZERO

	_trigger_burst_ring(Color(1.0, 0.45, 0.12, 1.0), 3.6, 0.55)
	_configure_ability_particles(Color(1.0, 0.54, 0.14, 0.96), 28, Vector2(0.0, -1.0), 180.0, 75.0, 190.0, Vector2(0.0, -40.0))
	_spawn_burst(24)

	if AudioManager != null:
		AudioManager.play_ability_phoenix()
	if SaveManager != null:
		SaveManager.record_ability_stat(active_bird_id, "activations", 1)
		SaveManager.record_ability_stat(active_bird_id, "phoenixRevivals", 1)
		SaveManager.record_ability_used()

	ability_triggered.emit("PHOENIX REVIVAL!", Color(1.0, 0.54, 0.14))
	phoenix_revival_started.emit(_phoenix_safe_y)
	emit_ability_hud_state()


func _complete_phoenix_revival() -> void:
	position.y = _phoenix_safe_y
	velocity.y = flap_impulse * 0.65
	rotation = deg_to_rad(-16.0)
	ability_state = AbilityState.ACTIVE
	ability_max_duration = _config.phoenix_post_revive_invuln
	ability_active_timer = ability_max_duration

	_play_activation_pose(Vector2(1.32, 1.24), deg_to_rad(-14.0), 0.24)
	_trigger_burst_ring(Color(1.0, 0.72, 0.18, 1.0), 3.8, 0.45)
	_spawn_burst(22)
	phoenix_revival_completed.emit()
	emit_ability_hud_state()


# --- HUD State Emission ---

func emit_ability_hud_state() -> void:
	var time_rem := 0.0
	var max_t := 1.0
	var progress := 1.0
	var status_label := active_ability_name.to_upper()
	var clickable := false

	match ability_state:
		AbilityState.UNAVAILABLE:
			status_label = active_ability_name.to_upper()
			progress = 1.0
		AbilityState.READY:
			clickable = (active_ability_type == "ACTIVE")
			status_label = "READY" if active_ability_type == "ACTIVE" else "AUTO READY"
			progress = 1.0
		AbilityState.ACTIVATING:
			time_rem = _phoenix_revive_timer
			max_t = maxf(0.1, _config.phoenix_revival_delay)
			progress = clampf(1.0 - (time_rem / max_t), 0.0, 1.0)
			status_label = "REVIVING!"
		AbilityState.ACTIVE:
			time_rem = ability_active_timer
			max_t = maxf(0.1, ability_max_duration)
			progress = clampf(time_rem / max_t, 0.0, 1.0)
			status_label = "%.1fs" % time_rem
		AbilityState.ENDING:
			time_rem = _ghost_reform_timer
			max_t = maxf(0.1, _config.ghost_reform_fade_time)
			progress = clampf(time_rem / max_t, 0.0, 1.0)
			status_label = "REFORM"
		AbilityState.COOLDOWN:
			time_rem = ability_cooldown_timer
			max_t = maxf(0.1, ability_max_cooldown)
			progress = clampf(1.0 - (time_rem / max_t), 0.0, 1.0)
			status_label = "%ds" % int(ceilf(time_rem))
		AbilityState.USED:
			status_label = "USED"
			progress = 0.0

	ability_hud_updated.emit({
		"state": ability_state,
		"bird_id": active_bird_id,
		"ability_id": active_ability_id,
		"ability_name": active_ability_name,
		"ability_type": active_ability_type,
		"icon_path": active_bird_icon_path,
		"accent_color": active_accent_color,
		"time_remaining": time_rem,
		"max_time": max_t,
		"progress": progress,
		"is_clickable": clickable,
		"status_label": status_label,
	})


# --- Visual Helpers ---

func _get_active_visual() -> Node2D:
	return sprite if _using_spritesheet else _custom_sprite


func _play_activation_pose(stretch_mult: Vector2, tilt_rad: float, duration: float) -> void:
	var vis := _get_active_visual()
	if vis == null:
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(vis, "scale", Vector2(_visual_base_scale.x * stretch_mult.x, _visual_base_scale.y * stretch_mult.y), duration * 0.45).set_ease(Tween.EASE_OUT)
	if absf(tilt_rad) > 0.001:
		tw.tween_property(self, "rotation", tilt_rad, duration * 0.45).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(vis, "scale", _visual_base_scale, duration * 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _trigger_burst_ring(color: Color, end_scale: float, duration: float) -> void:
	if _burst_ring == null:
		return
	_burst_ring.visible = true
	_burst_ring.scale = Vector2(0.45, 0.45)
	_burst_ring.default_color = color
	_burst_ring.modulate.a = 1.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_burst_ring, "scale", Vector2(end_scale, end_scale), duration).set_ease(Tween.EASE_OUT)
	tw.tween_property(_burst_ring, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if _burst_ring != null:
			_burst_ring.visible = false
	)


func _configure_ability_particles(color: Color, amount: int, dir: Vector2, spread: float, vmin: float, vmax: float, grav: Vector2) -> void:
	if _ability_particles == null:
		return
	_ability_particles.color = color
	_ability_particles.amount = amount
	_ability_particles.direction = dir
	_ability_particles.spread = spread
	_ability_particles.initial_velocity_min = vmin
	_ability_particles.initial_velocity_max = vmax
	_ability_particles.gravity = grav
	_ability_particles.emitting = true


func _stop_ability_particles() -> void:
	if _ability_particles != null:
		_ability_particles.emitting = false


func _spawn_burst(amount: int) -> void:
	if feather_particles != null:
		feather_particles.amount = amount
		feather_particles.restart()
		feather_particles.emitting = true


func _spawn_ghost_afterimage() -> void:
	if get_parent() == null:
		return
	var ghost := Sprite2D.new()
	if _using_spritesheet and sprite != null and sprite.sprite_frames != null:
		ghost.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	elif _custom_sprite != null:
		ghost.texture = _custom_sprite.texture
	if ghost.texture == null:
		ghost.queue_free()
		return
	ghost.global_position = global_position
	ghost.rotation = rotation
	ghost.scale = _visual_base_scale
	ghost.modulate = Color(0.68, 0.36, 1.0, 0.42)
	ghost.z_index = z_index - 1
	get_parent().add_child(ghost)
	var tw := ghost.create_tween().set_parallel(true)
	tw.tween_property(ghost, "modulate:a", 0.0, 0.26).set_ease(Tween.EASE_IN)
	tw.tween_property(ghost, "position:x", ghost.position.x - 42.0, 0.26)
	tw.chain().tween_callback(ghost.queue_free)


func _update_ability_visuals(delta: float) -> void:
	if _aura_ring == null or _hex_shield == null or _magnet_ring == null:
		return
	if is_showcase_mode or is_dead:
		_aura_ring.visible = false
		_hex_shield.visible = false
		_magnet_ring.visible = false
		for orb in _coin_aura_nodes:
			orb.visible = false
		return

	_aura_ring.visible = false
	_hex_shield.visible = false
	_magnet_ring.visible = false
	for orb in _coin_aura_nodes:
		orb.visible = false

	if ability_state == AbilityState.ACTIVATING and active_ability_id == "phoenix_revival":
		_aura_ring.visible = true
		_aura_ring.default_color = Color(1.0, 0.48, 0.12, 0.95)
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.024) * 0.25
		_aura_ring.scale = Vector2(pulse, pulse)
		_aura_ring.rotation += delta * 5.0
	elif ability_state == AbilityState.ACTIVE:
		match active_ability_id:
			"feather_dash":
				_aura_ring.visible = true
				_aura_ring.default_color = Color(0.32, 0.88, 1.0, 0.85)
				_aura_ring.scale = Vector2(1.18, 0.82)
				_aura_ring.rotation += delta * 4.2
			"aegis_shield":
				_hex_shield.visible = true
				var shield_alpha := 0.88 if ability_active_timer > 1.5 else (0.45 + 0.45 * sin(Time.get_ticks_msec() * 0.03))
				_hex_shield.default_color = Color(0.24, 0.96, 1.0, shield_alpha)
				var s_pulse := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.06
				_hex_shield.scale = Vector2(s_pulse, s_pulse)
				_hex_shield.rotation += delta * 1.4
			"phoenix_revival":
				_aura_ring.visible = true
				_aura_ring.default_color = Color(1.0, 0.66, 0.16, 0.90)
				_aura_ring.scale = Vector2(1.1, 1.1)
				_aura_ring.rotation += delta * 3.5
			"ghost_phase":
				_aura_ring.visible = true
				_aura_ring.default_color = Color(0.72, 0.40, 1.0, 0.78)
				_aura_ring.scale = Vector2(1.05, 1.05)
				_aura_ring.rotation -= delta * 3.0
			"coin_aura":
				_aura_ring.visible = true
				_aura_ring.default_color = Color(1.0, 0.84, 0.20, 0.85)
				_aura_ring.scale = Vector2(1.08, 1.08)
				_aura_ring.rotation += delta * 2.2
				_coin_aura_orbit_phase += delta * 3.4
				for i in range(_coin_aura_nodes.size()):
					var ang := _coin_aura_orbit_phase + (float(i) / float(_coin_aura_nodes.size())) * TAU
					_coin_aura_nodes[i].visible = true
					_coin_aura_nodes[i].position = Vector2(cos(ang) * 58.0, sin(ang) * 58.0)
					_coin_aura_nodes[i].rotation = ang
			"chill_breeze":
				_aura_ring.visible = true
				_aura_ring.default_color = Color(0.62, 0.94, 1.0, 0.82)
				_aura_ring.scale = Vector2(1.12, 1.12)
				_aura_ring.rotation += delta * 1.6
			"coin_magnet":
				_magnet_ring.visible = true
				_magnet_pulse_phase = fmod(_magnet_pulse_phase + delta * 1.5, 1.0)
				var m_scale := lerpf(0.65, 2.35, _magnet_pulse_phase)
				var m_alpha := (1.0 - _magnet_pulse_phase) * 0.82
				_magnet_ring.scale = Vector2(m_scale, m_scale)
				_magnet_ring.default_color = Color(0.92, 0.44, 1.0, m_alpha).lerp(Color(0.32, 0.82, 1.0, m_alpha), _magnet_pulse_phase)
				_aura_ring.visible = true
				_aura_ring.default_color = Color(0.45, 0.76, 1.0, 0.65)
				_aura_ring.scale = Vector2(0.95, 0.95)
	elif ability_state == AbilityState.ENDING and active_ability_id == "ghost_phase":
		_aura_ring.visible = true
		_aura_ring.default_color = Color(0.72, 0.40, 1.0, 0.42)
		_aura_ring.rotation -= delta * 2.4

	# In-run collectible Power-Up visuals (can layer alongside bird abilities!)
	if pu_shield_active and not _hex_shield.visible:
		_hex_shield.visible = true
		_hex_shield.default_color = Color(0.22, 0.96, 1.0, 0.90)
		var s_pulse := 1.02 + sin(Time.get_ticks_msec() * 0.009) * 0.07
		_hex_shield.scale = Vector2(s_pulse, s_pulse)
		_hex_shield.rotation += delta * 1.6

	if pu_magnet_timer > 0.0 and not _magnet_ring.visible:
		_magnet_ring.visible = true
		_magnet_pulse_phase = fmod(_magnet_pulse_phase + delta * 1.6, 1.0)
		var m_scale := lerpf(0.65, 2.35, _magnet_pulse_phase)
		var m_alpha := (1.0 - _magnet_pulse_phase) * 0.85
		_magnet_ring.scale = Vector2(m_scale, m_scale)
		_magnet_ring.default_color = Color(0.94, 0.36, 0.98, m_alpha).lerp(Color(0.28, 0.82, 1.0, m_alpha), _magnet_pulse_phase)

	if pu_2x_coin_timer > 0.0:
		_coin_aura_orbit_phase += delta * 3.8
		for i in range(_coin_aura_nodes.size()):
			var ang := _coin_aura_orbit_phase + (float(i) / float(_coin_aura_nodes.size())) * TAU
			_coin_aura_nodes[i].visible = true
			_coin_aura_nodes[i].position = Vector2(cos(ang) * 60.0, sin(ang) * 60.0)
			_coin_aura_nodes[i].rotation = ang
		if not _aura_ring.visible:
			_aura_ring.visible = true
			_aura_ring.default_color = Color(1.0, 0.84, 0.20, 0.84)
			_aura_ring.scale = Vector2(1.08, 1.08)
			_aura_ring.rotation += delta * 2.4

	if pu_slowmo_timer > 0.0 and not _aura_ring.visible:
		_aura_ring.visible = true
		_aura_ring.default_color = Color(0.56, 0.92, 1.0, 0.84)
		_aura_ring.scale = Vector2(1.12, 1.12)
		_aura_ring.rotation += delta * 1.6


func set_showcase_mode(enabled: bool) -> void:
	is_showcase_mode = enabled
	_hover_origin_y = position.y
	_update_ability_visuals(0.0)
	if enabled and _using_spritesheet and sprite != null:
		sprite.play("flap")
		sprite.speed_scale = 0.85


func play_happy_reaction() -> void:
	if is_dead:
		return
	_hop_vel_y = -220.0
	if _using_spritesheet and sprite != null:
		sprite.play("flap")
		sprite.speed_scale = 1.65
	_play_squash_pop(Vector2(1.18, 0.85), 0.22)
	_trigger_burst_ring(Color(active_accent_color.r, active_accent_color.g, active_accent_color.b, 0.85), 2.0, 0.28)
	_spawn_burst(10)
	if AudioManager != null:
		AudioManager.play_flap()


func play_coin_collect_reaction(is_multiplied: bool = false) -> void:
	if is_dead:
		return
	_play_squash_pop(Vector2(1.14, 1.12) if is_multiplied else Vector2(1.10, 1.08), 0.16)
	_reaction_tint = Color(1.0, 0.94, 0.56, 1.0) if is_multiplied else Color(1.0, 0.97, 0.78, 1.0)
	_reaction_tint_timer = 0.16
	_spawn_burst(7 if is_multiplied else 4)


func play_obstacle_pass_reaction(is_perfect: bool, is_near_miss: bool) -> void:
	if is_dead:
		return
	if is_perfect:
		_flap_boost_timer = maxf(_flap_boost_timer, 0.26)
		_play_squash_pop(Vector2(1.18, 0.90), 0.20)
		_reaction_tint = Color(1.0, 0.96, 0.62, 1.0)
		_reaction_tint_timer = 0.20
		_trigger_burst_ring(Color(1.0, 0.90, 0.28, 0.92), 2.3, 0.30)
		_spawn_burst(10)
	elif is_near_miss:
		_flap_boost_timer = maxf(_flap_boost_timer, 0.30)
		_play_squash_pop(Vector2(1.22, 0.84), 0.22)
		_reaction_tint = Color(1.0, 0.78, 0.44, 1.0)
		_reaction_tint_timer = 0.22
		_trigger_burst_ring(Color(1.0, 0.56, 0.18, 0.94), 2.5, 0.32)
		_spawn_burst(12)
	else:
		_flap_boost_timer = maxf(_flap_boost_timer, 0.12)


func play_milestone_reaction() -> void:
	if is_dead:
		return
	_flap_boost_timer = 0.42
	_play_squash_pop(Vector2(1.28, 0.86), 0.28)
	_reaction_tint = Color(1.0, 0.94, 0.52, 1.0)
	_reaction_tint_timer = 0.34
	_trigger_burst_ring(Color(1.0, 0.86, 0.22, 0.96), 3.4, 0.44)
	_spawn_burst(18)


func _play_squash_pop(stretch_mult: Vector2, duration: float) -> void:
	var vis := _get_active_visual()
	if vis == null:
		return
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_tween = create_tween()
	_squash_tween.tween_property(vis, "scale", Vector2(_visual_base_scale.x * stretch_mult.x, _visual_base_scale.y * stretch_mult.y), duration * 0.36).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(vis, "scale", _visual_base_scale, duration * 0.64).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func apply_difficulty(config: DifficultyConfig) -> void:
	if config == null:
		return
	_base_gravity = config.gravity
	gravity = _base_gravity
	flap_impulse = config.flap_impulse
	max_fall_speed = config.max_fall_speed


func _setup_animations_for_bird(data: Dictionary) -> void:
	if sprite == null:
		return
	var bid := str(data.get("id", "sky_robin"))
	if _sprite_frames_cache.has(bid):
		sprite.sprite_frames = _sprite_frames_cache[bid]
		return

	var sheet_path := str(data.get("sheet_path", SHEET_PATH))
	if not ResourceLoader.exists(sheet_path):
		return
	var tex: Texture2D = load(sheet_path)
	if tex == null:
		return

	var cols := maxi(1, int(data.get("sheet_cols", GRID_COLS)))
	var fw := maxi(1, int(data.get("sheet_frame_w", FRAME_WIDTH)))
	var fh := maxi(1, int(data.get("sheet_frame_h", FRAME_HEIGHT)))
	var total := maxi(1, int(data.get("sheet_total_frames", TOTAL_FRAMES)))
	var idle_fps := maxf(4.0, float(data.get("idle_fps", 8.0)))
	var flap_fps := maxf(4.0, float(data.get("flap_fps", 14.0)))
	var blink_idx := int(data.get("blink_frame", 4))
	var hurt_idx := int(data.get("hurt_frame", 4))

	var idle_list: Array = data.get("idle_frames", [0, 1, 2, 3, 2, 1])
	var flap_list: Array = data.get("flap_frames", [6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17])

	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	frames.add_animation("idle")
	frames.set_animation_speed("idle", idle_fps)
	frames.set_animation_loop("idle", true)
	for idx in idle_list:
		frames.add_frame("idle", _slice_frame_grid(tex, int(idx), cols, fw, fh, total))

	frames.add_animation("flap")
	frames.set_animation_speed("flap", flap_fps)
	frames.set_animation_loop("flap", true)
	for idx in flap_list:
		frames.add_frame("flap", _slice_frame_grid(tex, int(idx), cols, fw, fh, total))

	frames.add_animation("blink")
	frames.set_animation_speed("blink", 1.0)
	frames.set_animation_loop("blink", false)
	frames.add_frame("blink", _slice_frame_grid(tex, blink_idx, cols, fw, fh, total))

	frames.add_animation("hurt")
	frames.set_animation_speed("hurt", 1.0)
	frames.set_animation_loop("hurt", false)
	frames.add_frame("hurt", _slice_frame_grid(tex, hurt_idx, cols, fw, fh, total))

	_sprite_frames_cache[bid] = frames
	sprite.sprite_frames = frames


func _slice_frame_grid(tex: Texture2D, index: int, cols: int, fw: int, fh: int, total: int) -> AtlasTexture:
	var clamped := clampi(index, 0, total - 1)
	var col := clamped % cols
	var row := clamped / cols
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(col * fw, row * fh, fw, fh)
	return atlas


func start_flying() -> void:
	is_flying = true
	is_dead = false
	_death_landed = false
	_death_spin_speed = 0.0
	is_showcase_mode = false
	if _using_spritesheet and sprite != null:
		sprite.play("flap")
		sprite.speed_scale = 1.0
	_update_ability_visuals(0.0)
	emit_ability_hud_state()


func flap() -> void:
	if is_dead or is_reviving():
		return
	if not is_flying:
		start_flying()
	# During Feather Dash, allow controlled vertical steering (slightly gentler flap so bird stays nimble)
	velocity.y = flap_impulse * (0.82 if is_dashing() else 1.0)
	_flap_boost_timer = 0.24
	_hat_bounce_vel = -105.0
	if _using_spritesheet and sprite != null:
		if sprite.animation != "flap":
			sprite.play("flap")
		var boost_ratio := _flap_boost_fps / maxf(1.0, _flap_base_fps)
		sprite.speed_scale = maxf(sprite.speed_scale, boost_ratio)
	_spawn_burst(6)
	if AudioManager != null:
		AudioManager.play_flap()

	# Distinct per-bird flap squash/stretch punch
	var stretch := Vector2(1.13, 0.87)
	match active_bird_id:
		"gale_swift":
			stretch = Vector2(1.18, 0.84)
		"frost_owl":
			stretch = Vector2(1.10, 0.90)
		"ember_phoenix":
			stretch = Vector2(1.16, 0.88)
		"shadow_wing":
			stretch = Vector2(1.14, 0.89)
		"starling", "golden_finch":
			stretch = Vector2(1.15, 0.86)
	_play_squash_pop(stretch, 0.17)


func trigger_death() -> void:
	if is_dead:
		return
	is_dead = true
	is_flying = false
	_death_landed = false
	_death_spin_speed = 9.5
	ability_active_timer = 0.0
	pu_shield_active = false
	pu_magnet_timer = 0.0
	pu_slowmo_timer = 0.0
	pu_2x_coin_timer = 0.0
	post_hit_grace_timer = 0.0
	_stop_ability_particles()
	if _trail_particles != null:
		_trail_particles.emitting = false
	if _trail_ribbon != null:
		_trail_ribbon.visible = false
	if _frost_overlay_alpha > 0.0:
		_frost_overlay_alpha = 0.0
		frost_intensity_changed.emit(0.0)
	velocity.y = minf(velocity.y, -280.0)
	if _using_spritesheet and sprite != null:
		sprite.play("hurt")
	var vis := _get_active_visual()
	if vis != null:
		vis.modulate = Color(1.0, 0.72, 0.68, 1.0)
		vis.scale = Vector2(_visual_base_scale.x * 1.24, _visual_base_scale.y * 0.78)
		var tw := create_tween().set_parallel(true)
		tw.set_ignore_time_scale(true)
		tw.tween_property(vis, "modulate", Color.WHITE, 0.24)
		tw.tween_property(vis, "scale", _visual_base_scale, 0.24).set_ease(Tween.EASE_OUT)
	_trigger_burst_ring(Color(1.0, 0.42, 0.26, 0.95), 2.8, 0.34)
	_update_ability_visuals(0.0)
	emit_powerups_hud_state()
	_spawn_burst(20)
	if AudioManager != null:
		AudioManager.play_hit()
	died.emit()


func _physics_process(delta: float) -> void:
	if not is_flying and not is_dead:
		_hover_time += delta
		if is_showcase_mode:
			_process_showcase_idle(delta)
		else:
			# Lively pre-run READY hover with per-bird personality & active wingbeats
			var ready_bob_spd := 4.4
			var ready_bob_amp := 14.0
			match active_bird_id:
				"gale_swift":
					ready_bob_spd = 5.8
					ready_bob_amp = 10.0
				"frost_owl":
					ready_bob_spd = 2.6
					ready_bob_amp = 16.0
				"ember_phoenix":
					ready_bob_spd = 3.2
					ready_bob_amp = 16.0
				"shadow_wing":
					ready_bob_spd = 2.5
					ready_bob_amp = 11.0
				"starling":
					ready_bob_spd = 5.4
					ready_bob_amp = 12.0
			position.y = _hover_origin_y + sin(_hover_time * ready_bob_spd) * ready_bob_amp
			rotation = sin(_hover_time * ready_bob_spd) * 0.065
			if _using_spritesheet and sprite != null:
				if sprite.animation != "flap":
					sprite.play("flap")
				sprite.speed_scale = 0.92 + sin(_hover_time * 2.2) * 0.12
		_update_hat_and_trail(delta, false)
		return

	if is_dead:
		if not _death_landed:
			velocity.y = minf(velocity.y + gravity * 1.15 * delta, max_fall_speed * 1.25)
			position.y += velocity.y * delta
			rotation += _death_spin_speed * delta
			_death_spin_speed = lerpf(_death_spin_speed, 3.5, minf(1.0, delta * 3.0))
			if position.y >= ground_limit_y:
				position.y = ground_limit_y
				velocity.y = 0.0
				_death_landed = true
				rotation = deg_to_rad(86.0)
				_play_squash_pop(Vector2(1.22, 0.78), 0.22)
				_spawn_burst(12)
		return

	# Tick ability state machine
	_tick_ability_state(delta)
	_update_ability_visuals(delta)
	_update_hat_and_trail(delta, true)

	# Phoenix Revival 1.2s transformation hover — suspends normal gravity until reformed
	if is_reviving():
		position.y = lerpf(position.y, _phoenix_safe_y, minf(1.0, delta * 5.0))
		rotation = lerpf(rotation, 0.0, minf(1.0, delta * 8.0))
		var vis_r := _get_active_visual()
		if vis_r != null:
			var t_norm := clampf(1.0 - (_phoenix_revive_timer / maxf(0.1, _config.phoenix_revival_delay)), 0.0, 1.0)
			if t_norm < 0.45:
				var shrink := lerpf(1.0, 0.25, t_norm / 0.45)
				vis_r.scale = _visual_base_scale * shrink
				vis_r.modulate = Color(1.0, 0.65, 0.2, 1.0 - t_norm * 1.4)
			else:
				var grow := lerpf(0.25, 1.12, (t_norm - 0.45) / 0.55)
				vis_r.scale = _visual_base_scale * grow
				vis_r.modulate = Color(1.0, 0.85, 0.55, clampf((t_norm - 0.45) * 2.2, 0.2, 1.0))
		return

	# Update visual opacity, reaction tint, & ghost afterimages
	if _reaction_tint_timer > 0.0:
		_reaction_tint_timer = maxf(0.0, _reaction_tint_timer - delta)
	var vis := _get_active_visual()
	if vis != null:
		if active_ability_id == "ghost_phase" and ability_state == AbilityState.ACTIVE:
			vis.modulate = Color(0.84, 0.68, 1.0, 0.42)
			_afterimage_timer -= delta
			if _afterimage_timer <= 0.0:
				_afterimage_timer = 0.09
				_spawn_ghost_afterimage()
		elif active_ability_id == "ghost_phase" and ability_state == AbilityState.ENDING:
			var fade_ratio := clampf(1.0 - (_ghost_reform_timer / maxf(0.05, _config.ghost_reform_fade_time)), 0.0, 1.0)
			vis.modulate = Color(lerpf(0.84, 1.0, fade_ratio), lerpf(0.68, 1.0, fade_ratio), 1.0, lerpf(0.42, 1.0, fade_ratio))
		elif (active_ability_id == "phoenix_revival" and ability_state == AbilityState.ACTIVE) or post_hit_grace_timer > 0.0:
			vis.modulate = Color(1.0, 1.0, 1.0, 0.58 + 0.42 * sin(Time.get_ticks_msec() * 0.032))
		elif _reaction_tint_timer > 0.0:
			vis.modulate = _reaction_tint
		elif active_bird_id == "shadow_wing":
			vis.modulate = Color(1.0, 1.0, 1.0, 0.88 + 0.12 * sin(Time.get_ticks_msec() * 0.005))
		else:
			vis.modulate = Color.WHITE

	# Active flight physics (bird physics & input stay responsive even during Chill Breeze!)
	var eff_gravity := gravity * (0.72 if is_dashing() else 1.0)
	velocity.y = minf(velocity.y + eff_gravity * delta, max_fall_speed)
	position.y += velocity.y * delta

	if position.y < ceiling_y:
		position.y = ceiling_y
		if velocity.y < 0.0:
			velocity.y = 0.0

	if position.y >= ground_limit_y:
		position.y = ground_limit_y
		var absorbed := try_absorb_hit(true)
		if absorbed.is_empty():
			if GameManager != null and GameManager.current_mode_id == "time_attack":
				time_attack_hit.emit(true)
			else:
				trigger_death()
				return

	# Rotation
	var target_deg: float
	if is_dashing():
		target_deg = clampf(velocity.y * 0.04, -14.0, 16.0)
	elif velocity.y < 0.0:
		target_deg = -26.0
	else:
		var fall_ratio := clampf((velocity.y - 120.0) / (max_fall_speed - 120.0), 0.0, 1.0)
		target_deg = lerpf(-12.0, 76.0, fall_ratio * fall_ratio)
	var rot_speed := 13.0 if velocity.y < 0.0 else 7.5
	rotation = lerpf(rotation, deg_to_rad(target_deg), minf(1.0, delta * rot_speed))

	# Dynamic per-bird wingbeat speed modulation during active flight (smoothly interpolated, zero snaps)
	if _using_spritesheet and sprite != null:
		if sprite.animation != "flap":
			sprite.play("flap")
		var boost_ratio := _flap_boost_fps / maxf(1.0, _flap_base_fps)
		var target_speed := 1.02
		if is_dashing():
			target_speed = boost_ratio * 1.12
		elif _flap_boost_timer > 0.0:
			_flap_boost_timer -= delta
			target_speed = boost_ratio
		elif velocity.y > 260.0:
			# Gliding dive: slower wingbeats (even slower for Frost Owl & Shadow Wing)
			target_speed = 0.68 if (active_bird_id == "frost_owl" or active_bird_id == "shadow_wing") else 0.84
		sprite.speed_scale = lerpf(sprite.speed_scale, target_speed, minf(1.0, delta * 9.5))

	# Subtle signature ambient particles while flying (embers for Phoenix, snow for Frost Owl, sparks for Neon Jay, etc.)
	_ambient_feather_timer -= delta
	if _ambient_feather_timer <= 0.0:
		match active_bird_id:
			"ember_phoenix":
				_ambient_feather_timer = 0.24
				_spawn_burst(2)
			"frost_owl":
				_ambient_feather_timer = 0.38
				_spawn_burst(2)
			"gale_swift":
				_ambient_feather_timer = 0.34
				_spawn_burst(2)
			"neon_jay", "shadow_wing", "starling", "golden_finch":
				_ambient_feather_timer = 0.46
				_spawn_burst(1)
			_:
				_ambient_feather_timer = 0.65
				_spawn_burst(1)


func _update_hat_and_trail(delta: float, is_active_flight: bool) -> void:
	# Hat spring-bounce & tilt synced with bird rotation/flaps
	if _hat_sprite != null and _hat_sprite.visible:
		var spring_k := 180.0
		var damping := 14.0
		_hat_bounce_vel += (-spring_k * _hat_bounce_y - damping * _hat_bounce_vel) * delta
		_hat_bounce_y = clampf(_hat_bounce_y + _hat_bounce_vel * delta, -16.0, 8.0)
		var float_bob := sin(Time.get_ticks_msec() * 0.006) * (4.5 if _hat_is_floating else 1.2)
		_hat_sprite.position = _hat_base_offset + Vector2(0.0, _hat_bounce_y + float_bob)
		# Subtle lagging tilt for bouncy secondary motion
		var target_hat_rot := clampf(-rotation * 0.18 + _hat_bounce_vel * 0.0014, -0.26, 0.26)
		_hat_sprite.rotation = lerpf(_hat_sprite.rotation, target_hat_rot, minf(1.0, delta * 12.0))

	# Cosmetic trail emission during active flight
	if active_trail_id == "none":
		return
	if _trail_particles != null:
		_trail_particles.emitting = is_active_flight and not is_dead
		if is_active_flight and not _trail_colors.is_empty():
			var idx := int(Time.get_ticks_msec() / 160) % _trail_colors.size()
			_trail_particles.color = _trail_colors[idx]

	if _trail_ribbon != null:
		var uses_ribbon := (active_trail_id == "rainbow" or active_trail_id == "aurora_ribbon" or active_trail_id == "electric_bolts")
		if uses_ribbon and is_active_flight and not is_dead:
			_trail_ribbon.visible = true
			# Shift existing ribbon points left with world scroll so the ribbon streams behind
			var shift_x := 240.0 * delta
			for i in range(_trail_ribbon_points.size()):
				_trail_ribbon_points[i].x -= shift_x
			_trail_ribbon_timer -= delta
			if _trail_ribbon_timer <= 0.0:
				_trail_ribbon_timer = 0.025
				var jitter_y := randf_range(-6.0, 6.0) if active_trail_id == "electric_bolts" else 0.0
				var tail_pt := global_position + Vector2(-24.0, 4.0 + jitter_y).rotated(rotation)
				_trail_ribbon_points.insert(0, tail_pt)
				if _trail_ribbon_points.size() > 18:
					_trail_ribbon_points.resize(18)
			_trail_ribbon.points = _trail_ribbon_points
		else:
			_trail_ribbon.visible = false
			if not _trail_ribbon_points.is_empty():
				_trail_ribbon_points.clear()
				_trail_ribbon.clear_points()


func _tick_ability_state(delta: float) -> void:
	var need_hud := false
	var need_pu_hud := false

	if post_hit_grace_timer > 0.0:
		post_hit_grace_timer = maxf(0.0, post_hit_grace_timer - delta)

	# Tick in-run collectible power-up timers
	var had_any_pu := (pu_magnet_timer > 0.0 or pu_slowmo_timer > 0.0 or pu_2x_coin_timer > 0.0)
	if pu_magnet_timer > 0.0:
		pu_magnet_timer = maxf(0.0, pu_magnet_timer - delta)
		if pu_magnet_timer <= 0.0:
			need_pu_hud = true
			if AudioManager != null:
				AudioManager.play_ability_end()
	if pu_slowmo_timer > 0.0:
		pu_slowmo_timer = maxf(0.0, pu_slowmo_timer - delta)
		if pu_slowmo_timer <= 0.0:
			need_pu_hud = true
			if AudioManager != null:
				AudioManager.play_ability_end()
	if pu_2x_coin_timer > 0.0:
		pu_2x_coin_timer = maxf(0.0, pu_2x_coin_timer - delta)
		if pu_2x_coin_timer <= 0.0:
			need_pu_hud = true
			if AudioManager != null:
				AudioManager.play_ability_end()

	if had_any_pu:
		_pu_hud_sync_timer -= delta
		if _pu_hud_sync_timer <= 0.0:
			_pu_hud_sync_timer = 0.10
			need_pu_hud = true
	if need_pu_hud:
		emit_powerups_hud_state()

	# Smooth Frost Owl / Slow-Mo screen-edge overlay fade
	var target_frost := 1.0 if is_chill_breeze_active() else 0.0
	if not is_equal_approx(_frost_overlay_alpha, target_frost):
		_frost_overlay_alpha = move_toward(_frost_overlay_alpha, target_frost, delta * 3.0)
		frost_intensity_changed.emit(_frost_overlay_alpha)

	match ability_state:
		AbilityState.ACTIVATING:
			if active_ability_id == "phoenix_revival":
				_phoenix_revive_timer = maxf(0.0, _phoenix_revive_timer - delta)
				need_hud = true
				if _phoenix_revive_timer <= 0.0:
					_complete_phoenix_revival()

		AbilityState.ACTIVE:
			ability_active_timer = maxf(0.0, ability_active_timer - delta)
			_hud_sync_timer -= delta
			if _hud_sync_timer <= 0.0 or ability_active_timer <= 0.0:
				_hud_sync_timer = 0.08
				need_hud = true
			if ability_active_timer <= 0.0:
				_on_active_ability_expired()

		AbilityState.ENDING:
			if active_ability_id == "ghost_phase":
				_ghost_reform_timer = maxf(0.0, _ghost_reform_timer - delta)
				need_hud = true
				if _ghost_reform_timer <= 0.0:
					# Safety check: never restore collision while overlapping an obstacle pillar
					var unsafe := false
					var safe_gap_y := position.y
					if obstacle_safety_checker.is_valid():
						var check: Dictionary = obstacle_safety_checker.call(global_position)
						unsafe = bool(check.get("overlapping", false))
						safe_gap_y = float(check.get("gap_y", position.y))
					if unsafe and _ghost_safety_extend_used < _config.ghost_max_safety_extend:
						_ghost_safety_extend_used += delta
						position.y = lerpf(position.y, safe_gap_y, minf(1.0, delta * 12.0))
					else:
						ability_state = AbilityState.COOLDOWN
						ability_cooldown_timer = ability_max_cooldown
						_stop_ability_particles()
						if AudioManager != null:
							AudioManager.play_ability_end()
						need_hud = true

		AbilityState.COOLDOWN:
			ability_cooldown_timer = maxf(0.0, ability_cooldown_timer - delta)
			_hud_sync_timer -= delta
			if _hud_sync_timer <= 0.0 or ability_cooldown_timer <= 0.0:
				_hud_sync_timer = 0.10
				need_hud = true
			if ability_cooldown_timer <= 0.0:
				ability_state = AbilityState.READY
				need_hud = true

	if need_hud:
		emit_ability_hud_state()


func _on_active_ability_expired() -> void:
	if active_ability_id == "phoenix_revival":
		ability_state = AbilityState.USED
		_stop_ability_particles()
		emit_ability_hud_state()
		return

	if active_ability_id == "ghost_phase":
		ability_state = AbilityState.ENDING
		_ghost_reform_timer = _config.ghost_reform_fade_time
		emit_ability_hud_state()
		return

	ability_state = AbilityState.COOLDOWN
	ability_cooldown_timer = ability_max_cooldown
	_stop_ability_particles()
	if AudioManager != null:
		AudioManager.play_ability_end()
	emit_ability_hud_state()


func _process_showcase_idle(delta: float) -> void:
	if _hop_offset_y < 0.0 or _hop_vel_y < 0.0:
		_hop_vel_y += 680.0 * delta
		_hop_offset_y += _hop_vel_y * delta
		if _hop_offset_y >= 0.0:
			_hop_offset_y = 0.0
			_hop_vel_y = 0.0

	var bob_speed := 3.1
	var bob_amp := 16.0
	var tilt_bias := 0.0
	var showcase_speed := 0.88
	match active_bird_id:
		"gale_swift":
			bob_speed = 5.0
			bob_amp = 10.0
			tilt_bias = 0.07
			showcase_speed = 0.96
		"frost_owl":
			bob_speed = 1.9
			bob_amp = 18.0
			showcase_speed = 0.82
		"ember_phoenix":
			bob_speed = 2.4
			bob_amp = 18.0
			showcase_speed = 0.90
		"shadow_wing":
			bob_speed = 1.8
			bob_amp = 9.0
			showcase_speed = 0.80
		"starling":
			bob_speed = 5.2
			bob_amp = 13.0
			showcase_speed = 0.95
		"golden_finch":
			bob_speed = 3.8
			bob_amp = 14.0
			showcase_speed = 0.92
		"neon_jay":
			bob_speed = 3.9
			bob_amp = 13.0
			showcase_speed = 0.92

	var float_y := sin(_hover_time * bob_speed) * bob_amp + cos(_hover_time * 1.4) * 4.0
	position.y = _hover_origin_y + float_y + _hop_offset_y
	rotation = tilt_bias + sin(_hover_time * (bob_speed * 0.85)) * 0.08 + (_hop_vel_y * 0.0008)

	if _using_spritesheet and sprite != null:
		if sprite.animation != "flap":
			sprite.play("flap")
		sprite.speed_scale = lerpf(sprite.speed_scale, showcase_speed + sin(_hover_time * 1.8) * 0.10, minf(1.0, delta * 4.0))
		if active_bird_id == "shadow_wing":
			sprite.modulate.a = 0.84 + 0.16 * sin(_hover_time * 2.4)
		else:
			sprite.modulate.a = 1.0

	_playful_timer -= delta
	if _playful_timer <= 0.0:
		_playful_timer = randf_range(4.5, 7.5)
		_hop_vel_y = -150.0
		if _using_spritesheet and sprite != null:
			sprite.speed_scale = 1.45

	_ambient_feather_timer -= delta
	if _ambient_feather_timer <= 0.0:
		_ambient_feather_timer = 0.65 if active_bird_id == "ember_phoenix" else randf_range(1.3, 2.2)
		_spawn_burst(3)
