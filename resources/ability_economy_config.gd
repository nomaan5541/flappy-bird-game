class_name AbilityEconomyConfig
extends Resource
## Centralized configurable timing, balance, and coin economy parameters
## for all eight Skyward: Feather Quest birds and progression rewards.

const DEFAULT_PATH := "res://resources/ability_economy_config.tres"

@export_group("Bird Unlock Prices (Coins)")
@export var price_sky_robin: int = 0
@export var price_gale_swift: int = 400
@export var price_neon_jay: int = 700
@export var price_golden_finch: int = 1200
@export var price_starling: int = 1500
@export var price_frost_owl: int = 1800
@export var price_shadow_wing: int = 2200
@export var price_ember_phoenix: int = 2500

@export_group("Coin Rewards")
@export var obstacle_pair_coin_reward: int = 1
@export var floating_coin_reward: int = 1
@export var new_best_coin_reward: int = 50
@export var easy_mission_coins: int = 50
@export var medium_mission_coins: int = 100
@export var hard_mission_coins: int = 175
@export var all_missions_bonus_coins: int = 150
@export var daily_login_base_coins: int = 25
@export var daily_login_step_coins: int = 15
@export var daily_login_max_coins: int = 100

@export_group("Gale Swift - Feather Dash")
@export var dash_duration: float = 1.4
@export var dash_cooldown: float = 18.0
@export var dash_speed_multiplier: float = 1.42

@export_group("Neon Jay - Aegis Shield")
@export var shield_duration: float = 8.0
@export var shield_cooldown: float = 24.0
@export var shield_post_break_grace: float = 0.45

@export_group("Ember Phoenix - Phoenix Revival")
@export var phoenix_revival_delay: float = 1.2
@export var phoenix_post_revive_invuln: float = 2.0
@export var phoenix_safe_clear_radius: float = 290.0

@export_group("Shadow Wing - Ghost Phase")
@export var ghost_duration: float = 2.5
@export var ghost_cooldown: float = 28.0
@export var ghost_reform_fade_time: float = 0.3
@export var ghost_max_safety_extend: float = 0.65

@export_group("Golden Finch - Coin Aura")
@export var coin_aura_duration: float = 10.0
@export var coin_aura_cooldown: float = 25.0
@export var coin_aura_multiplier: int = 2

@export_group("Frost Owl - Chill Breeze")
@export var chill_breeze_duration: float = 5.0
@export var chill_breeze_cooldown: float = 25.0
@export var chill_breeze_speed_multiplier: float = 0.60

@export_group("Starling - Coin Magnet")
@export var coin_magnet_duration: float = 8.0
@export var coin_magnet_cooldown: float = 22.0
@export var coin_magnet_radius: float = 220.0
@export var coin_magnet_pull_speed: float = 560.0


static var _cached: AbilityEconomyConfig


static func load_default() -> AbilityEconomyConfig:
	if _cached != null:
		return _cached
	if ResourceLoader.exists(DEFAULT_PATH):
		var loaded := load(DEFAULT_PATH)
		if loaded is AbilityEconomyConfig:
			_cached = loaded
			return _cached
	_cached = AbilityEconomyConfig.new()
	return _cached


func get_bird_price(bird_id: String) -> int:
	match bird_id:
		"sky_robin":
			return price_sky_robin
		"gale_swift":
			return price_gale_swift
		"neon_jay":
			return price_neon_jay
		"golden_finch":
			return price_golden_finch
		"starling":
			return price_starling
		"frost_owl":
			return price_frost_owl
		"shadow_wing":
			return price_shadow_wing
		"ember_phoenix":
			return price_ember_phoenix
	return 0


func get_ability_duration(ability_id: String) -> float:
	match ability_id:
		"feather_dash":
			return dash_duration
		"aegis_shield":
			return shield_duration
		"phoenix_revival":
			return phoenix_post_revive_invuln
		"ghost_phase":
			return ghost_duration
		"coin_aura":
			return coin_aura_duration
		"chill_breeze":
			return chill_breeze_duration
		"coin_magnet":
			return coin_magnet_duration
	return 0.0


func get_ability_cooldown(ability_id: String) -> float:
	match ability_id:
		"feather_dash":
			return dash_cooldown
		"aegis_shield":
			return shield_cooldown
		"ghost_phase":
			return ghost_cooldown
		"coin_aura":
			return coin_aura_cooldown
		"chill_breeze":
			return chill_breeze_cooldown
		"coin_magnet":
			return coin_magnet_cooldown
	return 0.0
