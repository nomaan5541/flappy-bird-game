extends Node
## Persistent player progression, settings, bird mastery, and lifetime records.
## Uses PillowfortStorage so progress survives reloads and updates in the web player.

signal save_loaded
signal profile_changed

const KEY_PROFILE := "sfq_profile_v1"
const KEY_RECORDS := "sfq_records_v1"

const LEGACY_BIRD_ID_MAP := {
	"suncrest": "golden_finch",
	"frost_crest": "frost_owl",
	"starlight_owl": "starling",
}

const DEFAULT_PROFILE := {
	"schemaVersion": 5,
	"coins": 25,
	"gems": 10,
	"xp": 0,
	"selectedBirdId": "sky_robin",
	"unlockedBirds": ["sky_robin"],
	"selectedWorldId": "emerald_valley",
	"unlockedWorlds": ["emerald_valley"],
	"selectedModeId": "classic",
	"dailyChallengeCompletedDate": "",
	"selectedHatId": "none",
	"unlockedHats": ["none"],
	"selectedTrailId": "none",
	"unlockedTrails": ["none"],
	"selectedAccessoryId": "none",
	"unlockedAccessories": ["none"],
	"dailyRewardDay": 0,
	"dailyRewardClaimedToday": false,
	"dailyBonusDateKey": "",
	"dailyBonusStreakDay": 0,
	"lastFreeSpinDate": "",
	"coinBoostRuns": 0,
	"dailyDateKey": "",
	"dailyStats": {
		"obstacles": 0,
		"coins": 0,
		"runs": 0,
		"abilities": 0,
		"bestScore": 0,
		"bestSurvivalSec": 0,
		"perfectPasses": 0,
	},
	"dailyClaimedMissions": [],
	"dailyClaimedChests": [],
	"weeklyKey": "",
	"weeklyStats": {
		"score": 0,
		"runs": 0,
		"coins": 0,
		"birdsUsed": [],
	},
	"weeklyClaimedMissions": [],
	"claimedAchievements": [],
	"claimedMissions": [],
	"claimedAllMissionsBonus": false,
	"birdMastery": {},
	"musicEnabled": true,
	"sfxEnabled": true,
	"musicVolume": 0.85,
	"sfxVolume": 0.90,
	"hapticsEnabled": true,
}

const DEFAULT_RECORDS := {
	"schemaVersion": 4,
	"personalBest": 0,
	"modeBests": {
		"classic": 0,
		"coin_rush": 0,
		"time_attack": 0,
		"nightmare": 0,
		"daily_challenge": 0,
	},
	"worldBests": {},
	"birdRuns": {},
	"totalRuns": 0,
	"totalObstaclesPassed": 0,
	"totalCoinsEarned": 0,
	"totalAbilitiesUsed": 0,
	"totalPerfectPasses": 0,
	"totalNearMisses": 0,
	"bestSurvivalSec": 0,
}

const BIRD_CATALOG := [
	{
		"id": "sky_robin",
		"name": "Sky Robin",
		"title": "The Little Adventurer",
		"rarity": "Common",
		"rarity_color": Color(0.18, 0.72, 0.56),
		"currency": "coins",
		"cost": 0,
		"icon_path": "res://assets/birds/sky_robin.png",
		"sheet_path": "res://assets/birds/sky_robin_flap_5x5.png",
		"sheet_cols": 5,
		"sheet_frame_w": 492,
		"sheet_frame_h": 492,
		"sheet_total_frames": 25,
		"idle_frames": [12, 13, 14, 15, 16, 17, 18, 19, 11],
		"flap_frames": [12, 13, 14, 15, 16, 17, 18, 19, 11],
		"blink_frame": 4,
		"hurt_frame": 17,
		"idle_fps": 9.5,
		"flap_fps": 12.0,
		"flap_boost_fps": 17.0,
		"use_spritesheet": true,
		"visual_scale": 0.25,
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"feather_color": Color(0.25, 0.84, 0.82, 0.92),
		"accent_color": Color(0.22, 0.78, 0.76),
		"showcase_theme": "valley",
		"ability_id": "balanced_flight",
		"ability_name": "Balanced Flight",
		"ability_type": "PASSIVE",
		"ability_desc": "Stable, predictable flight physics — the classic reference flyer.",
	},
	{
		"id": "gale_swift",
		"name": "Gale Swift",
		"title": "The Speed Demon",
		"rarity": "Rare",
		"rarity_color": Color(0.16, 0.58, 0.94),
		"currency": "coins",
		"cost": 400,
		"icon_path": "res://assets/birds/gale_swift.png",
		"sheet_path": "res://assets/birds/gale_swift_flap_6x5.png",
		"sheet_cols": 6,
		"sheet_frame_w": 503,
		"sheet_frame_h": 503,
		"sheet_total_frames": 28,
		"idle_frames": [14, 15, 16, 17, 18, 19, 20, 21, 22],
		"flap_frames": [14, 15, 16, 17, 18, 19, 20, 21, 22],
		"blink_frame": 16,
		"hurt_frame": 18,
		"idle_fps": 11.0,
		"flap_fps": 13.5,
		"flap_boost_fps": 19.0,
		"use_spritesheet": true,
		"visual_scale": 0.25,
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"feather_color": Color(0.32, 0.84, 1.0, 0.94),
		"accent_color": Color(0.20, 0.74, 0.98),
		"showcase_theme": "wind",
		"ability_id": "feather_dash",
		"ability_name": "Feather Dash",
		"ability_type": "ACTIVE",
		"ability_desc": "Controlled forward wind dash for 1.4s with smooth speed surge (18s CD).",
	},
	{
		"id": "neon_jay",
		"name": "Neon Jay",
		"title": "The Electric Guardian",
		"rarity": "Rare",
		"rarity_color": Color(0.16, 0.58, 0.94),
		"currency": "coins",
		"cost": 700,
		"icon_path": "res://assets/birds/neon_jay.png",
		"sheet_path": "res://assets/birds/neon_jay_flap_6x5.png",
		"sheet_cols": 6,
		"sheet_frame_w": 559,
		"sheet_frame_h": 559,
		"sheet_total_frames": 26,
		"idle_frames": [8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19],
		"flap_frames": [8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19],
		"blink_frame": 11,
		"hurt_frame": 14,
		"idle_fps": 10.5,
		"flap_fps": 13.0,
		"flap_boost_fps": 18.0,
		"use_spritesheet": true,
		"visual_scale": 0.23,
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"feather_color": Color(0.22, 0.94, 1.0, 0.94),
		"accent_color": Color(0.18, 0.88, 0.98),
		"showcase_theme": "electric",
		"ability_id": "aegis_shield",
		"ability_name": "Aegis Shield",
		"ability_type": "ACTIVE",
		"ability_desc": "Cyan energy bubble absorbs 1 obstacle hit or lasts 8s (24s CD).",
	},
	{
		"id": "golden_finch",
		"name": "Golden Finch",
		"title": "The Treasure Collector",
		"rarity": "Epic",
		"rarity_color": Color(0.62, 0.30, 0.90),
		"currency": "coins",
		"cost": 1200,
		"icon_path": "res://assets/birds/golden_finch.png",
		"sheet_path": "res://assets/birds/golden_finch_flap_6x5.png",
		"sheet_cols": 6,
		"sheet_frame_w": 566,
		"sheet_frame_h": 566,
		"sheet_total_frames": 27,
		"idle_frames": [15, 16, 17, 18, 19, 20, 21, 22],
		"flap_frames": [15, 16, 17, 18, 19, 20, 21, 22],
		"blink_frame": 17,
		"hurt_frame": 19,
		"idle_fps": 9.5,
		"flap_fps": 11.5,
		"flap_boost_fps": 16.5,
		"use_spritesheet": true,
		"visual_scale": 0.23,
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"feather_color": Color(1.0, 0.82, 0.22, 0.95),
		"accent_color": Color(0.96, 0.74, 0.14),
		"showcase_theme": "treasure",
		"ability_id": "coin_aura",
		"ability_name": "Coin Aura",
		"ability_type": "ACTIVE",
		"ability_desc": "2x coin multiplier on all gameplay coins for 10s (25s CD).",
	},
	{
		"id": "starling",
		"name": "Starling",
		"title": "The Magical Collector",
		"rarity": "Epic",
		"rarity_color": Color(0.62, 0.30, 0.90),
		"currency": "coins",
		"cost": 1500,
		"icon_path": "res://assets/birds/starling.png",
		"sheet_path": "res://assets/birds/starling_flap_6x5.png",
		"sheet_cols": 6,
		"sheet_frame_w": 543,
		"sheet_frame_h": 543,
		"sheet_total_frames": 28,
		"idle_frames": [12, 13, 14, 15, 16, 17, 18, 19, 11],
		"flap_frames": [12, 13, 14, 15, 16, 17, 18, 19, 11],
		"blink_frame": 14,
		"hurt_frame": 16,
		"idle_fps": 10.5,
		"flap_fps": 12.5,
		"flap_boost_fps": 17.5,
		"use_spritesheet": true,
		"visual_scale": 0.235,
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"feather_color": Color(0.92, 0.44, 0.96, 0.94),
		"accent_color": Color(0.84, 0.38, 0.94),
		"showcase_theme": "starlight",
		"ability_id": "coin_magnet",
		"ability_name": "Coin Magnet",
		"ability_type": "ACTIVE",
		"ability_desc": "Magnetic field pulls nearby coins smoothly for 8s (22s CD).",
	},
	{
		"id": "frost_owl",
		"name": "Frost Owl",
		"title": "The Ice Guardian",
		"rarity": "Epic",
		"rarity_color": Color(0.62, 0.30, 0.90),
		"currency": "coins",
		"cost": 1800,
		"icon_path": "res://assets/birds/frost_owl.png",
		"sheet_path": "res://assets/birds/frost_owl_flap_6x5.png",
		"sheet_cols": 6,
		"sheet_frame_w": 530,
		"sheet_frame_h": 530,
		"sheet_total_frames": 26,
		"idle_frames": [12, 14, 15, 16, 17, 18, 19, 20, 21, 22],
		"flap_frames": [12, 14, 15, 16, 17, 18, 19, 20, 21, 22],
		"blink_frame": 15,
		"hurt_frame": 17,
		"idle_fps": 8.5,
		"flap_fps": 10.5,
		"flap_boost_fps": 15.0,
		"use_spritesheet": true,
		"visual_scale": 0.24,
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"feather_color": Color(0.64, 0.92, 1.0, 0.94),
		"accent_color": Color(0.36, 0.80, 0.98),
		"showcase_theme": "frost",
		"ability_id": "chill_breeze",
		"ability_name": "Chill Breeze",
		"ability_type": "ACTIVE",
		"ability_desc": "Slows approaching obstacles to 60% speed for 5s (25s CD).",
	},
	{
		"id": "shadow_wing",
		"name": "Shadow Wing",
		"title": "The Phantom",
		"rarity": "Legendary",
		"rarity_color": Color(0.92, 0.56, 0.08),
		"currency": "coins",
		"cost": 2200,
		"icon_path": "res://assets/birds/shadow_wing.png",
		"sheet_path": "res://assets/birds/shadow_wing_flap_6x5.png",
		"sheet_cols": 6,
		"sheet_frame_w": 490,
		"sheet_frame_h": 490,
		"sheet_total_frames": 28,
		"idle_frames": [7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17],
		"flap_frames": [7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17],
		"blink_frame": 10,
		"hurt_frame": 13,
		"idle_fps": 9.5,
		"flap_fps": 11.5,
		"flap_boost_fps": 16.5,
		"use_spritesheet": true,
		"visual_scale": 0.25,
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"feather_color": Color(0.66, 0.38, 0.98, 0.94),
		"accent_color": Color(0.60, 0.32, 0.96),
		"showcase_theme": "shadow",
		"ability_id": "ghost_phase",
		"ability_name": "Ghost Phase",
		"ability_type": "ACTIVE",
		"ability_desc": "Phase through obstacles while collecting coins for 2.5s (28s CD).",
	},
	{
		"id": "ember_phoenix",
		"name": "Ember Phoenix",
		"title": "The Legendary Flame",
		"rarity": "Legendary",
		"rarity_color": Color(0.92, 0.56, 0.08),
		"currency": "coins",
		"cost": 2500,
		"icon_path": "res://assets/birds/ember_phoenix.png",
		"sheet_path": "res://assets/birds/ember_phoenix_flap_6x5.png",
		"sheet_cols": 6,
		"sheet_frame_w": 614,
		"sheet_frame_h": 614,
		"sheet_total_frames": 29,
		"idle_frames": [15, 16, 17, 18, 19, 20, 21, 22, 23],
		"flap_frames": [15, 16, 17, 18, 19, 20, 21, 22, 23],
		"blink_frame": 17,
		"hurt_frame": 18,
		"idle_fps": 9.5,
		"flap_fps": 12.0,
		"flap_boost_fps": 17.5,
		"use_spritesheet": true,
		"visual_scale": 0.215,
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"feather_color": Color(1.0, 0.44, 0.14, 0.95),
		"accent_color": Color(0.98, 0.42, 0.12),
		"showcase_theme": "volcanic",
		"ability_id": "phoenix_revival",
		"ability_name": "Phoenix Revival",
		"ability_type": "AUTO",
		"ability_desc": "Auto-revives once per run with flame burst & 2s safety.",
	},
]

const PAID_SPIN_COST := 150
const DAILY_CHALLENGE_TARGET_SCORE := 15
const DAILY_CHALLENGE_REWARD_COINS := 200
const DAILY_CHALLENGE_REWARD_GEMS := 10

const GAME_MODES := [
	{
		"id": "classic",
		"name": "Classic Flight",
		"card_name": "Classic Flight",
		"badge": "CLASSIC FLIGHT",
		"short": "CLASSIC",
		"tag": "Classic Arcade",
		"desc": "Standard one-touch flying through Emerald Valley.",
		"preview_path": "res://assets/modes/mode_classic.jpg",
		"accent": Color(0.14, 0.72, 0.38),
		"border": Color(0.08, 0.44, 0.22),
		"atmosphere_tint": Color(1.0, 1.0, 1.0, 1.0),
		"overlay_color": Color(0.14, 0.72, 0.38, 0.0),
		"scroll_speed": 115.0,
	},
	{
		"id": "coin_rush",
		"name": "Coin Rush",
		"card_name": "Coin Rush",
		"badge": "COIN RUSH",
		"short": "COIN RUSH",
		"tag": "2x Coin Arcs",
		"desc": "Extra floating coin arcs & bonus coin clusters everywhere!",
		"preview_path": "res://assets/modes/mode_coin_rush.jpg",
		"accent": Color(0.95, 0.66, 0.10),
		"border": Color(0.68, 0.40, 0.04),
		"atmosphere_tint": Color(1.06, 0.97, 0.80, 1.0),
		"overlay_color": Color(1.0, 0.76, 0.14, 0.10),
		"scroll_speed": 132.0,
	},
	{
		"id": "time_attack",
		"name": "Time Attack",
		"card_name": "Time Attack",
		"badge": "TIME ATTACK • 60s",
		"short": "TIME ATTACK",
		"tag": "60s Sprint",
		"desc": "60-second sprint! Hits cost -3s + brief shield instead of KO.",
		"preview_path": "res://assets/modes/mode_time_attack.jpg",
		"accent": Color(0.14, 0.64, 0.96),
		"border": Color(0.06, 0.38, 0.68),
		"atmosphere_tint": Color(0.86, 0.96, 1.12, 1.0),
		"overlay_color": Color(0.10, 0.66, 1.0, 0.12),
		"scroll_speed": 165.0,
	},
	{
		"id": "nightmare",
		"name": "Nightmare Mode",
		"card_name": "Nightmare",
		"badge": "NIGHTMARE MODE",
		"short": "NIGHTMARE",
		"tag": "Narrow & Fast",
		"desc": "Faster scroll, tighter gaps, stormy skies & glowing pillars.",
		"preview_path": "res://assets/modes/mode_nightmare.jpg",
		"accent": Color(0.86, 0.18, 0.38),
		"border": Color(0.52, 0.08, 0.22),
		"atmosphere_tint": Color(0.60, 0.50, 0.74, 1.0),
		"overlay_color": Color(0.42, 0.06, 0.22, 0.22),
		"scroll_speed": 188.0,
	},
	{
		"id": "daily_challenge",
		"name": "Daily Challenge",
		"card_name": "Daily Run",
		"badge": "DAILY CHALLENGE",
		"short": "DAILY RUN",
		"tag": "Daily Seed",
		"desc": "Today's seeded course! Score 15+ for +200 Coins & +10 Gems.",
		"preview_path": "res://assets/modes/mode_daily_challenge.jpg",
		"accent": Color(0.60, 0.32, 0.94),
		"border": Color(0.36, 0.14, 0.64),
		"atmosphere_tint": Color(0.92, 0.85, 1.08, 1.0),
		"overlay_color": Color(0.46, 0.20, 0.82, 0.12),
		"scroll_speed": 124.0,
	},
]

const HAT_CATALOG := [
	{
		"id": "none",
		"name": "No Hat",
		"rarity": "Common",
		"rarity_color": Color(0.44, 0.52, 0.60),
		"currency": "coins",
		"cost": 0,
		"icon_path": "",
		"offset": Vector2(0.0, -34.0),
		"scale": 0.46,
		"is_floating": false,
	},
	{
		"id": "aviator",
		"name": "Aviator Goggles",
		"rarity": "Common",
		"rarity_color": Color(0.18, 0.72, 0.56),
		"currency": "coins",
		"cost": 150,
		"icon_path": "res://assets/cosmetics/hat_aviator.png",
		"offset": Vector2(4.0, -32.0),
		"scale": 0.48,
		"is_floating": false,
	},
	{
		"id": "party",
		"name": "Party Hat",
		"rarity": "Common",
		"rarity_color": Color(0.18, 0.72, 0.56),
		"currency": "coins",
		"cost": 250,
		"icon_path": "res://assets/cosmetics/hat_party.png",
		"offset": Vector2(2.0, -40.0),
		"scale": 0.46,
		"is_floating": false,
	},
	{
		"id": "pirate",
		"name": "Captain Tricorne",
		"rarity": "Rare",
		"rarity_color": Color(0.16, 0.58, 0.94),
		"currency": "coins",
		"cost": 350,
		"icon_path": "res://assets/cosmetics/hat_pirate.png",
		"offset": Vector2(2.0, -38.0),
		"scale": 0.48,
		"is_floating": false,
	},
	{
		"id": "wizard",
		"name": "Wizard Hat",
		"rarity": "Rare",
		"rarity_color": Color(0.16, 0.58, 0.94),
		"currency": "coins",
		"cost": 450,
		"icon_path": "res://assets/cosmetics/hat_wizard.png",
		"offset": Vector2(0.0, -40.0),
		"scale": 0.56,
		"is_floating": false,
	},
	{
		"id": "viking",
		"name": "Frost Viking Helm",
		"rarity": "Rare",
		"rarity_color": Color(0.16, 0.58, 0.94),
		"currency": "coins",
		"cost": 550,
		"icon_path": "res://assets/cosmetics/hat_viking.png",
		"offset": Vector2(0.0, -36.0),
		"scale": 0.42,
		"is_floating": false,
	},
	{
		"id": "astro",
		"name": "Star Helmet",
		"rarity": "Epic",
		"rarity_color": Color(0.62, 0.30, 0.90),
		"currency": "gems",
		"cost": 10,
		"icon_path": "res://assets/cosmetics/hat_astro.png",
		"offset": Vector2(4.0, -24.0),
		"scale": 0.44,
		"is_floating": false,
	},
	{
		"id": "crown",
		"name": "Royal Crown",
		"rarity": "Epic",
		"rarity_color": Color(0.62, 0.30, 0.90),
		"currency": "gems",
		"cost": 12,
		"icon_path": "res://assets/cosmetics/hat_crown.png",
		"offset": Vector2(2.0, -36.0),
		"scale": 0.46,
		"is_floating": false,
	},
	{
		"id": "halo",
		"name": "Golden Halo",
		"rarity": "Legendary",
		"rarity_color": Color(0.92, 0.56, 0.08),
		"currency": "gems",
		"cost": 20,
		"icon_path": "res://assets/cosmetics/hat_halo.png",
		"offset": Vector2(0.0, -48.0),
		"scale": 0.48,
		"is_floating": true,
	},
	{
		"id": "phoenix_crest",
		"name": "Flame Tiara",
		"rarity": "Legendary",
		"rarity_color": Color(0.92, 0.56, 0.08),
		"currency": "gems",
		"cost": 25,
		"icon_path": "res://assets/cosmetics/hat_phoenix_crest.png",
		"offset": Vector2(2.0, -42.0),
		"scale": 0.44,
		"is_floating": true,
	},
]

const TRAIL_CATALOG := [
	{
		"id": "none",
		"name": "Default Feathers",
		"rarity": "Common",
		"rarity_color": Color(0.44, 0.52, 0.60),
		"currency": "coins",
		"cost": 0,
		"desc": "Classic bird feather puffs.",
		"colors": [Color(0.82, 0.92, 0.98)],
	},
	{
		"id": "emerald_leaves",
		"name": "Emerald Leaves",
		"rarity": "Common",
		"rarity_color": Color(0.18, 0.72, 0.56),
		"currency": "coins",
		"cost": 180,
		"desc": "Fluttering valley leaves & golden pollen.",
		"colors": [Color(0.24, 0.86, 0.42, 0.92), Color(0.56, 0.96, 0.40, 0.90), Color(1.0, 0.90, 0.34, 0.88)],
	},
	{
		"id": "bubble",
		"name": "Bubble Stream",
		"rarity": "Common",
		"rarity_color": Color(0.18, 0.72, 0.56),
		"currency": "coins",
		"cost": 200,
		"desc": "Iridescent floating sky bubbles.",
		"colors": [Color(0.48, 0.92, 1.0, 0.88), Color(0.84, 0.98, 1.0, 0.80)],
	},
	{
		"id": "frost_crystals",
		"name": "Frost Crystals",
		"rarity": "Rare",
		"rarity_color": Color(0.16, 0.58, 0.94),
		"currency": "coins",
		"cost": 350,
		"desc": "Shimmering icy snowflakes & diamond frost.",
		"colors": [Color(0.68, 0.94, 1.0, 0.95), Color(0.32, 0.76, 1.0, 0.92), Color(0.95, 0.99, 1.0, 0.94)],
	},
	{
		"id": "fire",
		"name": "Fire Sparks",
		"rarity": "Rare",
		"rarity_color": Color(0.16, 0.58, 0.94),
		"currency": "coins",
		"cost": 400,
		"desc": "Blazing orange and gold ember trail.",
		"colors": [Color(1.0, 0.42, 0.08, 0.95), Color(1.0, 0.84, 0.20, 0.95)],
	},
	{
		"id": "electric_bolts",
		"name": "Volt Surge",
		"rarity": "Epic",
		"rarity_color": Color(0.62, 0.30, 0.90),
		"currency": "coins",
		"cost": 650,
		"desc": "Crackling neon cyan & violet lightning stream!",
		"colors": [Color(0.18, 0.96, 1.0, 0.96), Color(0.46, 0.52, 1.0, 0.94), Color(0.82, 0.36, 1.0, 0.94)],
	},
	{
		"id": "sakura_petals",
		"name": "Blossom Breeze",
		"rarity": "Epic",
		"rarity_color": Color(0.62, 0.30, 0.90),
		"currency": "gems",
		"cost": 12,
		"desc": "Drifting pink petals & warm sunlit sparkles.",
		"colors": [Color(1.0, 0.62, 0.82, 0.94), Color(1.0, 0.84, 0.92, 0.92), Color(1.0, 0.92, 0.56, 0.90)],
	},
	{
		"id": "starlight",
		"name": "Starlight",
		"rarity": "Epic",
		"rarity_color": Color(0.62, 0.30, 0.90),
		"currency": "gems",
		"cost": 14,
		"desc": "Shimmering cosmic stars and stardust.",
		"colors": [Color(0.96, 0.74, 1.0, 0.95), Color(0.52, 0.92, 1.0, 0.95), Color(1.0, 0.96, 0.52, 0.95)],
	},
	{
		"id": "rainbow",
		"name": "Rainbow Ribbon",
		"rarity": "Legendary",
		"rarity_color": Color(0.92, 0.56, 0.08),
		"currency": "gems",
		"cost": 22,
		"desc": "Vibrant flowing prismatic ribbon trail!",
		"colors": [
			Color(1.0, 0.28, 0.34), Color(1.0, 0.68, 0.16), Color(1.0, 0.94, 0.24),
			Color(0.24, 0.90, 0.46), Color(0.24, 0.72, 1.0), Color(0.72, 0.36, 1.0),
		],
	},
	{
		"id": "aurora_ribbon",
		"name": "Aurora Ribbon",
		"rarity": "Legendary",
		"rarity_color": Color(0.92, 0.56, 0.08),
		"currency": "gems",
		"cost": 24,
		"desc": "Flowing northern-lights silk ribbon & starlight!",
		"colors": [
			Color(0.18, 0.96, 0.76), Color(0.22, 0.78, 1.0),
			Color(0.62, 0.38, 1.0), Color(1.0, 0.46, 0.84),
		],
	},
]

const ACCESSORY_CATALOG := [
	{
		"id": "none",
		"name": "No Accessory",
		"rarity": "Common",
		"rarity_color": Color(0.44, 0.52, 0.60),
		"currency": "coins",
		"cost": 0,
		"icon_path": "",
		"offset": Vector2(0.0, 0.0),
		"scale": 0.40,
		"slot": "none",
	},
	{
		"id": "cool_shades",
		"name": "Sky Shades",
		"rarity": "Common",
		"rarity_color": Color(0.18, 0.72, 0.56),
		"currency": "coins",
		"cost": 180,
		"icon_path": "res://assets/cosmetics/acc_shades.png",
		"offset": Vector2(18.0, -8.0),
		"scale": 0.30,
		"slot": "eyes",
	},
	{
		"id": "adventurer_scarf",
		"name": "Crimson Scarf",
		"rarity": "Rare",
		"rarity_color": Color(0.16, 0.58, 0.94),
		"currency": "coins",
		"cost": 320,
		"icon_path": "res://assets/cosmetics/acc_scarf.png",
		"offset": Vector2(6.0, 14.0),
		"scale": 0.44,
		"slot": "neck",
	},
	{
		"id": "star_pendant",
		"name": "Star Amulet",
		"rarity": "Epic",
		"rarity_color": Color(0.62, 0.30, 0.90),
		"currency": "gems",
		"cost": 10,
		"icon_path": "res://assets/cosmetics/acc_pendant.png",
		"offset": Vector2(14.0, 16.0),
		"scale": 0.30,
		"slot": "neck",
	},
]

const MYSTERY_BOXES := [
	{
		"id": "coin_box",
		"name": "Coin Mystery Box",
		"currency": "coins",
		"cost": 200,
		"icon_path": "res://assets/cosmetics/box_coin.png",
		"accent": Color(0.94, 0.64, 0.12),
		"border": Color(0.68, 0.40, 0.04),
		"desc": "Chance for Coins, Gems, or a random Hat / Trail!",
	},
	{
		"id": "gem_box",
		"name": "Gem Mystery Box",
		"currency": "gems",
		"cost": 15,
		"icon_path": "res://assets/cosmetics/box_gem.png",
		"accent": Color(0.58, 0.30, 0.90),
		"border": Color(0.36, 0.14, 0.62),
		"desc": "High chance for Epic/Legendary Hats & Trails + Big Loot!",
	},
	{
		"id": "royal_box",
		"name": "Royal Treasure Chest",
		"currency": "gems",
		"cost": 25,
		"icon_path": "res://assets/cosmetics/box_royal.png",
		"accent": Color(0.16, 0.52, 0.94),
		"border": Color(0.08, 0.28, 0.62),
		"desc": "Guarantees an UNOWNED Hat or Trail (or huge 800-Coin Royal Jackpot)!",
	},
]

const SHOP_BUNDLES := [
	{
		"id": "sky_explorer_bundle",
		"name": "Sky Explorer Pack",
		"badge": "STARTER DEAL",
		"currency": "coins",
		"cost": 450,
		"icon_path": "res://assets/cosmetics/hat_pirate.png",
		"accent": Color(0.16, 0.72, 0.50),
		"border": Color(0.08, 0.46, 0.28),
		"hats": ["pirate"],
		"trails": ["emerald_leaves"],
		"bonus_coins": 0,
		"bonus_gems": 0,
		"boost_runs": 3,
		"desc": "Captain Tricorne + Emerald Leaves Trail + 3x Double-Coin Runs!",
	},
	{
		"id": "frost_raider_bundle",
		"name": "Frost Raider Pack",
		"badge": "POPULAR",
		"currency": "gems",
		"cost": 18,
		"icon_path": "res://assets/cosmetics/hat_viking.png",
		"accent": Color(0.16, 0.60, 0.94),
		"border": Color(0.08, 0.36, 0.66),
		"hats": ["viking"],
		"trails": ["frost_crystals"],
		"bonus_coins": 300,
		"bonus_gems": 0,
		"boost_runs": 2,
		"desc": "Frost Viking Helm + Frost Crystals Trail + 300 Coins + 2x Boost!",
	},
	{
		"id": "celestial_bundle",
		"name": "Celestial Legend Pack",
		"badge": "BEST VALUE",
		"currency": "gems",
		"cost": 32,
		"icon_path": "res://assets/cosmetics/hat_phoenix_crest.png",
		"accent": Color(0.86, 0.42, 0.14),
		"border": Color(0.58, 0.22, 0.04),
		"hats": ["astro", "phoenix_crest"],
		"trails": ["aurora_ribbon"],
		"bonus_coins": 500,
		"bonus_gems": 0,
		"boost_runs": 5,
		"desc": "Star Helmet + Flame Tiara + Aurora Ribbon + 500 Coins + 5x Boost!",
	},
]

const DAILY_MISSION_POOL := [
	{
		"id": "daily_obstacles_20",
		"title": "Pass 20 Obstacle Pairs",
		"stat": "obstacles",
		"target": 20,
		"reward_coins": 30,
		"reward_gems": 1,
		"reward_xp": 25,
		"points": 20,
		"icon": "res://assets/icons/mission_icon.png",
		"requires_active_bird": false,
		"go_action": "play",
	},
	{
		"id": "daily_coins_15",
		"title": "Collect 15 Coins",
		"stat": "coins",
		"target": 15,
		"reward_coins": 40,
		"reward_gems": 1,
		"reward_xp": 25,
		"points": 20,
		"icon": "res://assets/icons/coin_icon.png",
		"requires_active_bird": false,
		"go_action": "play",
	},
	{
		"id": "daily_runs_3",
		"title": "Complete 3 Runs",
		"stat": "runs",
		"target": 3,
		"reward_coins": 50,
		"reward_gems": 2,
		"reward_xp": 30,
		"points": 20,
		"icon": "res://assets/icons/feather_icon.png",
		"requires_active_bird": false,
		"go_action": "play",
	},
	{
		"id": "daily_score_25",
		"title": "Score 25 Points in One Run",
		"stat": "bestScore",
		"target": 25,
		"reward_coins": 60,
		"reward_gems": 2,
		"reward_xp": 35,
		"points": 20,
		"icon": "res://assets/icons/trophy_icon.png",
		"requires_active_bird": false,
		"go_action": "play",
	},
	{
		"id": "daily_survive_45",
		"title": "Survive 45 Seconds in a Run",
		"stat": "bestSurvivalSec",
		"target": 45,
		"reward_coins": 50,
		"reward_gems": 2,
		"reward_xp": 30,
		"points": 20,
		"icon": "res://assets/icons/feather_icon.png",
		"requires_active_bird": false,
		"go_action": "play",
	},
	{
		"id": "daily_ability_3",
		"title": "Use Any Bird Ability 3 Times",
		"stat": "abilities",
		"target": 3,
		"reward_coins": 40,
		"reward_gems": 2,
		"reward_xp": 30,
		"points": 20,
		"icon": "res://assets/icons/feather_icon.png",
		"requires_active_bird": true,
		"go_action": "play",
	},
	{
		"id": "daily_perfect_5",
		"title": "Land 5 Perfect Center Passes",
		"stat": "perfectPasses",
		"target": 5,
		"reward_coins": 45,
		"reward_gems": 2,
		"reward_xp": 30,
		"points": 20,
		"icon": "res://assets/icons/trophy_icon.png",
		"requires_active_bird": false,
		"go_action": "play",
	},
	{
		"id": "daily_obstacles_30",
		"title": "Pass 30 Obstacle Pairs",
		"stat": "obstacles",
		"target": 30,
		"reward_coins": 55,
		"reward_gems": 2,
		"reward_xp": 35,
		"points": 20,
		"icon": "res://assets/icons/mission_icon.png",
		"requires_active_bird": false,
		"go_action": "play",
	},
]

const DAILY_MILESTONE_CHESTS := [
	{"points": 20, "label": "20", "coins": 25, "gems": 1, "xp": 15, "is_grand": false},
	{"points": 40, "label": "40", "coins": 40, "gems": 2, "xp": 20, "is_grand": false},
	{"points": 60, "label": "60", "coins": 60, "gems": 4, "xp": 30, "is_grand": false},
	{"points": 80, "label": "80", "coins": 80, "gems": 6, "xp": 40, "is_grand": false},
	{"points": 100, "label": "100", "coins": 150, "gems": 12, "xp": 75, "is_grand": true},
]

const WEEKLY_MISSIONS := [
	{
		"id": "weekly_score_300",
		"title": "Score 300 Total Points",
		"stat": "score",
		"target": 300,
		"reward_coins": 300,
		"reward_gems": 5,
		"reward_xp": 100,
		"icon": "res://assets/icons/trophy_icon.png",
		"go_action": "play",
	},
	{
		"id": "weekly_runs_20",
		"title": "Complete 20 Runs",
		"stat": "runs",
		"target": 20,
		"reward_coins": 250,
		"reward_gems": 10,
		"reward_xp": 100,
		"icon": "res://assets/icons/feather_icon.png",
		"go_action": "play",
	},
	{
		"id": "weekly_birds_3",
		"title": "Fly With 3 Different Birds",
		"stat": "birdsUsedCount",
		"target": 3,
		"reward_coins": 200,
		"reward_gems": 8,
		"reward_xp": 80,
		"icon": "res://assets/icons/feather_icon.png",
		"go_action": "birds",
	},
	{
		"id": "weekly_coins_250",
		"title": "Collect 250 Coins",
		"stat": "coins",
		"target": 250,
		"reward_coins": 220,
		"reward_gems": 6,
		"reward_xp": 90,
		"icon": "res://assets/icons/coin_icon.png",
		"go_action": "play",
	},
]

const ACHIEVEMENTS := [
	{
		"id": "ach_first_flight",
		"title": "First Flight",
		"desc": "Complete your very first flight.",
		"stat": "totalRuns",
		"target": 1,
		"reward_coins": 30,
		"reward_gems": 2,
		"reward_xp": 30,
		"secret": false,
		"icon": "res://assets/icons/feather_icon.png",
	},
	{
		"id": "ach_score_10",
		"title": "Rising Flier",
		"desc": "Reach a score of 10 in a single run.",
		"stat": "personalBest",
		"target": 10,
		"reward_coins": 50,
		"reward_gems": 3,
		"reward_xp": 40,
		"secret": false,
		"icon": "res://assets/icons/trophy_icon.png",
	},
	{
		"id": "ach_score_50",
		"title": "Sky Ace",
		"desc": "Reach a score of 50 in a single run.",
		"stat": "personalBest",
		"target": 50,
		"reward_coins": 150,
		"reward_gems": 8,
		"reward_xp": 90,
		"secret": false,
		"icon": "res://assets/icons/trophy_icon.png",
	},
	{
		"id": "ach_score_100",
		"title": "Cloud Legend",
		"desc": "Reach a score of 100 in a single run.",
		"stat": "personalBest",
		"target": 100,
		"reward_coins": 350,
		"reward_gems": 20,
		"reward_xp": 180,
		"secret": false,
		"icon": "res://assets/icons/trophy_icon.png",
	},
	{
		"id": "ach_games_100",
		"title": "Dedicated Flier",
		"desc": "Play 100 total runs.",
		"stat": "totalRuns",
		"target": 100,
		"reward_coins": 300,
		"reward_gems": 15,
		"reward_xp": 150,
		"secret": false,
		"icon": "res://assets/icons/mission_icon.png",
	},
	{
		"id": "ach_obstacles_1000",
		"title": "Gate Master",
		"desc": "Pass 1,000 obstacle pairs total.",
		"stat": "totalObstaclesPassed",
		"target": 1000,
		"reward_coins": 400,
		"reward_gems": 20,
		"reward_xp": 200,
		"secret": false,
		"icon": "res://assets/icons/mission_icon.png",
	},
	{
		"id": "ach_birds_3",
		"title": "Flock Builder",
		"desc": "Unlock 3 birds in your collection.",
		"stat": "unlockedBirdCount",
		"target": 3,
		"reward_coins": 120,
		"reward_gems": 10,
		"reward_xp": 80,
		"secret": false,
		"icon": "res://assets/icons/feather_icon.png",
	},
	{
		"id": "ach_birds_all",
		"title": "Shiny Feather Badge",
		"desc": "Collect all 8 legendary Skyward birds!",
		"stat": "unlockedBirdCount",
		"target": 8,
		"reward_coins": 500,
		"reward_gems": 35,
		"reward_xp": 250,
		"secret": false,
		"icon": "res://assets/icons/trophy_icon.png",
	},
	{
		"id": "ach_secret_perfect_10",
		"title": "Precision Wing",
		"desc": "Land 10 Perfect center passes across your runs.",
		"stat": "totalPerfectPasses",
		"target": 10,
		"reward_coins": 100,
		"reward_gems": 8,
		"reward_xp": 80,
		"secret": true,
		"icon": "res://assets/icons/gem_icon.png",
	},
	{
		"id": "ach_secret_coins_1000",
		"title": "Treasure Hunter",
		"desc": "Earn 1,000 lifetime coins from flights.",
		"stat": "totalCoinsEarned",
		"target": 1000,
		"reward_coins": 200,
		"reward_gems": 15,
		"reward_xp": 120,
		"secret": true,
		"icon": "res://assets/icons/coin_icon.png",
	},
]

const DAILY_BONUS_REWARDS := [
	{"day": 1, "label": "50 Coins", "coins": 50, "gems": 0, "mystery_box": false, "icon": "res://assets/icons/coin_icon.png"},
	{"day": 2, "label": "75 Coins", "coins": 75, "gems": 0, "mystery_box": false, "icon": "res://assets/icons/coin_icon.png"},
	{"day": 3, "label": "8 Gems", "coins": 0, "gems": 8, "mystery_box": false, "icon": "res://assets/icons/gem_icon.png"},
	{"day": 4, "label": "120 Coins", "coins": 120, "gems": 0, "mystery_box": false, "icon": "res://assets/icons/coin_icon.png"},
	{"day": 5, "label": "Mystery Box", "coins": 0, "gems": 0, "mystery_box": true, "icon": "res://assets/icons/gift_icon.png"},
	{"day": 6, "label": "15 Gems", "coins": 0, "gems": 15, "mystery_box": false, "icon": "res://assets/icons/gem_icon.png"},
	{"day": 7, "label": "250 Coins + 25 Gems + Mystery Box", "coins": 250, "gems": 25, "mystery_box": true, "icon": "res://assets/icons/gift_icon.png"},
]

const WHEEL_SLICES := [
	{"id": "coins_50", "label": "50", "sublabel": "COINS", "type": "coins", "amount": 50, "weight": 22, "color": Color(0.20, 0.68, 0.96)},
	{"id": "gems_5", "label": "5", "sublabel": "GEMS", "type": "gems", "amount": 5, "weight": 15, "color": Color(0.94, 0.34, 0.64)},
	{"id": "coins_100", "label": "100", "sublabel": "COINS", "type": "coins", "amount": 100, "weight": 20, "color": Color(0.98, 0.78, 0.16)},
	{"id": "boost_2x", "label": "2x", "sublabel": "BOOST", "type": "boost", "amount": 1, "weight": 14, "color": Color(0.18, 0.78, 0.42)},
	{"id": "coins_250", "label": "250", "sublabel": "COINS", "type": "coins", "amount": 250, "weight": 11, "color": Color(0.96, 0.50, 0.14)},
	{"id": "gems_15", "label": "15", "sublabel": "GEMS", "type": "gems", "amount": 15, "weight": 7, "color": Color(0.56, 0.34, 0.92)},
	{"id": "mystery_box", "label": "MYSTERY", "sublabel": "BOX", "type": "mystery_box", "amount": 1, "weight": 7, "color": Color(0.90, 0.24, 0.28)},
	{"id": "coins_500", "label": "500", "sublabel": "JACKPOT", "type": "coins", "amount": 500, "weight": 4, "color": Color(0.98, 0.64, 0.08)},
]

var economy_config: AbilityEconomyConfig
var profile: Dictionary = DEFAULT_PROFILE.duplicate(true)
var records: Dictionary = DEFAULT_RECORDS.duplicate(true)
var is_loaded: bool = false

var _unsub_auto_save: Callable


func _ready() -> void:
	economy_config = AbilityEconomyConfig.load_default()
	_register_auto_save()
	load_all()


func _exit_tree() -> void:
	if _unsub_auto_save.is_valid():
		_unsub_auto_save.call()


func _register_auto_save() -> void:
	_unsub_auto_save = PillowfortStorage.on_auto_save(func(_reason: String) -> Dictionary:
		return {
			KEY_PROFILE: profile.duplicate(true),
			KEY_RECORDS: records.duplicate(true),
		}
	, {"intervalMs": 10000})


func get_economy_config() -> AbilityEconomyConfig:
	if economy_config == null:
		economy_config = AbilityEconomyConfig.load_default()
	return economy_config


func load_all() -> void:
	var prof_res: Dictionary = await PillowfortStorage.get_value(KEY_PROFILE, null)
	profile = _hydrate_profile(prof_res.get("data", null) if prof_res.get("ok", false) else null)

	var rec_res: Dictionary = await PillowfortStorage.get_value(KEY_RECORDS, null)
	records = _hydrate_records(rec_res.get("data", null) if rec_res.get("ok", false) else null)

	ensure_daily_weekly_fresh(false)
	is_loaded = true
	save_loaded.emit()
	profile_changed.emit()


func save_all() -> void:
	PillowfortStorage.set_value(KEY_PROFILE, profile.duplicate(true))
	PillowfortStorage.set_value(KEY_RECORDS, records.duplicate(true))


func get_today_date_key() -> String:
	var dt := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1))]


func get_current_week_key() -> String:
	var unix_sec := int(Time.get_unix_time_from_system())
	# Epoch week bucket (Thursday-aligned ISO-style 7-day bucket)
	var week_num := int((unix_sec + 259200) / 604800)
	return "W%d" % week_num


func ensure_daily_weekly_fresh(should_save: bool = true) -> void:
	var changed := false
	var today := get_today_date_key()
	if str(profile.get("dailyDateKey", "")) != today:
		profile["dailyDateKey"] = today
		profile["dailyStats"] = {
			"obstacles": 0,
			"coins": 0,
			"runs": 0,
			"abilities": 0,
			"bestScore": 0,
			"bestSurvivalSec": 0,
			"perfectPasses": 0,
		}
		profile["dailyClaimedMissions"] = []
		profile["dailyClaimedChests"] = []
		changed = true

	var week := get_current_week_key()
	if str(profile.get("weeklyKey", "")) != week:
		profile["weeklyKey"] = week
		profile["weeklyStats"] = {
			"score": 0,
			"runs": 0,
			"coins": 0,
			"birdsUsed": [],
		}
		profile["weeklyClaimedMissions"] = []
		changed = true

	if changed and should_save:
		save_all()


func record_run_result(score: int, coins_earned: int, survival_sec: float = 0.0, bird_id: String = "", mode_id: String = "classic", near_misses: int = 0, world_id: String = "") -> Dictionary:
	ensure_daily_weekly_fresh(false)
	var safe_score: int = maxi(0, score)
	var safe_coins: int = maxi(0, coins_earned)
	var safe_surv: int = maxi(0, int(floorf(survival_sec)))
	var safe_near: int = maxi(0, near_misses)
	var active_bird: String = bird_id if not bird_id.is_empty() else get_selected_bird_id()
	var active_mode: String = mode_id if not mode_id.is_empty() else get_selected_mode_id()
	var active_world: String = world_id if not world_id.is_empty() else get_selected_world_id()
	var cfg := get_economy_config()

	var mode_bests: Dictionary = records.get("modeBests", {})
	if not (mode_bests is Dictionary):
		mode_bests = DEFAULT_RECORDS["modeBests"].duplicate(true)
	var prev_mode_best: int = int(mode_bests.get(active_mode, 0))
	var is_new_mode_best: bool = safe_score > prev_mode_best and safe_score > 0
	if is_new_mode_best:
		mode_bests[active_mode] = safe_score
	records["modeBests"] = mode_bests

	var world_bests: Dictionary = records.get("worldBests", {})
	if not (world_bests is Dictionary):
		world_bests = {}
	var prev_world_best: int = int(world_bests.get(active_world, 0))
	if safe_score > prev_world_best:
		world_bests[active_world] = safe_score
	records["worldBests"] = world_bests

	var bird_runs: Dictionary = records.get("birdRuns", {})
	if not (bird_runs is Dictionary):
		bird_runs = {}
	if not active_bird.is_empty():
		bird_runs[active_bird] = int(bird_runs.get(active_bird, 0)) + 1
	records["birdRuns"] = bird_runs

	var prev_best: int = int(records.get("personalBest", 0))
	var is_new_overall_best: bool = safe_score > prev_best and safe_score > 0
	if is_new_overall_best:
		records["personalBest"] = safe_score

	var is_new_best: bool = is_new_mode_best
	var new_best_bonus: int = maxi(0, cfg.new_best_coin_reward) if is_new_best else 0

	var daily_challenge_cleared := false
	var daily_bonus_coins := 0
	var daily_bonus_gems := 0
	if active_mode == "daily_challenge" and safe_score >= DAILY_CHALLENGE_TARGET_SCORE and not is_daily_challenge_completed_today():
		profile["dailyChallengeCompletedDate"] = get_today_date_key()
		daily_challenge_cleared = true
		daily_bonus_coins = DAILY_CHALLENGE_REWARD_COINS
		daily_bonus_gems = DAILY_CHALLENGE_REWARD_GEMS

	var total_coins_added: int = safe_coins + new_best_bonus + daily_bonus_coins
	records["totalRuns"] = int(records.get("totalRuns", 0)) + 1
	records["totalObstaclesPassed"] = int(records.get("totalObstaclesPassed", 0)) + safe_score
	records["totalCoinsEarned"] = int(records.get("totalCoinsEarned", 0)) + total_coins_added
	records["totalNearMisses"] = int(records.get("totalNearMisses", 0)) + safe_near
	records["bestSurvivalSec"] = maxi(int(records.get("bestSurvivalSec", 0)), safe_surv)

	# Award bird-specific mastery XP from flights and obstacles passed
	if not active_bird.is_empty():
		record_ability_stat(active_bird, "flights", 1)
		if safe_score > 0:
			record_ability_stat(active_bird, "obstacles", safe_score)

	# Update daily mission stats
	var d_stats: Dictionary = profile.get("dailyStats", {})
	if not (d_stats is Dictionary):
		d_stats = {}
	d_stats["obstacles"] = int(d_stats.get("obstacles", 0)) + safe_score
	d_stats["coins"] = int(d_stats.get("coins", 0)) + safe_coins
	d_stats["runs"] = int(d_stats.get("runs", 0)) + 1
	d_stats["bestScore"] = maxi(int(d_stats.get("bestScore", 0)), safe_score)
	d_stats["bestSurvivalSec"] = maxi(int(d_stats.get("bestSurvivalSec", 0)), safe_surv)
	profile["dailyStats"] = d_stats

	# Update weekly mission stats
	var w_stats: Dictionary = profile.get("weeklyStats", {})
	if not (w_stats is Dictionary):
		w_stats = {}
	w_stats["score"] = int(w_stats.get("score", 0)) + safe_score
	w_stats["runs"] = int(w_stats.get("runs", 0)) + 1
	w_stats["coins"] = int(w_stats.get("coins", 0)) + safe_coins
	var birds_used: Array = w_stats.get("birdsUsed", [])
	if not (birds_used is Array):
		birds_used = []
	else:
		birds_used = birds_used.duplicate()
	if not active_bird.is_empty() and not birds_used.has(active_bird):
		birds_used.append(active_bird)
	w_stats["birdsUsed"] = birds_used
	profile["weeklyStats"] = w_stats

	# Consume 1 run of 2x Coin Boost if active
	var boost_runs := get_coin_boost_runs()
	if boost_runs > 0:
		profile["coinBoostRuns"] = maxi(0, boost_runs - 1)

	profile["coins"] = int(profile.get("coins", 0)) + total_coins_added
	if daily_bonus_gems > 0:
		profile["gems"] = int(profile.get("gems", 0)) + daily_bonus_gems
	var xp_gained: int = 10 + safe_score * 8 + safe_coins * 3 + (50 if daily_challenge_cleared else 0)
	profile["xp"] = int(profile.get("xp", 0)) + xp_gained

	save_all()
	profile_changed.emit()
	return {
		"is_new_best": is_new_best,
		"personal_best": int(records["personalBest"]),
		"mode_id": active_mode,
		"mode_best": int(mode_bests.get(active_mode, 0)),
		"total_coins": int(profile["coins"]),
		"new_best_bonus_coins": new_best_bonus,
		"daily_challenge_cleared": daily_challenge_cleared,
		"daily_challenge_bonus_coins": daily_bonus_coins,
		"daily_challenge_bonus_gems": daily_bonus_gems,
		"xp_gained": xp_gained,
		"obstacles_passed": safe_score,
		"near_misses": safe_near,
	}


func record_ability_used() -> void:
	ensure_daily_weekly_fresh(false)
	var d_stats: Dictionary = profile.get("dailyStats", {})
	if not (d_stats is Dictionary):
		d_stats = {}
	d_stats["abilities"] = int(d_stats.get("abilities", 0)) + 1
	profile["dailyStats"] = d_stats
	records["totalAbilitiesUsed"] = int(records.get("totalAbilitiesUsed", 0)) + 1


func record_perfect_pass() -> void:
	ensure_daily_weekly_fresh(false)
	var d_stats: Dictionary = profile.get("dailyStats", {})
	if not (d_stats is Dictionary):
		d_stats = {}
	d_stats["perfectPasses"] = int(d_stats.get("perfectPasses", 0)) + 1
	profile["dailyStats"] = d_stats
	records["totalPerfectPasses"] = int(records.get("totalPerfectPasses", 0)) + 1


func has_coin_boost() -> bool:
	return get_coin_boost_runs() > 0


func get_coin_boost_runs() -> int:
	return maxi(0, int(profile.get("coinBoostRuns", 0)))


func record_ability_stat(bird_id: String, stat_key: String, amount: int = 1) -> void:
	if bird_id.is_empty() or stat_key.is_empty() or amount <= 0:
		return
	var mastery_all: Dictionary = profile.get("birdMastery", {})
	if not (mastery_all is Dictionary):
		mastery_all = {}
	var bird_stats: Dictionary = mastery_all.get(bird_id, {})
	if not (bird_stats is Dictionary):
		bird_stats = {}
	bird_stats[stat_key] = int(bird_stats.get(stat_key, 0)) + amount
	mastery_all[bird_id] = bird_stats
	profile["birdMastery"] = mastery_all


func get_bird_mastery(bird_id: String) -> Dictionary:
	var mastery_all: Variant = profile.get("birdMastery", {})
	if mastery_all is Dictionary and mastery_all.get(bird_id) is Dictionary:
		return (mastery_all[bird_id] as Dictionary).duplicate()
	return {}


func get_bird_mastery_points(bird_id: String) -> int:
	var stats := get_bird_mastery(bird_id)
	var pts := 0
	for k in stats.keys():
		pts += maxi(0, int(stats[k]))
	return pts


func get_bird_mastery_level(bird_id: String) -> int:
	var pts := get_bird_mastery_points(bird_id)
	if pts >= 120:
		return 5
	if pts >= 65:
		return 4
	if pts >= 30:
		return 3
	if pts >= 10:
		return 2
	return 1


func get_personal_best() -> int:
	return int(records.get("personalBest", 0))


func get_coins() -> int:
	return int(profile.get("coins", 0))


func get_gems() -> int:
	return int(profile.get("gems", 0))


func get_xp() -> int:
	return int(profile.get("xp", 0))


func get_player_level() -> int:
	return 1 + int(get_xp() / 100)


func get_level_progress_ratio() -> float:
	return float(get_xp() % 100) / 100.0


func get_total_runs() -> int:
	return int(records.get("totalRuns", 0))


func get_selected_bird_id() -> String:
	return str(profile.get("selectedBirdId", "sky_robin"))


func get_bird_by_id(bird_id: String) -> Dictionary:
	var normalized := str(LEGACY_BIRD_ID_MAP.get(bird_id, bird_id))
	for entry in BIRD_CATALOG:
		if str(entry["id"]) == normalized:
			return entry
	return BIRD_CATALOG[0]


func get_selected_bird_data() -> Dictionary:
	return get_bird_by_id(get_selected_bird_id())


func get_bird_price(bird_id: String) -> int:
	var cfg := get_economy_config()
	return maxi(0, cfg.get_bird_price(bird_id))


func get_coins_needed_for_bird(bird_id: String) -> int:
	if is_bird_unlocked(bird_id):
		return 0
	return maxi(0, get_bird_price(bird_id) - get_coins())


func get_unlocked_birds() -> Array:
	return profile.get("unlockedBirds", ["sky_robin"]).duplicate()


func get_unlocked_bird_count() -> int:
	var count := 0
	var unlocked := get_unlocked_birds()
	for entry in BIRD_CATALOG:
		if unlocked.has(str(entry["id"])):
			count += 1
	return count


func is_bird_unlocked(bird_id: String) -> bool:
	var normalized := str(LEGACY_BIRD_ID_MAP.get(bird_id, bird_id))
	return get_unlocked_birds().has(normalized)


func can_afford_bird(entry: Dictionary) -> bool:
	var bid := str(entry.get("id", ""))
	var cost: int = get_bird_price(bid)
	return get_coins() >= cost


func select_or_buy_bird(bird_id: String) -> bool:
	var normalized := str(LEGACY_BIRD_ID_MAP.get(bird_id, bird_id))
	for entry in BIRD_CATALOG:
		if str(entry["id"]) != normalized:
			continue
		if is_bird_unlocked(normalized):
			profile["selectedBirdId"] = normalized
			save_all()
			profile_changed.emit()
			return true
		var cost: int = get_bird_price(normalized)
		if get_coins() < cost:
			return false
		profile["coins"] = maxi(0, get_coins() - cost)
		var unlocked: Array = get_unlocked_birds()
		if not unlocked.has(normalized):
			unlocked.append(normalized)
		profile["unlockedBirds"] = unlocked
		profile["selectedBirdId"] = normalized
		save_all()
		profile_changed.emit()
		return true
	return false


# --- Mystery Box Helper ---

func open_mystery_box() -> Dictionary:
	var roll := randf()
	var coins := 0
	var gems := 0
	if roll < 0.40:
		coins = randi_range(100, 160)
		gems = randi_range(5, 8)
	elif roll < 0.80:
		coins = randi_range(160, 230)
		gems = randi_range(8, 12)
	else:
		coins = randi_range(240, 320)
		gems = randi_range(12, 18)
	return {"coins": coins, "gems": gems}


# --- 7-Day Daily Bonus ---

func can_claim_daily_bonus() -> bool:
	var today := get_today_date_key()
	return str(profile.get("dailyBonusDateKey", "")) != today


func can_claim_daily_reward() -> bool:
	return can_claim_daily_bonus()


func has_daily_notification() -> bool:
	return can_claim_daily_bonus() or can_free_spin()


func get_daily_bonus_claimed_count() -> int:
	var streak := clampi(int(profile.get("dailyBonusStreakDay", 0)), 0, 7)
	# If all 7 days were claimed on a previous day, wrap cleanly to 0 for a fresh cycle!
	if streak >= 7 and can_claim_daily_bonus():
		return 0
	return streak


func get_current_daily_bonus_index() -> int:
	# 0-based index (0..6) of today's claimable day (or last claimed day if already claimed today)
	var claimed_count := get_daily_bonus_claimed_count()
	if can_claim_daily_bonus():
		return clampi(claimed_count, 0, 6)
	return clampi(claimed_count - 1, 0, 6)


func claim_daily_bonus() -> Dictionary:
	if not can_claim_daily_bonus():
		return {"ok": false}
	var day_idx := get_daily_bonus_claimed_count()
	var entry: Dictionary = DAILY_BONUS_REWARDS[clampi(day_idx, 0, DAILY_BONUS_REWARDS.size() - 1)]
	var coins: int = int(entry.get("coins", 0))
	var gems: int = int(entry.get("gems", 0))
	var box_coins := 0
	var box_gems := 0
	var had_box := bool(entry.get("mystery_box", false))
	if had_box:
		var box := open_mystery_box()
		box_coins = int(box["coins"])
		box_gems = int(box["gems"])
		coins += box_coins
		gems += box_gems

	var next_streak := day_idx + 1
	profile["dailyBonusStreakDay"] = next_streak
	profile["dailyBonusDateKey"] = get_today_date_key()
	profile["dailyRewardDay"] = int(profile.get("dailyRewardDay", 0)) + 1
	profile["dailyRewardClaimedToday"] = true
	profile["coins"] = get_coins() + coins
	profile["gems"] = get_gems() + gems
	profile["xp"] = get_xp() + (60 if day_idx == 6 else 25)
	save_all()
	profile_changed.emit()
	return {
		"ok": true,
		"day": day_idx + 1,
		"coins": coins,
		"gems": gems,
		"had_mystery_box": had_box,
		"box_coins": box_coins,
		"box_gems": box_gems,
	}


# --- Lucky Spin Wheel ---

func can_free_spin() -> bool:
	return str(profile.get("lastFreeSpinDate", "")) != get_today_date_key()


func get_paid_spin_cost() -> int:
	return PAID_SPIN_COST


func can_paid_spin() -> bool:
	return get_coins() >= PAID_SPIN_COST


func roll_wheel_slice_index() -> int:
	var total_weight := 0
	for s in WHEEL_SLICES:
		total_weight += int(s.get("weight", 1))
	var pick := randi_range(0, maxi(0, total_weight - 1))
	var running := 0
	for i in range(WHEEL_SLICES.size()):
		running += int(WHEEL_SLICES[i].get("weight", 1))
		if pick < running:
			return i
	return 0


func consume_spin_cost(is_free: bool) -> bool:
	if is_free:
		if not can_free_spin():
			return false
		profile["lastFreeSpinDate"] = get_today_date_key()
		save_all()
		profile_changed.emit()
		return true
	if not can_paid_spin():
		return false
	profile["coins"] = maxi(0, get_coins() - PAID_SPIN_COST)
	save_all()
	profile_changed.emit()
	return true


func grant_wheel_prize(slice_index: int) -> Dictionary:
	var idx := clampi(slice_index, 0, WHEEL_SLICES.size() - 1)
	var slice: Dictionary = WHEEL_SLICES[idx]
	var ptype := str(slice.get("type", "coins"))
	var amt := int(slice.get("amount", 0))
	var result := {
		"ok": true,
		"slice_index": idx,
		"type": ptype,
		"title": "",
		"detail": "",
		"coins": 0,
		"gems": 0,
		"boost_runs": 0,
	}
	match ptype:
		"coins":
			profile["coins"] = get_coins() + amt
			result["coins"] = amt
			result["title"] = "+%d COINS!" % amt
			result["detail"] = "Added straight to your treasury!"
		"gems":
			profile["gems"] = get_gems() + amt
			result["gems"] = amt
			result["title"] = "+%d GEMS!" % amt
			result["detail"] = "Sparkling gems added to your stash!"
		"boost":
			profile["coinBoostRuns"] = get_coin_boost_runs() + amt
			result["boost_runs"] = amt
			result["title"] = "2x COIN BOOST!"
			result["detail"] = "Double gameplay coins on your next flight!"
		"mystery_box":
			var box := open_mystery_box()
			var bc := int(box["coins"])
			var bg := int(box["gems"])
			profile["coins"] = get_coins() + bc
			profile["gems"] = get_gems() + bg
			result["coins"] = bc
			result["gems"] = bg
			result["title"] = "MYSTERY BOX!"
			result["detail"] = "+%d Coins  &  +%d Gems!" % [bc, bg]
	profile["xp"] = get_xp() + 15
	save_all()
	profile_changed.emit()
	return result


# --- Daily Missions & Milestone Chests ---

func owns_any_active_ability_bird() -> bool:
	for entry in BIRD_CATALOG:
		if str(entry.get("ability_type", "PASSIVE")) != "PASSIVE":
			if is_bird_unlocked(str(entry["id"])):
				return true
	return false


func get_active_daily_missions() -> Array[Dictionary]:
	ensure_daily_weekly_fresh(false)
	var today := get_today_date_key()
	var eligible: Array[Dictionary] = []
	var has_active_bird := owns_any_active_ability_bird()
	for m in DAILY_MISSION_POOL:
		if bool(m.get("requires_active_bird", false)) and not has_active_bird:
			continue
		eligible.append(m)

	# Deterministically pick 5 distinct missions for today's date
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("sfq_daily_" + today)
	var indices: Array[int] = []
	for i in range(eligible.size()):
		indices.append(i)
	# Keep first 5 if <= 5, otherwise Fisher-Yates shuffle with daily seed
	if indices.size() > 5:
		for i in range(indices.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp := indices[i]
			indices[i] = indices[j]
			indices[j] = tmp

	var result: Array[Dictionary] = []
	var used_stats: Dictionary = {}
	for idx in indices:
		var cand: Dictionary = eligible[idx]
		var st := str(cand.get("stat", ""))
		# Avoid two missions with the exact same stat on the same day
		if used_stats.has(st):
			continue
		used_stats[st] = true
		result.append(cand)
		if result.size() >= 5:
			break
	return result


func get_daily_mission_progress(mission: Dictionary) -> int:
	ensure_daily_weekly_fresh(false)
	var d_stats: Variant = profile.get("dailyStats", {})
	if not (d_stats is Dictionary):
		return 0
	var stat_key := str(mission.get("stat", ""))
	return maxi(0, int((d_stats as Dictionary).get(stat_key, 0)))


func is_daily_mission_claimed(mission_id: String) -> bool:
	ensure_daily_weekly_fresh(false)
	var claimed: Variant = profile.get("dailyClaimedMissions", [])
	return (claimed is Array) and (claimed as Array).has(mission_id)


func can_claim_daily_mission(mission: Dictionary) -> bool:
	var mid := str(mission.get("id", ""))
	if is_daily_mission_claimed(mid):
		return false
	return get_daily_mission_progress(mission) >= int(mission.get("target", 1))


func claim_daily_mission(mission_id: String) -> Dictionary:
	ensure_daily_weekly_fresh(false)
	for m in get_active_daily_missions():
		if str(m["id"]) != mission_id:
			continue
		if not can_claim_daily_mission(m):
			return {"ok": false}
		var claimed: Array = (profile.get("dailyClaimedMissions", []) as Array).duplicate()
		claimed.append(mission_id)
		profile["dailyClaimedMissions"] = claimed
		var rc := int(m.get("reward_coins", 30))
		var rg := int(m.get("reward_gems", 0))
		var rxp := int(m.get("reward_xp", 25))
		profile["coins"] = get_coins() + rc
		profile["gems"] = get_gems() + rg
		profile["xp"] = get_xp() + rxp
		save_all()
		profile_changed.emit()
		return {"ok": true, "coins": rc, "gems": rg, "xp": rxp, "points": int(m.get("points", 20))}
	return {"ok": false}


func get_daily_quest_points() -> int:
	ensure_daily_weekly_fresh(false)
	var pts := 0
	for m in get_active_daily_missions():
		if is_daily_mission_claimed(str(m["id"])):
			pts += int(m.get("points", 20))
	return pts


func is_daily_chest_claimed(points_threshold: int) -> bool:
	ensure_daily_weekly_fresh(false)
	var claimed: Variant = profile.get("dailyClaimedChests", [])
	return (claimed is Array) and (claimed as Array).has(points_threshold)


func can_claim_daily_chest(points_threshold: int) -> bool:
	if is_daily_chest_claimed(points_threshold):
		return false
	return get_daily_quest_points() >= points_threshold


func claim_daily_chest(points_threshold: int) -> Dictionary:
	ensure_daily_weekly_fresh(false)
	for c in DAILY_MILESTONE_CHESTS:
		if int(c["points"]) != points_threshold:
			continue
		if not can_claim_daily_chest(points_threshold):
			return {"ok": false}
		var claimed: Array = (profile.get("dailyClaimedChests", []) as Array).duplicate()
		claimed.append(points_threshold)
		profile["dailyClaimedChests"] = claimed
		var rc := int(c.get("coins", 0))
		var rg := int(c.get("gems", 0))
		var rxp := int(c.get("xp", 20))
		profile["coins"] = get_coins() + rc
		profile["gems"] = get_gems() + rg
		profile["xp"] = get_xp() + rxp
		save_all()
		profile_changed.emit()
		return {"ok": true, "coins": rc, "gems": rg, "xp": rxp, "is_grand": bool(c.get("is_grand", false))}
	return {"ok": false}


# --- Weekly Missions ---

func get_weekly_missions() -> Array[Dictionary]:
	ensure_daily_weekly_fresh(false)
	var out: Array[Dictionary] = []
	for m in WEEKLY_MISSIONS:
		out.append(m)
	return out


func get_weekly_mission_progress(mission: Dictionary) -> int:
	ensure_daily_weekly_fresh(false)
	var w_stats: Variant = profile.get("weeklyStats", {})
	if not (w_stats is Dictionary):
		return 0
	var stat_key := str(mission.get("stat", ""))
	if stat_key == "birdsUsedCount":
		var arr: Variant = (w_stats as Dictionary).get("birdsUsed", [])
		return (arr as Array).size() if (arr is Array) else 0
	return maxi(0, int((w_stats as Dictionary).get(stat_key, 0)))


func is_weekly_mission_claimed(mission_id: String) -> bool:
	ensure_daily_weekly_fresh(false)
	var claimed: Variant = profile.get("weeklyClaimedMissions", [])
	return (claimed is Array) and (claimed as Array).has(mission_id)


func can_claim_weekly_mission(mission: Dictionary) -> bool:
	var mid := str(mission.get("id", ""))
	if is_weekly_mission_claimed(mid):
		return false
	return get_weekly_mission_progress(mission) >= int(mission.get("target", 1))


func claim_weekly_mission(mission_id: String) -> Dictionary:
	ensure_daily_weekly_fresh(false)
	for m in WEEKLY_MISSIONS:
		if str(m["id"]) != mission_id:
			continue
		if not can_claim_weekly_mission(m):
			return {"ok": false}
		var claimed: Array = (profile.get("weeklyClaimedMissions", []) as Array).duplicate()
		claimed.append(mission_id)
		profile["weeklyClaimedMissions"] = claimed
		var rc := int(m.get("reward_coins", 200))
		var rg := int(m.get("reward_gems", 5))
		var rxp := int(m.get("reward_xp", 80))
		profile["coins"] = get_coins() + rc
		profile["gems"] = get_gems() + rg
		profile["xp"] = get_xp() + rxp
		save_all()
		profile_changed.emit()
		return {"ok": true, "coins": rc, "gems": rg, "xp": rxp}
	return {"ok": false}


# --- Permanent Achievements ---

func get_achievements() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in ACHIEVEMENTS:
		out.append(a)
	return out


func get_achievement_progress(ach: Dictionary) -> int:
	var stat_key := str(ach.get("stat", ""))
	if stat_key == "unlockedBirdCount":
		return get_unlocked_bird_count()
	return maxi(0, int(records.get(stat_key, 0)))


func is_achievement_unlocked(ach: Dictionary) -> bool:
	return get_achievement_progress(ach) >= int(ach.get("target", 1))


func is_achievement_claimed(ach_id: String) -> bool:
	var claimed: Variant = profile.get("claimedAchievements", [])
	return (claimed is Array) and (claimed as Array).has(ach_id)


func can_claim_achievement(ach: Dictionary) -> bool:
	var aid := str(ach.get("id", ""))
	if is_achievement_claimed(aid):
		return false
	return is_achievement_unlocked(ach)


func claim_achievement(ach_id: String) -> Dictionary:
	for a in ACHIEVEMENTS:
		if str(a["id"]) != ach_id:
			continue
		if not can_claim_achievement(a):
			return {"ok": false}
		var claimed: Array = (profile.get("claimedAchievements", []) as Array).duplicate()
		claimed.append(ach_id)
		profile["claimedAchievements"] = claimed
		var rc := int(a.get("reward_coins", 50))
		var rg := int(a.get("reward_gems", 5))
		var rxp := int(a.get("reward_xp", 40))
		profile["coins"] = get_coins() + rc
		profile["gems"] = get_gems() + rg
		profile["xp"] = get_xp() + rxp
		save_all()
		profile_changed.emit()
		return {"ok": true, "coins": rc, "gems": rg, "xp": rxp}
	return {"ok": false}


func get_unlocked_achievement_count() -> int:
	var count := 0
	for a in ACHIEVEMENTS:
		if is_achievement_unlocked(a):
			count += 1
	return count


func get_claimable_daily_tab_count() -> int:
	var count := 0
	for m in get_active_daily_missions():
		if can_claim_daily_mission(m):
			count += 1
	for c in DAILY_MILESTONE_CHESTS:
		if can_claim_daily_chest(int(c["points"])):
			count += 1
	return count


func get_claimable_weekly_tab_count() -> int:
	var count := 0
	for m in WEEKLY_MISSIONS:
		if can_claim_weekly_mission(m):
			count += 1
	return count


func get_claimable_achievements_tab_count() -> int:
	var count := 0
	for a in ACHIEVEMENTS:
		if can_claim_achievement(a):
			count += 1
	return count


func get_claimable_mission_count() -> int:
	return get_claimable_daily_tab_count() + get_claimable_weekly_tab_count() + get_claimable_achievements_tab_count()


func get_selected_world_id() -> String:
	return str(profile.get("selectedWorldId", "emerald_valley"))


func set_selected_world_id(world_id: String) -> void:
	if world_id.is_empty():
		return
	profile["selectedWorldId"] = world_id
	save_all()
	profile_changed.emit()


func get_unlocked_worlds() -> Array:
	return profile.get("unlockedWorlds", ["emerald_valley"]).duplicate()


func unlock_world(world_id: String) -> void:
	if world_id.is_empty():
		return
	var worlds: Array = get_unlocked_worlds()
	if not worlds.has(world_id):
		worlds.append(world_id)
		profile["unlockedWorlds"] = worlds
		save_all()
		profile_changed.emit()


func is_music_enabled() -> bool:
	return bool(profile.get("musicEnabled", true))


func set_music_enabled(enabled: bool) -> void:
	profile["musicEnabled"] = enabled
	save_all()
	profile_changed.emit()


func is_sfx_enabled() -> bool:
	return bool(profile.get("sfxEnabled", true))


func set_sfx_enabled(enabled: bool) -> void:
	profile["sfxEnabled"] = enabled
	save_all()
	profile_changed.emit()


func get_music_volume() -> float:
	return clampf(_finite_float(profile.get("musicVolume"), 0.85), 0.0, 1.0)


func set_music_volume(vol: float) -> void:
	profile["musicVolume"] = clampf(vol, 0.0, 1.0)
	save_all()


func get_sfx_volume() -> float:
	return clampf(_finite_float(profile.get("sfxVolume"), 0.90), 0.0, 1.0)


func set_sfx_volume(vol: float) -> void:
	profile["sfxVolume"] = clampf(vol, 0.0, 1.0)
	save_all()


func is_haptics_enabled() -> bool:
	return bool(profile.get("hapticsEnabled", true))


func set_haptics_enabled(enabled: bool) -> void:
	profile["hapticsEnabled"] = enabled
	save_all()
	profile_changed.emit()


func get_total_obstacles_passed() -> int:
	return maxi(0, int(records.get("totalObstaclesPassed", 0)))


func get_total_coins_earned() -> int:
	return maxi(0, int(records.get("totalCoinsEarned", 0)))


func get_total_abilities_used() -> int:
	return maxi(0, int(records.get("totalAbilitiesUsed", 0)))


func get_total_near_misses() -> int:
	return maxi(0, int(records.get("totalNearMisses", 0)))


func get_best_survival_sec() -> int:
	return maxi(0, int(records.get("bestSurvivalSec", 0)))


func get_world_best(world_id: String) -> int:
	var wb: Variant = records.get("worldBests", {})
	if wb is Dictionary:
		return maxi(0, int((wb as Dictionary).get(world_id, 0)))
	return 0


func get_bird_runs(bird_id: String) -> int:
	var br: Variant = records.get("birdRuns", {})
	if br is Dictionary:
		return maxi(0, int((br as Dictionary).get(bird_id, 0)))
	return 0


func get_favourite_bird_id() -> String:
	var br: Variant = records.get("birdRuns", {})
	var best_id := get_selected_bird_id()
	var best_runs := 0
	if br is Dictionary:
		for k in (br as Dictionary).keys():
			var c := maxi(0, int((br as Dictionary)[k]))
			if c > best_runs:
				best_runs = c
				best_id = str(LEGACY_BIRD_ID_MAP.get(str(k), str(k)))
	return best_id


func get_bird_mastery_next_threshold(bird_id: String) -> int:
	var pts := get_bird_mastery_points(bird_id)
	if pts < 10:
		return 10
	if pts < 30:
		return 30
	if pts < 65:
		return 65
	if pts < 120:
		return 120
	return 120


func _finite_float(val: Variant, fallback: float) -> float:
	if val is int or val is float:
		var f := float(val)
		if not is_nan(f) and not is_inf(f):
			return f
	return fallback


func _finite_int(val: Variant, fallback: int, min_val: int = 0) -> int:
	if val is int or val is float:
		var f := float(val)
		if not is_nan(f) and not is_inf(f):
			return maxi(min_val, int(f))
	return fallback


func _hydrate_string_array(raw_arr: Variant) -> Array:
	var out: Array = []
	if raw_arr is Array:
		for item in raw_arr:
			var s := str(item)
			if not s.is_empty() and not out.has(s):
				out.append(s)
	return out


func _hydrate_int_array(raw_arr: Variant) -> Array:
	var out: Array = []
	if raw_arr is Array:
		for item in raw_arr:
			var v := _finite_int(item, -1, 0)
			if v >= 0 and not out.has(v):
				out.append(v)
	return out


func _hydrate_profile(raw: Variant) -> Dictionary:
	var data: Dictionary = DEFAULT_PROFILE.duplicate(true)
	if not (raw is Dictionary):
		return data
	var d: Dictionary = raw
	data["coins"] = _finite_int(d.get("coins"), 25, 0)
	data["gems"] = _finite_int(d.get("gems"), 10, 0)
	data["xp"] = _finite_int(d.get("xp"), 0, 0)
	data["dailyRewardDay"] = _finite_int(d.get("dailyRewardDay"), 0, 0)
	data["dailyRewardClaimedToday"] = bool(d.get("dailyRewardClaimedToday", false))
	data["dailyBonusDateKey"] = str(d.get("dailyBonusDateKey", ""))
	data["dailyBonusStreakDay"] = clampi(_finite_int(d.get("dailyBonusStreakDay"), 0, 0), 0, 7)
	data["lastFreeSpinDate"] = str(d.get("lastFreeSpinDate", ""))
	data["coinBoostRuns"] = _finite_int(d.get("coinBoostRuns"), 0, 0)

	data["dailyDateKey"] = str(d.get("dailyDateKey", ""))
	if d.get("dailyStats") is Dictionary:
		var ds: Dictionary = d["dailyStats"]
		data["dailyStats"] = {
			"obstacles": _finite_int(ds.get("obstacles"), 0, 0),
			"coins": _finite_int(ds.get("coins"), 0, 0),
			"runs": _finite_int(ds.get("runs"), 0, 0),
			"abilities": _finite_int(ds.get("abilities"), 0, 0),
			"bestScore": _finite_int(ds.get("bestScore"), 0, 0),
			"bestSurvivalSec": _finite_int(ds.get("bestSurvivalSec"), 0, 0),
			"perfectPasses": _finite_int(ds.get("perfectPasses"), 0, 0),
		}
	data["dailyClaimedMissions"] = _hydrate_string_array(d.get("dailyClaimedMissions"))
	data["dailyClaimedChests"] = _hydrate_int_array(d.get("dailyClaimedChests"))

	data["weeklyKey"] = str(d.get("weeklyKey", ""))
	if d.get("weeklyStats") is Dictionary:
		var ws: Dictionary = d["weeklyStats"]
		data["weeklyStats"] = {
			"score": _finite_int(ws.get("score"), 0, 0),
			"runs": _finite_int(ws.get("runs"), 0, 0),
			"coins": _finite_int(ws.get("coins"), 0, 0),
			"birdsUsed": _hydrate_string_array(ws.get("birdsUsed")),
		}
	data["weeklyClaimedMissions"] = _hydrate_string_array(d.get("weeklyClaimedMissions"))
	data["claimedAchievements"] = _hydrate_string_array(d.get("claimedAchievements"))

	data["claimedAllMissionsBonus"] = bool(d.get("claimedAllMissionsBonus", false))
	data["claimedMissions"] = _hydrate_string_array(d.get("claimedMissions"))

	var bird_id := str(d.get("selectedBirdId", "sky_robin"))
	bird_id = str(LEGACY_BIRD_ID_MAP.get(bird_id, bird_id))
	if not bird_id.is_empty():
		data["selectedBirdId"] = bird_id
	if d.get("unlockedBirds") is Array and not d["unlockedBirds"].is_empty():
		var birds: Array = []
		for b in d["unlockedBirds"]:
			var s := str(LEGACY_BIRD_ID_MAP.get(str(b), str(b)))
			if not s.is_empty() and not birds.has(s):
				birds.append(s)
		if not birds.has("sky_robin"):
			birds.insert(0, "sky_robin")
		data["unlockedBirds"] = birds
	if d.get("birdMastery") is Dictionary:
		var hydrated_mastery: Dictionary = {}
		for bk in (d["birdMastery"] as Dictionary).keys():
			var norm_bk := str(LEGACY_BIRD_ID_MAP.get(str(bk), str(bk)))
			var raw_stats: Variant = (d["birdMastery"] as Dictionary)[bk]
			if raw_stats is Dictionary:
				var clean_stats: Dictionary = {}
				for sk in (raw_stats as Dictionary).keys():
					clean_stats[str(sk)] = _finite_int((raw_stats as Dictionary)[sk], 0, 0)
				hydrated_mastery[norm_bk] = clean_stats
		data["birdMastery"] = hydrated_mastery
	var world_id := str(d.get("selectedWorldId", "emerald_valley"))
	if not world_id.is_empty():
		data["selectedWorldId"] = world_id
	if d.get("unlockedWorlds") is Array and not d["unlockedWorlds"].is_empty():
		var worlds: Array = []
		for w in d["unlockedWorlds"]:
			var ws := str(w)
			if not ws.is_empty() and not worlds.has(ws):
				worlds.append(ws)
		if not worlds.has("emerald_valley"):
			worlds.insert(0, "emerald_valley")
		data["unlockedWorlds"] = worlds
	var mode_id := str(d.get("selectedModeId", "classic"))
	if _is_valid_mode_id(mode_id):
		data["selectedModeId"] = mode_id
	data["dailyChallengeCompletedDate"] = str(d.get("dailyChallengeCompletedDate", ""))

	var hat_id := str(d.get("selectedHatId", "none"))
	data["selectedHatId"] = hat_id if _is_valid_hat_id(hat_id) else "none"
	var hydrated_hats := _hydrate_string_array(d.get("unlockedHats"))
	if not hydrated_hats.has("none"):
		hydrated_hats.insert(0, "none")
	data["unlockedHats"] = hydrated_hats

	var trail_id := str(d.get("selectedTrailId", "none"))
	data["selectedTrailId"] = trail_id if _is_valid_trail_id(trail_id) else "none"
	var hydrated_trails := _hydrate_string_array(d.get("unlockedTrails"))
	if not hydrated_trails.has("none"):
		hydrated_trails.insert(0, "none")
	data["unlockedTrails"] = hydrated_trails

	var acc_id := str(d.get("selectedAccessoryId", "none"))
	data["selectedAccessoryId"] = acc_id if _is_valid_accessory_id(acc_id) else "none"
	var hydrated_accs := _hydrate_string_array(d.get("unlockedAccessories"))
	if not hydrated_accs.has("none"):
		hydrated_accs.insert(0, "none")
	data["unlockedAccessories"] = hydrated_accs

	data["musicEnabled"] = bool(d.get("musicEnabled", true))
	data["sfxEnabled"] = bool(d.get("sfxEnabled", true))
	data["musicVolume"] = clampf(_finite_float(d.get("musicVolume"), 0.85), 0.0, 1.0)
	data["sfxVolume"] = clampf(_finite_float(d.get("sfxVolume"), 0.90), 0.0, 1.0)
	data["hapticsEnabled"] = bool(d.get("hapticsEnabled", true))
	return data


func _hydrate_records(raw: Variant) -> Dictionary:
	var data: Dictionary = DEFAULT_RECORDS.duplicate(true)
	if not (raw is Dictionary):
		return data
	var d: Dictionary = raw
	data["personalBest"] = _finite_int(d.get("personalBest"), 0, 0)
	var mode_bests: Dictionary = DEFAULT_RECORDS["modeBests"].duplicate(true)
	if d.get("modeBests") is Dictionary:
		var raw_mb: Dictionary = d["modeBests"]
		for m in GAME_MODES:
			var mid := str(m["id"])
			mode_bests[mid] = _finite_int(raw_mb.get(mid), 0, 0)
	else:
		mode_bests["classic"] = int(data["personalBest"])
	data["modeBests"] = mode_bests
	var world_bests: Dictionary = {}
	if d.get("worldBests") is Dictionary:
		for wk in (d["worldBests"] as Dictionary).keys():
			world_bests[str(wk)] = _finite_int((d["worldBests"] as Dictionary)[wk], 0, 0)
	data["worldBests"] = world_bests
	var bird_runs: Dictionary = {}
	if d.get("birdRuns") is Dictionary:
		for bk in (d["birdRuns"] as Dictionary).keys():
			var norm_bk := str(LEGACY_BIRD_ID_MAP.get(str(bk), str(bk)))
			bird_runs[norm_bk] = _finite_int((d["birdRuns"] as Dictionary)[bk], 0, 0)
	data["birdRuns"] = bird_runs
	data["totalRuns"] = _finite_int(d.get("totalRuns"), 0, 0)
	data["totalObstaclesPassed"] = _finite_int(d.get("totalObstaclesPassed"), 0, 0)
	data["totalCoinsEarned"] = _finite_int(d.get("totalCoinsEarned"), 0, 0)
	data["totalAbilitiesUsed"] = _finite_int(d.get("totalAbilitiesUsed"), 0, 0)
	data["totalPerfectPasses"] = _finite_int(d.get("totalPerfectPasses"), 0, 0)
	data["totalNearMisses"] = _finite_int(d.get("totalNearMisses"), 0, 0)
	data["bestSurvivalSec"] = _finite_int(d.get("bestSurvivalSec"), 0, 0)
	return data


# --- Game Modes ---

func _is_valid_mode_id(mode_id: String) -> bool:
	for m in GAME_MODES:
		if str(m["id"]) == mode_id:
			return true
	return false


func get_selected_mode_id() -> String:
	var mid := str(profile.get("selectedModeId", "classic"))
	return mid if _is_valid_mode_id(mid) else "classic"


func set_selected_mode_id(mode_id: String) -> void:
	if not _is_valid_mode_id(mode_id):
		return
	profile["selectedModeId"] = mode_id
	save_all()
	profile_changed.emit()


func get_mode_by_id(mode_id: String) -> Dictionary:
	for m in GAME_MODES:
		if str(m["id"]) == mode_id:
			return m
	return GAME_MODES[0]


func get_selected_mode_data() -> Dictionary:
	return get_mode_by_id(get_selected_mode_id())


func get_mode_best(mode_id: String) -> int:
	var mb: Variant = records.get("modeBests", {})
	if mb is Dictionary:
		return maxi(0, int((mb as Dictionary).get(mode_id, 0)))
	if mode_id == "classic":
		return get_personal_best()
	return 0


func is_daily_challenge_completed_today() -> bool:
	return str(profile.get("dailyChallengeCompletedDate", "")) == get_today_date_key()


func get_daily_challenge_target() -> int:
	return DAILY_CHALLENGE_TARGET_SCORE


# --- Cosmetics: Hats ---

func _is_valid_hat_id(hat_id: String) -> bool:
	for h in HAT_CATALOG:
		if str(h["id"]) == hat_id:
			return true
	return false


func get_selected_hat_id() -> String:
	var hid := str(profile.get("selectedHatId", "none"))
	return hid if _is_valid_hat_id(hid) else "none"


func get_hat_by_id(hat_id: String) -> Dictionary:
	for h in HAT_CATALOG:
		if str(h["id"]) == hat_id:
			return h
	return HAT_CATALOG[0]


func get_selected_hat_data() -> Dictionary:
	return get_hat_by_id(get_selected_hat_id())


func get_unlocked_hats() -> Array:
	var arr: Variant = profile.get("unlockedHats", ["none"])
	return (arr as Array).duplicate() if arr is Array else ["none"]


func is_hat_unlocked(hat_id: String) -> bool:
	return hat_id == "none" or get_unlocked_hats().has(hat_id)


func can_afford_hat(entry: Dictionary) -> bool:
	var cost := int(entry.get("cost", 0))
	if str(entry.get("currency", "coins")) == "gems":
		return get_gems() >= cost
	return get_coins() >= cost


func select_or_buy_hat(hat_id: String) -> bool:
	for entry in HAT_CATALOG:
		if str(entry["id"]) != hat_id:
			continue
		if is_hat_unlocked(hat_id):
			profile["selectedHatId"] = hat_id
			save_all()
			profile_changed.emit()
			return true
		if not can_afford_hat(entry):
			return false
		var cost := int(entry.get("cost", 0))
		if str(entry.get("currency", "coins")) == "gems":
			profile["gems"] = maxi(0, get_gems() - cost)
		else:
			profile["coins"] = maxi(0, get_coins() - cost)
		var unlocked := get_unlocked_hats()
		if not unlocked.has(hat_id):
			unlocked.append(hat_id)
		profile["unlockedHats"] = unlocked
		profile["selectedHatId"] = hat_id
		save_all()
		profile_changed.emit()
		return true
	return false


# --- Cosmetics: Trails ---

func _is_valid_trail_id(trail_id: String) -> bool:
	for t in TRAIL_CATALOG:
		if str(t["id"]) == trail_id:
			return true
	return false


func get_selected_trail_id() -> String:
	var tid := str(profile.get("selectedTrailId", "none"))
	return tid if _is_valid_trail_id(tid) else "none"


func get_trail_by_id(trail_id: String) -> Dictionary:
	for t in TRAIL_CATALOG:
		if str(t["id"]) == trail_id:
			return t
	return TRAIL_CATALOG[0]


func get_selected_trail_data() -> Dictionary:
	return get_trail_by_id(get_selected_trail_id())


func get_unlocked_trails() -> Array:
	var arr: Variant = profile.get("unlockedTrails", ["none"])
	return (arr as Array).duplicate() if arr is Array else ["none"]


func is_trail_unlocked(trail_id: String) -> bool:
	return trail_id == "none" or get_unlocked_trails().has(trail_id)


func can_afford_trail(entry: Dictionary) -> bool:
	var cost := int(entry.get("cost", 0))
	if str(entry.get("currency", "coins")) == "gems":
		return get_gems() >= cost
	return get_coins() >= cost


func select_or_buy_trail(trail_id: String) -> bool:
	for entry in TRAIL_CATALOG:
		if str(entry["id"]) != trail_id:
			continue
		if is_trail_unlocked(trail_id):
			profile["selectedTrailId"] = trail_id
			save_all()
			profile_changed.emit()
			return true
		if not can_afford_trail(entry):
			return false
		var cost := int(entry.get("cost", 0))
		if str(entry.get("currency", "coins")) == "gems":
			profile["gems"] = maxi(0, get_gems() - cost)
		else:
			profile["coins"] = maxi(0, get_coins() - cost)
		var unlocked := get_unlocked_trails()
		if not unlocked.has(trail_id):
			unlocked.append(trail_id)
		profile["unlockedTrails"] = unlocked
		profile["selectedTrailId"] = trail_id
		save_all()
		profile_changed.emit()
		return true
	return false


# --- Cosmetics: Accessories ---

func _is_valid_accessory_id(acc_id: String) -> bool:
	for a in ACCESSORY_CATALOG:
		if str(a["id"]) == acc_id:
			return true
	return false


func get_selected_accessory_id() -> String:
	var aid := str(profile.get("selectedAccessoryId", "none"))
	return aid if _is_valid_accessory_id(aid) else "none"


func get_accessory_by_id(acc_id: String) -> Dictionary:
	for a in ACCESSORY_CATALOG:
		if str(a["id"]) == acc_id:
			return a
	return ACCESSORY_CATALOG[0]


func get_selected_accessory_data() -> Dictionary:
	return get_accessory_by_id(get_selected_accessory_id())


func get_unlocked_accessories() -> Array:
	var arr: Variant = profile.get("unlockedAccessories", ["none"])
	return (arr as Array).duplicate() if arr is Array else ["none"]


func is_accessory_unlocked(acc_id: String) -> bool:
	return acc_id == "none" or get_unlocked_accessories().has(acc_id)


func can_afford_accessory(entry: Dictionary) -> bool:
	var cost := int(entry.get("cost", 0))
	if str(entry.get("currency", "coins")) == "gems":
		return get_gems() >= cost
	return get_coins() >= cost


func select_or_buy_accessory(acc_id: String) -> bool:
	for entry in ACCESSORY_CATALOG:
		if str(entry["id"]) != acc_id:
			continue
		if is_accessory_unlocked(acc_id):
			profile["selectedAccessoryId"] = acc_id
			save_all()
			profile_changed.emit()
			return true
		if not can_afford_accessory(entry):
			return false
		var cost := int(entry.get("cost", 0))
		if str(entry.get("currency", "coins")) == "gems":
			profile["gems"] = maxi(0, get_gems() - cost)
		else:
			profile["coins"] = maxi(0, get_coins() - cost)
		var unlocked := get_unlocked_accessories()
		if not unlocked.has(acc_id):
			unlocked.append(acc_id)
		profile["unlockedAccessories"] = unlocked
		profile["selectedAccessoryId"] = acc_id
		save_all()
		profile_changed.emit()
		return true
	return false


# --- Shop Mystery Boxes (Coin Box & Gem Box) ---

func can_afford_mystery_box(box_id: String) -> bool:
	for b in MYSTERY_BOXES:
		if str(b["id"]) == box_id:
			var cost := int(b.get("cost", 0))
			return get_gems() >= cost if str(b.get("currency", "coins")) == "gems" else get_coins() >= cost
	return false


func purchase_mystery_box(box_id: String) -> Dictionary:
	var box_cfg: Dictionary = {}
	for b in MYSTERY_BOXES:
		if str(b["id"]) == box_id:
			box_cfg = b
			break
	if box_cfg.is_empty():
		return {"ok": false}
	var cost := int(box_cfg.get("cost", 0))
	var is_gem_box := (str(box_cfg.get("currency", "coins")) == "gems")
	if is_gem_box:
		if get_gems() < cost:
			return {"ok": false}
		profile["gems"] = maxi(0, get_gems() - cost)
	else:
		if get_coins() < cost:
			return {"ok": false}
		profile["coins"] = maxi(0, get_coins() - cost)

	# Collect purchasable cosmetics (exclude "none")
	var hat_pool: Array[Dictionary] = []
	for h in HAT_CATALOG:
		if str(h["id"]) != "none":
			hat_pool.append(h)
	var trail_pool: Array[Dictionary] = []
	for t in TRAIL_CATALOG:
		if str(t["id"]) != "none":
			trail_pool.append(t)

	var is_royal_box := (box_id == "royal_box")
	var roll := randf()
	var cosmetic_chance := 1.0 if is_royal_box else (0.68 if is_gem_box else 0.42)
	var result := {
		"ok": true,
		"box_id": box_id,
		"reward_type": "coins",
		"title": "",
		"detail": "",
		"icon_path": "res://assets/icons/coin_icon.png",
		"accent": Color(1.0, 0.78, 0.14),
		"coins": 0,
		"gems": 0,
		"is_duplicate": false,
	}

	if is_royal_box:
		var unowned_hats: Array[Dictionary] = []
		for h in hat_pool:
			if not is_hat_unlocked(str(h["id"])):
				unowned_hats.append(h)
		var unowned_trails: Array[Dictionary] = []
		for t in trail_pool:
			if not is_trail_unlocked(str(t["id"])):
				unowned_trails.append(t)
		if not unowned_hats.is_empty() and (unowned_trails.is_empty() or randf() < 0.55):
			var chosen: Dictionary = unowned_hats[randi_range(0, unowned_hats.size() - 1)]
			var hid := str(chosen["id"])
			var unlocked := get_unlocked_hats()
			unlocked.append(hid)
			profile["unlockedHats"] = unlocked
			profile["selectedHatId"] = hid
			result["reward_type"] = "hat"
			result["icon_path"] = str(chosen.get("icon_path", ""))
			result["accent"] = chosen.get("rarity_color", Color(0.92, 0.56, 0.08))
			result["title"] = "ROYAL HAT: %s!" % str(chosen["name"]).to_upper()
			result["detail"] = "Guaranteed new %s cosmetic unlocked & equipped!" % str(chosen.get("rarity", "Epic"))
		elif not unowned_trails.is_empty():
			var chosen_t: Dictionary = unowned_trails[randi_range(0, unowned_trails.size() - 1)]
			var tid := str(chosen_t["id"])
			var unlocked_t := get_unlocked_trails()
			unlocked_t.append(tid)
			profile["unlockedTrails"] = unlocked_t
			profile["selectedTrailId"] = tid
			result["reward_type"] = "trail"
			result["icon_path"] = "res://assets/icons/feather_icon.png"
			result["accent"] = chosen_t.get("rarity_color", Color(0.92, 0.56, 0.08))
			result["title"] = "ROYAL TRAIL: %s!" % str(chosen_t["name"]).to_upper()
			result["detail"] = "Guaranteed new %s trail unlocked & equipped!" % str(chosen_t.get("rarity", "Epic"))
		else:
			profile["coins"] = get_coins() + 800
			result["reward_type"] = "coins"
			result["coins"] = 800
			result["title"] = "ROYAL JACKPOT +800 COINS!"
			result["detail"] = "All cosmetics owned — enjoy a massive golden jackpot!"
			result["icon_path"] = "res://assets/icons/coin_icon.png"
			result["accent"] = Color(0.96, 0.72, 0.12)
	elif roll < cosmetic_chance:
		var pick_hat := randf() < 0.55
		if pick_hat and not hat_pool.is_empty():
			var chosen: Dictionary = hat_pool[randi_range(0, hat_pool.size() - 1)]
			var hid := str(chosen["id"])
			result["icon_path"] = str(chosen.get("icon_path", ""))
			result["accent"] = chosen.get("rarity_color", Color(0.62, 0.30, 0.90))
			if is_hat_unlocked(hid):
				var dup_coins := 220 if is_gem_box else 120
				profile["coins"] = get_coins() + dup_coins
				result["reward_type"] = "duplicate"
				result["is_duplicate"] = true
				result["coins"] = dup_coins
				result["title"] = "%s (DUPLICATE!)" % str(chosen["name"])
				result["detail"] = "Converted to +%d Coins!" % dup_coins
			else:
				var unlocked := get_unlocked_hats()
				unlocked.append(hid)
				profile["unlockedHats"] = unlocked
				profile["selectedHatId"] = hid
				result["reward_type"] = "hat"
				result["title"] = "NEW HAT: %s!" % str(chosen["name"]).to_upper()
				result["detail"] = "%s cosmetic unlocked & equipped!" % str(chosen.get("rarity", "Rare"))
		elif not trail_pool.is_empty():
			var chosen_t: Dictionary = trail_pool[randi_range(0, trail_pool.size() - 1)]
			var tid := str(chosen_t["id"])
			result["icon_path"] = "res://assets/icons/feather_icon.png"
			result["accent"] = chosen_t.get("rarity_color", Color(0.62, 0.30, 0.90))
			if is_trail_unlocked(tid):
				var dup_coins := 240 if is_gem_box else 130
				profile["coins"] = get_coins() + dup_coins
				result["reward_type"] = "duplicate"
				result["is_duplicate"] = true
				result["coins"] = dup_coins
				result["title"] = "%s (DUPLICATE!)" % str(chosen_t["name"])
				result["detail"] = "Converted to +%d Coins!" % dup_coins
			else:
				var unlocked_t := get_unlocked_trails()
				unlocked_t.append(tid)
				profile["unlockedTrails"] = unlocked_t
				profile["selectedTrailId"] = tid
				result["reward_type"] = "trail"
				result["title"] = "NEW TRAIL: %s!" % str(chosen_t["name"]).to_upper()
				result["detail"] = "%s trail unlocked & equipped!" % str(chosen_t.get("rarity", "Rare"))
	elif roll < (0.86 if is_gem_box else 0.78):
		var c_amt := randi_range(280, 520) if is_gem_box else randi_range(120, 320)
		profile["coins"] = get_coins() + c_amt
		result["reward_type"] = "coins"
		result["coins"] = c_amt
		result["title"] = "+%d COINS!" % c_amt
		result["detail"] = "A gleaming pile of valley gold!"
		result["icon_path"] = "res://assets/icons/coin_icon.png"
		result["accent"] = Color(0.96, 0.72, 0.12)
	else:
		var g_amt := randi_range(18, 32) if is_gem_box else randi_range(5, 12)
		profile["gems"] = get_gems() + g_amt
		result["reward_type"] = "gems"
		result["gems"] = g_amt
		result["title"] = "+%d GEMS!" % g_amt
		result["detail"] = "Brilliant crystal gems added!"
		result["icon_path"] = "res://assets/icons/gem_icon.png"
		result["accent"] = Color(0.24, 0.76, 0.96)

	profile["xp"] = get_xp() + (50 if is_royal_box else (35 if is_gem_box else 20))
	save_all()
	profile_changed.emit()
	return result


# --- Shop Bundles & Starter Packs ---

func is_bundle_owned(bundle_id: String) -> bool:
	for b in SHOP_BUNDLES:
		if str(b["id"]) != bundle_id:
			continue
		var hats: Array = b.get("hats", [])
		for h in hats:
			if not is_hat_unlocked(str(h)):
				return false
		var trails: Array = b.get("trails", [])
		for t in trails:
			if not is_trail_unlocked(str(t)):
				return false
		return true
	return false


func can_afford_bundle(bundle_id: String) -> bool:
	if is_bundle_owned(bundle_id):
		return false
	for b in SHOP_BUNDLES:
		if str(b["id"]) == bundle_id:
			var cost := int(b.get("cost", 0))
			return get_gems() >= cost if str(b.get("currency", "coins")) == "gems" else get_coins() >= cost
	return false


func purchase_bundle(bundle_id: String) -> Dictionary:
	var cfg: Dictionary = {}
	for b in SHOP_BUNDLES:
		if str(b["id"]) == bundle_id:
			cfg = b
			break
	if cfg.is_empty() or is_bundle_owned(bundle_id):
		return {"ok": false}
	var cost := int(cfg.get("cost", 0))
	var is_gems := (str(cfg.get("currency", "coins")) == "gems")
	if is_gems:
		if get_gems() < cost:
			return {"ok": false}
		profile["gems"] = maxi(0, get_gems() - cost)
	else:
		if get_coins() < cost:
			return {"ok": false}
		profile["coins"] = maxi(0, get_coins() - cost)

	var unlocked_hats := get_unlocked_hats()
	var last_hat := ""
	for h in cfg.get("hats", []):
		var hid := str(h)
		if not unlocked_hats.has(hid):
			unlocked_hats.append(hid)
		last_hat = hid
	profile["unlockedHats"] = unlocked_hats
	if not last_hat.is_empty():
		profile["selectedHatId"] = last_hat

	var unlocked_trails := get_unlocked_trails()
	var last_trail := ""
	for t in cfg.get("trails", []):
		var tid := str(t)
		if not unlocked_trails.has(tid):
			unlocked_trails.append(tid)
		last_trail = tid
	profile["unlockedTrails"] = unlocked_trails
	if not last_trail.is_empty():
		profile["selectedTrailId"] = last_trail

	var bonus_coins := int(cfg.get("bonus_coins", 0))
	var bonus_gems := int(cfg.get("bonus_gems", 0))
	var boost_runs := int(cfg.get("boost_runs", 0))
	if bonus_coins > 0:
		profile["coins"] = get_coins() + bonus_coins
	if bonus_gems > 0:
		profile["gems"] = get_gems() + bonus_gems
	if boost_runs > 0:
		profile["coinBoostRuns"] = get_coin_boost_runs() + boost_runs

	profile["xp"] = get_xp() + 60
	save_all()
	profile_changed.emit()
	return {
		"ok": true,
		"bundle_id": bundle_id,
		"title": "%s UNLOCKED!" % str(cfg["name"]).to_upper(),
		"detail": str(cfg.get("desc", "All pack items unlocked & equipped!")),
		"icon_path": str(cfg.get("icon_path", "res://assets/icons/coin_icon.png")),
		"accent": cfg.get("accent", Color(0.16, 0.72, 0.50)),
	}


