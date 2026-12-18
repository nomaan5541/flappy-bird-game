# Skyward Feather Quest — Architecture & Roadmap

## Modular Project Layout
- `res://autoload/` — Persistent singletons (`SaveManager`, `AudioManager`, `GameManager`)
- `res://resources/` — Designer-configurable `.gd` and `.tres` data resources (`DifficultyConfig`, future bird/mission/world definitions)
- `res://scenes/main/` — Entry & menu screens (`main_menu.tscn`)
- `res://scenes/gameplay/` — Core gameplay scenes and reusable entities (`gameplay.tscn`, `bird.tscn`, `obstacle_pair.tscn`, `coin_pickup.tscn`, `parallax_world.tscn`)
- `res://scripts/gameplay/` — Physics, spawning, collision, parallax controllers
- `res://scripts/ui/` — HUD, menus, and theme builder (`ui_theme_builder.gd`)
- `res://assets/` — Original raster sprites, animations, parallax backgrounds, fonts, music, and SFX

## Persistence & Offline Support
Player stats, personal best, coins, unlocked birds, and audio settings are persisted through `PillowfortStorage` (`res://pillowfort/storage.gd`) via `SaveManager`, with defensive schema hydration and synchronous tab-close auto-save.

## External Credentials Required (Future Phases)
No external credentials are required for Phase 1 (fully self-contained offline & web-playable). Future online leaderboard and cloud profile phases will require backend project URL and public anon key configuration outside of client secrets.
