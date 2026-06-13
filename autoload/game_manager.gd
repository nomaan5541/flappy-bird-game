extends Node
## Global run state coordinator and scene transition manager.

enum GameState {
	MENU,
	READY,
	PLAYING,
	PAUSED,
	GAME_OVER,
}

signal state_changed(new_state: GameState)
signal score_changed(new_score: int, is_perfect: bool)
signal coins_changed(run_coins: int)
signal run_finished(score: int, personal_best: int, is_new_best: bool, coins_earned: int)

const SCENE_MAIN_MENU := "res://scenes/main/main_menu.tscn"
const SCENE_GAMEPLAY := "res://scenes/gameplay/gameplay.tscn"

var state: GameState = GameState.MENU
var current_mode_id: String = "classic"
var current_score: int = 0
var run_coins: int = 0
var is_new_best_this_run: bool = false
var last_run_result: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if PillowfortGamepad != null:
		PillowfortGamepad.clear_controls()


func set_state(new_state: GameState) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)


func reset_run_stats() -> void:
	current_score = 0
	run_coins = 0
	is_new_best_this_run = false
	last_run_result = {}
	score_changed.emit(0, false)
	coins_changed.emit(0)


func add_score(points: int = 1, is_perfect: bool = false) -> void:
	if state != GameState.PLAYING:
		return
	current_score += points
	score_changed.emit(current_score, is_perfect)
	if AudioManager != null:
		AudioManager.play_score()


func add_run_coin(amount: int = 1, play_sound: bool = true, is_bright: bool = false) -> void:
	if state != GameState.PLAYING or amount <= 0:
		return
	run_coins += amount
	coins_changed.emit(run_coins)
	if play_sound and AudioManager != null:
		AudioManager.play_coin(is_bright)


func finish_run(survival_sec: float = 0.0, bird_id: String = "", near_misses: int = 0) -> void:
	if state == GameState.GAME_OVER:
		return
	set_state(GameState.GAME_OVER)
	var active_world_id: String = EnvironmentManager.current_world_id if EnvironmentManager != null else "emerald_valley"
	var result := SaveManager.record_run_result(current_score, run_coins, survival_sec, bird_id, current_mode_id, near_misses, active_world_id)
	last_run_result = result
	is_new_best_this_run = bool(result.get("is_new_best", false))
	var best: int = int(result.get("mode_best", result.get("personal_best", 0)))
	var bonus_coins: int = int(result.get("new_best_bonus_coins", 0)) + int(result.get("daily_challenge_bonus_coins", 0))
	if is_new_best_this_run and AudioManager != null:
		AudioManager.play_new_best()
	run_finished.emit(current_score, best, is_new_best_this_run, run_coins + bonus_coins)


func go_to_main_menu() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	set_state(GameState.MENU)
	if PillowfortGamepad != null:
		PillowfortGamepad.clear_controls()
	get_tree().change_scene_to_file(SCENE_MAIN_MENU)


func start_run(mode_id: String = "") -> void:
	if not mode_id.is_empty():
		current_mode_id = mode_id
	elif SaveManager != null:
		current_mode_id = SaveManager.get_selected_mode_id()
	else:
		current_mode_id = "classic"
	Engine.time_scale = 1.0
	get_tree().paused = false
	reset_run_stats()
	set_state(GameState.READY)
	if PillowfortGamepad != null:
		PillowfortGamepad.clear_controls()
	get_tree().change_scene_to_file(SCENE_GAMEPLAY)


func start_classic_run() -> void:
	start_run()


func restart_run() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	reset_run_stats()
	set_state(GameState.READY)
	get_tree().reload_current_scene()


func set_paused(paused: bool) -> void:
	if paused and state == GameState.PLAYING:
		get_tree().paused = true
		set_state(GameState.PAUSED)
	elif not paused and state == GameState.PAUSED:
		get_tree().paused = false
		set_state(GameState.PLAYING)
