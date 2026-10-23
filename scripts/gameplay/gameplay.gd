extends Node2D
## Core Emerald Valley one-touch flying gameplay controller.
## Integrates object-pooled obstacles & coins, the full 8-bird ability system
## (Dash, Shield, Phoenix Revival, Ghost Phase, Coin Aura, Chill Breeze, Coin Magnet),
## and balanced per-obstacle-pair + floating coin rewards.

const OBSTACLE_POOL_SIZE := 14
const COIN_POOL_SIZE := 36
const POWERUP_POOL_SIZE := 6
const SPAWN_MARGIN_RIGHT := 220.0
const PRELOAD_BUFFER_RIGHT := 980.0
const DESPAWN_MARGIN_LEFT := 220.0
const TIME_ATTACK_DURATION := 60.0
const TIME_ATTACK_PENALTY := 3.0
const POWERUP_TYPES := ["shield", "magnet", "slowmo", "2x_coin"]

@export var difficulty: DifficultyConfig = preload("res://resources/classic_difficulty.tres")
@export var obstacle_scene: PackedScene = preload("res://scenes/gameplay/obstacle_pair.tscn")
@export var coin_scene: PackedScene = preload("res://scenes/gameplay/coin_pickup.tscn")
@export var powerup_scene: PackedScene = preload("res://scenes/gameplay/powerup_pickup.tscn")

var _economy_config: AbilityEconomyConfig
var _mode_id: String = "classic"
var _rng := RandomNumberGenerator.new()
var _last_gap_y: float = 540.0
var _current_scroll_speed: float = 245.0
var _shake_time: float = 0.0
var _shake_strength: float = 0.0
var _game_over_lock_timer: float = 0.0
var _camera_base_pos: Vector2 = Vector2(360.0, 640.0)
var _run_started_obstacles: bool = false
var _run_survival_sec: float = 0.0
var _run_near_misses: int = 0
var _time_attack_remaining: float = TIME_ATTACK_DURATION
var _daily_target_announced: bool = false
var _next_powerup_in_obstacles: int = 3

var _obstacle_pool: Array[ObstaclePair] = []
var _active_obstacles: Array[ObstaclePair] = []
var _coin_pool: Array[CoinPickup] = []
var _active_coins: Array[CoinPickup] = []
var _powerup_pool: Array[PowerupPickup] = []
var _active_powerups: Array[PowerupPickup] = []
var _total_obstacles_spawned: int = 0

@onready var camera: Camera2D = $Camera2D
@onready var parallax: ParallaxScroll = $ParallaxWorld
@onready var obstacle_container: Node2D = $ObstacleContainer
@onready var bird: Bird = $Bird
@onready var hud: CanvasLayer = $GameplayHUD


func _ready() -> void:
	_economy_config = SaveManager.get_economy_config() if SaveManager != null else AbilityEconomyConfig.load_default()
	_mode_id = GameManager.current_mode_id if GameManager != null else "classic"

	# Seed RNG: deterministic daily seed for Daily Challenge, randomized otherwise
	if _mode_id == "daily_challenge" and SaveManager != null:
		_rng.seed = hash("sfq_daily_challenge_" + SaveManager.get_today_date_key())
	else:
		_rng.randomize()

	if camera != null:
		_camera_base_pos = camera.position
	if difficulty != null:
		bird.apply_difficulty(difficulty)
		_current_scroll_speed = difficulty.base_scroll_speed * (1.30 if _mode_id == "nightmare" else 1.0)
		parallax.base_speed = _current_scroll_speed
	parallax.is_scrolling = true
	if EnvironmentManager != null:
		parallax.apply_world(EnvironmentManager.get_current_world(), EnvironmentManager.current_weather)
	else:
		parallax.reset_environment()

	# Nightmare Mode dark stormy atmosphere tint
	if _mode_id == "nightmare":
		parallax.modulate = Color(0.58, 0.52, 0.72, 1.0)
	else:
		parallax.modulate = Color.WHITE

	bird.obstacle_safety_checker = _check_obstacle_overlap_for_ghost
	bird.died.connect(_on_bird_died)
	bird.ability_hud_updated.connect(_on_bird_ability_hud_updated)
	bird.ability_triggered.connect(_on_bird_ability_triggered)
	bird.phoenix_revival_started.connect(_on_phoenix_revival_started)
	bird.frost_intensity_changed.connect(_on_bird_frost_intensity_changed)
	bird.powerups_hud_updated.connect(_on_bird_powerups_hud_updated)
	bird.time_attack_hit.connect(_on_time_attack_hit)
	if hud.has_signal("ability_button_pressed"):
		hud.connect("ability_button_pressed", _on_hud_ability_pressed)

	_init_object_pools()

	GameManager.reset_run_stats()
	GameManager.set_state(GameManager.GameState.READY)
	_last_gap_y = 540.0
	_run_started_obstacles = false
	_time_attack_remaining = TIME_ATTACK_DURATION
	_daily_target_announced = false
	_next_powerup_in_obstacles = _rng.randi_range(3, 5)
	bird.emit_ability_hud_state()
	bird.emit_powerups_hud_state()
	if hud.has_method("configure_mode_hud"):
		hud.call("configure_mode_hud", _mode_id, _time_attack_remaining)


func _init_object_pools() -> void:
	var is_nightmare := (_mode_id == "nightmare")
	var world_obs_style := "emerald_valley"
	if EnvironmentManager != null and EnvironmentManager.get_current_world() != null:
		world_obs_style = EnvironmentManager.get_current_world().obstacle_style
	for i in range(OBSTACLE_POOL_SIZE):
		var obs := obstacle_scene.instantiate() as ObstaclePair
		obs.name = "PooledObstacle_%d" % i
		obs.scored.connect(_on_obstacle_scored)
		obs.bird_hit.connect(_on_obstacle_bird_hit)
		obstacle_container.add_child(obs)
		obs.apply_world_theme(world_obs_style)
		obs.set_nightmare_style(is_nightmare)
		obs.deactivate()
		_obstacle_pool.append(obs)

	for i in range(COIN_POOL_SIZE):
		var coin := coin_scene.instantiate() as CoinPickup
		coin.name = "PooledCoin_%d" % i
		coin.collected.connect(_on_coin_collected)
		obstacle_container.add_child(coin)
		coin.deactivate()
		_coin_pool.append(coin)

	for i in range(POWERUP_POOL_SIZE):
		var pu := powerup_scene.instantiate() as PowerupPickup
		pu.name = "PooledPowerup_%d" % i
		pu.collected.connect(_on_powerup_collected)
		obstacle_container.add_child(pu)
		pu.deactivate()
		_powerup_pool.append(pu)


func _get_visible_world_bounds() -> Vector2:
	var vp_size := get_viewport_rect().size
	var zoom_x := camera.zoom.x if (camera != null and camera.zoom.x > 0.0) else 1.0
	var half_w := maxf(360.0, (vp_size.x * 0.5) / zoom_x)
	return Vector2(_camera_base_pos.x - half_w, _camera_base_pos.x + half_w)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause", false):
		if GameManager.state == GameManager.GameState.PLAYING:
			GameManager.set_paused(true)
			get_viewport().set_input_as_handled()
		elif GameManager.state == GameManager.GameState.PAUSED:
			GameManager.set_paused(false)
			get_viewport().set_input_as_handled()
		return

	if GameManager.state == GameManager.GameState.GAME_OVER:
		if _game_over_lock_timer <= 0.0 and event.is_action_pressed("restart", false):
			get_viewport().set_input_as_handled()
			GameManager.restart_run()
		return

	if GameManager.state == GameManager.GameState.PAUSED:
		return

	# PC ability activation (E or Shift) — allow_echo=false prevents holding key from repeating
	if GameManager.state == GameManager.GameState.PLAYING and event.is_action_pressed("ability", false):
		if bird.try_activate_ability():
			get_viewport().set_input_as_handled()
		return

	var is_flap_input := false
	if event.is_action_pressed("flap", false):
		is_flap_input = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			is_flap_input = true
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			is_flap_input = true

	if is_flap_input:
		if GameManager.state == GameManager.GameState.READY:
			GameManager.set_state(GameManager.GameState.PLAYING)
			_begin_obstacle_stream()
		if GameManager.state == GameManager.GameState.PLAYING:
			bird.flap()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		if camera != null:
			var intensity := _shake_strength * (_shake_time / 0.25)
			camera.position = _camera_base_pos + Vector2(
				randf_range(-intensity, intensity),
				randf_range(-intensity, intensity)
			)
	elif camera != null and camera.position != _camera_base_pos:
		camera.position = _camera_base_pos

	if _game_over_lock_timer > 0.0:
		_game_over_lock_timer = maxf(0.0, _game_over_lock_timer - delta)


func _physics_process(delta: float) -> void:
	if GameManager.state != GameManager.GameState.PLAYING:
		return
	_run_survival_sec += delta

	# Time Attack 60-second countdown
	if _mode_id == "time_attack":
		_time_attack_remaining = maxf(0.0, _time_attack_remaining - delta)
		if hud.has_method("update_time_attack_timer"):
			hud.call("update_time_attack_timer", _time_attack_remaining)
		if _time_attack_remaining <= 0.0:
			_finish_time_attack_run()
			return

	var bounds := _get_visible_world_bounds()
	var despawn_x := bounds.x - DESPAWN_MARGIN_LEFT

	# Smoothly advance obstacle scroll speed (Nightmare = 1.30x base, Dash = 1.42x, Slow-Mo/Chill = 0.60x)
	var mode_speed_mult := 1.30 if _mode_id == "nightmare" else 1.0
	var base_target_speed := difficulty.get_scroll_speed(GameManager.current_score) * mode_speed_mult
	var mult := bird.get_scroll_speed_multiplier()
	var target_speed := base_target_speed * mult
	var accel := 460.0 if (bird.is_dashing() or bird.is_reviving()) else 280.0
	_current_scroll_speed = move_toward(_current_scroll_speed, target_speed, accel * delta)
	parallax.base_speed = _current_scroll_speed

	# Advance active obstacles and recycle strictly after exiting left
	var i := _active_obstacles.size() - 1
	while i >= 0:
		var obs := _active_obstacles[i]
		obs.scroll_speed = _current_scroll_speed
		obs.despawn_x = despawn_x
		if obs.step_movement(delta):
			obs.deactivate()
			_active_obstacles.remove_at(i)
		i -= 1

	# Advance active coins, apply smooth magnet pull when Magnet is active
	var magnet_radius := bird.get_coin_magnet_radius()
	var magnet_pull_speed := bird.get_coin_magnet_pull_speed()
	var c := _active_coins.size() - 1
	while c >= 0:
		var coin := _active_coins[c]
		if not coin.is_active:
			_active_coins.remove_at(c)
		else:
			coin.scroll_speed = _current_scroll_speed
			coin.despawn_x = despawn_x
			if magnet_radius > 0.0 and not bird.is_dead:
				var dist := coin.global_position.distance_to(bird.global_position)
				if dist <= magnet_radius:
					coin.attract_toward(bird.global_position, magnet_pull_speed, delta)
			if coin.step_movement(delta):
				coin.deactivate()
				_active_coins.remove_at(c)
		c -= 1

	# Advance active collectible power-ups
	var p := _active_powerups.size() - 1
	while p >= 0:
		var pu := _active_powerups[p]
		if not pu.is_active:
			_active_powerups.remove_at(p)
		else:
			pu.scroll_speed = _current_scroll_speed
			pu.despawn_x = despawn_x
			if pu.step_movement(delta):
				pu.deactivate()
				_active_powerups.remove_at(p)
		p -= 1

	_ensure_upcoming_obstacles(bounds)


func _finish_time_attack_run() -> void:
	if GameManager.state == GameManager.GameState.GAME_OVER:
		return
	parallax.is_scrolling = false
	for obs in _active_obstacles:
		obs.is_moving = false
	for coin in _active_coins:
		coin.is_moving = false
	for pu in _active_powerups:
		pu.is_moving = false
	bird.is_flying = false
	if hud.has_method("show_floating_text"):
		hud.call("show_floating_text", "TIME'S UP!", Color(1.0, 0.88, 0.24), Vector2(360.0, 420.0), true)
	if AudioManager != null:
		AudioManager.play_new_best()
	_game_over_lock_timer = 0.55
	GameManager.finish_run(_run_survival_sec, bird.active_bird_id, _run_near_misses)


func _begin_obstacle_stream() -> void:
	if _run_started_obstacles:
		return
	_run_started_obstacles = true
	_last_gap_y = 540.0
	var bounds := _get_visible_world_bounds()
	_ensure_upcoming_obstacles(bounds)


func _ensure_upcoming_obstacles(bounds: Vector2) -> void:
	var visible_right := bounds.y
	var min_spawn_x := visible_right + SPAWN_MARGIN_RIGHT
	var target_buffer_right := visible_right + PRELOAD_BUFFER_RIGHT
	var despawn_x := bounds.x - DESPAWN_MARGIN_LEFT

	var rightmost_x := -INF
	var prev_gap_y := _last_gap_y
	for obs in _active_obstacles:
		if obs.position.x > rightmost_x:
			rightmost_x = obs.position.x
			prev_gap_y = obs.gap_center_y

	var safety := 0
	while safety < OBSTACLE_POOL_SIZE:
		var next_x: float
		var had_prev := not _active_obstacles.is_empty()
		if not had_prev:
			next_x = maxf(min_spawn_x, bird.position.x + 620.0)
		else:
			var base_spacing := difficulty.get_horizontal_spacing(GameManager.current_score)
			var jitter := _rng.randf_range(-difficulty.spacing_variation, difficulty.spacing_variation)
			var spacing := clampf(base_spacing + jitter, difficulty.min_horizontal_spacing, difficulty.max_horizontal_spacing)
			next_x = maxf(min_spawn_x, rightmost_x + spacing)

		if next_x > target_buffer_right and had_prev:
			break

		var obs := _acquire_obstacle()
		if obs == null:
			break

		var score := GameManager.current_score
		var gap_mult := 0.82 if _mode_id == "nightmare" else 1.0
		var gap_height := maxf(166.0, difficulty.get_gap_height(score) * gap_mult)
		var min_y := maxf(difficulty.min_gap_center_y, _last_gap_y - difficulty.max_vertical_step)
		var max_y := minf(difficulty.max_gap_center_y, _last_gap_y + difficulty.max_vertical_step)
		var gap_y := _rng.randf_range(min_y, max_y)
		var prev_x := rightmost_x
		_last_gap_y = gap_y

		obs.activate(next_x, gap_y, gap_height, _current_scroll_speed, despawn_x, visible_right + 35.0)
		_active_obstacles.append(obs)
		_total_obstacles_spawned += 1
		rightmost_x = next_x

		# Spawn coins: Coin Rush spawns rich arcs between gaps + bonus clusters inside gaps!
		if _mode_id == "coin_rush":
			# Bonus 3-coin vertical/diagonal cluster inside the gap
			for k in range(3):
				var coin := _acquire_coin()
				if coin != null:
					var ox := float(k - 1) * 34.0
					var oy := float(k - 1) * _rng.randf_range(-20.0, 20.0)
					coin.activate(Vector2(next_x + ox, gap_y + oy), _current_scroll_speed, despawn_x)
					_active_coins.append(coin)
			# Extra floating coin arc between previous obstacle and this obstacle
			if had_prev:
				var arc_count := 4
				var arc_peak := _rng.randf_range(-70.0, 70.0)
				for a in range(arc_count):
					var t := float(a + 1) / float(arc_count + 1)
					var cx := lerpf(prev_x, next_x, t)
					var cy := lerpf(prev_gap_y, gap_y, t) + sin(t * PI) * arc_peak
					cy = clampf(cy, 190.0, 920.0)
					var arc_coin := _acquire_coin()
					if arc_coin != null:
						arc_coin.activate(Vector2(cx, cy), _current_scroll_speed, despawn_x)
						_active_coins.append(arc_coin)
		else:
			if _rng.randf() <= difficulty.coin_spawn_chance:
				var coin := _acquire_coin()
				if coin != null:
					var coin_offset_y := _rng.randf_range(-gap_height * 0.22, gap_height * 0.22)
					coin.activate(Vector2(next_x + 4.0, gap_y + coin_offset_y), _current_scroll_speed, despawn_x)
					_active_coins.append(coin)

		# Spawn collectible Power-Up Orbs periodically between obstacles!
		_next_powerup_in_obstacles -= 1
		if _next_powerup_in_obstacles <= 0 and had_prev:
			_next_powerup_in_obstacles = _rng.randi_range(4, 7)
			var pu := _acquire_powerup()
			if pu != null:
				var pu_type: String = POWERUP_TYPES[_rng.randi_range(0, POWERUP_TYPES.size() - 1)]
				var pu_x := (prev_x + next_x) * 0.5
				var pu_y := clampf((prev_gap_y + gap_y) * 0.5 + _rng.randf_range(-55.0, 55.0), 220.0, 880.0)
				pu.activate(pu_type, Vector2(pu_x, pu_y), _current_scroll_speed, despawn_x)
				_active_powerups.append(pu)

		prev_gap_y = gap_y
		safety += 1


func _acquire_obstacle() -> ObstaclePair:
	for obs in _obstacle_pool:
		if not obs.is_active:
			return obs
	return null


func _acquire_coin() -> CoinPickup:
	for coin in _coin_pool:
		if not coin.is_active:
			return coin
	return null


func _acquire_powerup() -> PowerupPickup:
	for pu in _powerup_pool:
		if not pu.is_active:
			return pu
	return null


func _check_obstacle_overlap_for_ghost(bird_pos: Vector2) -> Dictionary:
	for obs in _active_obstacles:
		if obs.is_point_in_pillar(bird_pos, 36.0):
			return {"overlapping": true, "gap_y": obs.gap_center_y}
	return {"overlapping": false, "gap_y": bird_pos.y}


func _on_phoenix_revival_started(safe_y: float) -> void:
	_trigger_shake(12.0, 0.28)
	var clear_radius := _economy_config.phoenix_safe_clear_radius
	# Clear any obstacle dangerously close to the bird so Phoenix never revives inside a pillar
	var i := _active_obstacles.size() - 1
	while i >= 0:
		var obs := _active_obstacles[i]
		if absf(obs.position.x - bird.position.x) <= clear_radius:
			obs.deactivate()
			_active_obstacles.remove_at(i)
		elif obs.position.x > bird.position.x and obs.position.x < bird.position.x + clear_radius + 160.0:
			obs.configure(lerpf(obs.gap_center_y, safe_y, 0.5), obs.gap_height, obs.scroll_speed)
		i -= 1


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _on_obstacle_scored(is_perfect: bool, is_near_miss: bool = false) -> void:
	GameManager.add_score(1, is_perfect)
	bird.on_obstacle_passed()
	bird.play_obstacle_pass_reaction(is_perfect, is_near_miss)
	if is_perfect and SaveManager != null:
		SaveManager.record_perfect_pass()
	if is_near_miss:
		_run_near_misses += 1

	# Daily Challenge target celebration!
	if _mode_id == "daily_challenge" and not _daily_target_announced and SaveManager != null:
		var target := SaveManager.get_daily_challenge_target()
		if hud.has_method("update_daily_challenge_progress"):
			hud.call("update_daily_challenge_progress", GameManager.current_score, target)
		if GameManager.current_score >= target:
			_daily_target_announced = true
			bird.play_milestone_reaction()
			if hud.has_method("show_floating_text"):
				hud.call("show_floating_text", "DAILY GOAL CLEARED!", Color(0.76, 0.54, 1.0), Vector2(360.0, 290.0), true)
			if AudioManager != null:
				AudioManager.play_new_best()

	var boost_mult := 2 if (SaveManager != null and SaveManager.has_coin_boost()) else 1
	var mult := bird.get_coin_value_multiplier() * boost_mult
	var base_coins := maxi(1, _economy_config.obstacle_pair_coin_reward) + (1 if is_near_miss else 0)
	var pair_coins := base_coins * mult
	GameManager.add_run_coin(pair_coins, false, mult > 1 or is_near_miss)
	bird.on_coin_collected(pair_coins, false)

	if hud.has_method("spawn_flying_coin"):
		hud.call("spawn_flying_coin", bird.global_position + Vector2(12.0, -18.0), pair_coins)

	if hud.has_method("show_floating_text"):
		var coin_msg := "+%d x%d!" % [pair_coins, mult] if mult > 1 else "+%d" % pair_coins
		hud.call("show_floating_text", coin_msg, Color(1.0, 0.88, 0.24), bird.global_position + Vector2(36.0, -48.0), false)
		if is_perfect:
			hud.call("show_floating_text", "PERFECT!", Color(1.0, 0.96, 0.42), bird.global_position + Vector2(0.0, -86.0), false)
		elif is_near_miss:
			hud.call("show_floating_text", "NEAR MISS! +%d" % mult, Color(1.0, 0.56, 0.18), bird.global_position + Vector2(0.0, -86.0), false)
			_trigger_shake(4.5, 0.10)

	# Celebrate every 10-point milestone!
	if GameManager.current_score > 0 and GameManager.current_score % 10 == 0:
		bird.play_milestone_reaction()
		if hud.has_method("trigger_milestone_celebration"):
			hud.call("trigger_milestone_celebration", GameManager.current_score)


func _on_coin_collected(world_pos: Vector2, was_magnetized: bool) -> void:
	var boost_mult := 2 if (SaveManager != null and SaveManager.has_coin_boost()) else 1
	var mult := bird.get_coin_value_multiplier() * boost_mult
	var total := maxi(1, _economy_config.floating_coin_reward) * mult
	GameManager.add_run_coin(total, true, mult > 1)
	bird.on_coin_collected(total, was_magnetized)
	bird.play_coin_collect_reaction(mult > 1)

	if hud.has_method("spawn_flying_coin"):
		hud.call("spawn_flying_coin", world_pos, total)

	if hud.has_method("show_floating_text"):
		var msg := "+%d x%d!" % [total, mult] if mult > 1 else "+1 COIN"
		hud.call("show_floating_text", msg, Color(1.0, 0.86, 0.20), world_pos + Vector2(0.0, -34.0), false)


func _on_powerup_collected(pu_type: String, _world_pos: Vector2) -> void:
	bird.grant_powerup(pu_type)


func _on_obstacle_bird_hit() -> void:
	var absorbed := bird.try_absorb_hit(false)
	if absorbed.is_empty():
		if _mode_id == "time_attack":
			_on_time_attack_hit(false)
		else:
			bird.trigger_death()
	elif absorbed == "shield":
		_trigger_shake(10.0, 0.22)


func _on_time_attack_hit(from_ground: bool) -> void:
	if GameManager.state != GameManager.GameState.PLAYING:
		return
	_time_attack_remaining = maxf(0.0, _time_attack_remaining - TIME_ATTACK_PENALTY)
	bird.apply_time_attack_hit_recovery(from_ground)
	_trigger_shake(12.0, 0.24)
	if hud.has_method("play_impact_flash"):
		hud.call("play_impact_flash")
	if hud.has_method("update_time_attack_timer"):
		hud.call("update_time_attack_timer", _time_attack_remaining)
	if hud.has_method("show_floating_text"):
		hud.call("show_floating_text", "-3s PENALTY!", Color(1.0, 0.32, 0.28), bird.global_position + Vector2(0.0, -76.0), true)
	if _time_attack_remaining <= 0.0:
		_finish_time_attack_run()


func _on_bird_ability_hud_updated(info: Dictionary) -> void:
	if hud.has_method("update_ability_hud"):
		hud.call("update_ability_hud", info)


func _on_bird_powerups_hud_updated(info: Dictionary) -> void:
	if hud.has_method("update_powerups_hud"):
		hud.call("update_powerups_hud", info)


func _on_bird_ability_triggered(popup_text: String, popup_color: Color) -> void:
	if hud.has_method("show_floating_text"):
		hud.call("show_floating_text", popup_text, popup_color, bird.global_position + Vector2(0.0, -84.0), true)


func _on_bird_frost_intensity_changed(intensity: float) -> void:
	if hud.has_method("set_frost_intensity"):
		hud.call("set_frost_intensity", intensity)


func _on_hud_ability_pressed() -> void:
	if GameManager.state == GameManager.GameState.PLAYING:
		bird.try_activate_ability()


func _on_bird_died() -> void:
	if GameManager.state == GameManager.GameState.GAME_OVER:
		return
	parallax.is_scrolling = false
	for obs in _active_obstacles:
		obs.is_moving = false
	for coin in _active_coins:
		coin.is_moving = false
	for pu in _active_powerups:
		pu.is_moving = false
	_trigger_shake(16.0, 0.30)
	_game_over_lock_timer = 0.55
	if hud.has_method("play_impact_flash"):
		hud.call("play_impact_flash")
	_play_death_slowmo()
	GameManager.finish_run(_run_survival_sec, bird.active_bird_id, _run_near_misses)


func _play_death_slowmo() -> void:
	Engine.time_scale = 0.28
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_interval(0.24)
	tw.tween_property(Engine, "time_scale", 1.0, 0.26).set_ease(Tween.EASE_OUT)


func _trigger_shake(strength: float, duration: float) -> void:
	_shake_strength = strength
	_shake_time = duration


func get_obstacle_debug_stats() -> Dictionary:
	var bounds := _get_visible_world_bounds()
	var xs: Array[float] = []
	for obs in _active_obstacles:
		xs.append(obs.position.x)
	xs.sort()
	return {
		"visible_left": bounds.x,
		"visible_right": bounds.y,
		"active_count": _active_obstacles.size(),
		"pool_size": _obstacle_pool.size(),
		"total_spawned": _total_obstacles_spawned,
		"positions_x": xs,
	}
