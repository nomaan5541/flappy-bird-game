extends CanvasLayer
## In-game HUD, shared circular Ability button, Golden Finch x2 banner,
## Frost Owl screen-edge frost vignette, flying coins to HUD counter,
## floating ability announcements, Pause overlay, and Game Over summary card.

signal ability_button_pressed

const AbilityHudButtonScript := preload("res://scripts/ui/ability_hud_button.gd")
const COIN_ICON_PATH := "res://assets/icons/coin_icon.png"

@onready var score_label: Label = $SafeMargin/TopBar/ScoreLabel
@onready var coin_label: Label = $SafeMargin/TopBar/CoinBadge/CoinHBox/CoinLabel
@onready var coin_icon: TextureRect = $SafeMargin/TopBar/CoinBadge/CoinHBox/CoinIcon
@onready var coin_badge: PanelContainer = $SafeMargin/TopBar/CoinBadge
@onready var pause_btn: Button = $SafeMargin/TopBar/PauseButton
@onready var ability_bar: VBoxContainer = $SafeMargin/AbilityBar
@onready var ability_badge: PanelContainer = $SafeMargin/AbilityBar/AbilityBadge
@onready var ability_badge_label: Label = $SafeMargin/AbilityBar/AbilityBadge/AbilityBadgeLabel
@onready var ability_bottom: VBoxContainer = $SafeMargin/AbilityBottom
@onready var ability_action_btn: Button = $SafeMargin/AbilityBottom/AbilityActionButton
@onready var ready_panel: PanelContainer = $SafeMargin/ReadyCenter/ReadyPanel
@onready var ready_title: Label = $SafeMargin/ReadyCenter/ReadyPanel/ReadyVBox/ReadyTitle
@onready var ready_hint: Label = $SafeMargin/ReadyCenter/ReadyPanel/ReadyVBox/ReadyHint

@onready var modal_layer: CanvasLayer = $ModalLayer
@onready var pause_overlay: ColorRect = $ModalLayer/PauseOverlay
@onready var pause_card: PanelContainer = $ModalLayer/PauseOverlay/PauseCenter/PauseCard
@onready var pause_title: Label = $ModalLayer/PauseOverlay/PauseCenter/PauseCard/PauseVBox/PauseTitle
@onready var resume_btn: Button = $ModalLayer/PauseOverlay/PauseCenter/PauseCard/PauseVBox/ResumeButton
@onready var pause_restart_btn: Button = $ModalLayer/PauseOverlay/PauseCenter/PauseCard/PauseVBox/RestartButton
@onready var music_toggle_btn: Button = $ModalLayer/PauseOverlay/PauseCenter/PauseCard/PauseVBox/AudioRow/MusicToggle
@onready var sfx_toggle_btn: Button = $ModalLayer/PauseOverlay/PauseCenter/PauseCard/PauseVBox/AudioRow/SfxToggle
@onready var pause_menu_btn: Button = $ModalLayer/PauseOverlay/PauseCenter/PauseCard/PauseVBox/MenuButton

@onready var game_over_overlay: ColorRect = $ModalLayer/GameOverOverlay
@onready var game_over_card: PanelContainer = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard
@onready var game_over_title: Label = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/GameOverTitle
@onready var new_best_badge: PanelContainer = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/NewBestBadge
@onready var new_best_label: Label = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/NewBestBadge/NewBestLabel
@onready var final_score_val: Label = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/StatsBox/ScoreRow/ScoreVal
@onready var final_score_key: Label = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/StatsBox/ScoreRow/ScoreKey
@onready var best_score_val: Label = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/StatsBox/BestRow/BestVal
@onready var best_score_key: Label = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/StatsBox/BestRow/BestKey
@onready var coins_earned_val: Label = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/StatsBox/CoinsRow/CoinsVal
@onready var coins_earned_key: Label = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/StatsBox/CoinsRow/CoinsKey
@onready var play_again_btn: Button = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/PlayAgainButton
@onready var home_btn: Button = $ModalLayer/GameOverOverlay/GameOverCenter/GameOverCard/GameOverVBox/HomeButton

@onready var floating_root: Control = $FloatingLayer

var _prev_best_at_start: int = 0
var _announced_new_best: bool = false
var _ability_hud_btn: AbilityHudButton
var _coin_mult_badge: PanelContainer
var _coin_mult_label: Label
var _mode_pill: PanelContainer
var _mode_pill_label: Label
var _powerup_bar: VBoxContainer
var _pu_badges: Dictionary = {}
var _pu_labels: Dictionary = {}
var _nightmare_tint: ColorRect
var _frost_overlay: Control
var _impact_flash: ColorRect
var _frost_intensity: float = 0.0
var _coin_tex: Texture2D
var _last_ability_info: Dictionary = {}


func _ready() -> void:
	var mode_id := GameManager.current_mode_id if GameManager != null else "classic"
	_prev_best_at_start = SaveManager.get_mode_best(mode_id) if SaveManager != null else 0
	_announced_new_best = false
	if ResourceLoader.exists(COIN_ICON_PATH):
		_coin_tex = load(COIN_ICON_PATH)

	_setup_dynamic_hud_widgets()
	_apply_styles()
	_connect_signals()
	_refresh_audio_buttons()

	score_label.text = "0"
	coin_label.text = "0"
	pause_overlay.visible = false
	game_over_overlay.visible = false
	ready_panel.visible = true
	ability_action_btn.visible = false
	_animate_ready_prompt()


func _setup_dynamic_hud_widgets() -> void:
	# 1. Shared circular AbilityHudButton placed in bottom-right safe area
	_ability_hud_btn = AbilityHudButtonScript.new()
	_ability_hud_btn.name = "SharedAbilityButton"
	_ability_hud_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_ability_hud_btn.visible = false
	ability_bottom.add_child(_ability_hud_btn)
	ability_bottom.move_child(_ability_hud_btn, 0)
	_ability_hud_btn.activated.connect(func() -> void:
		ability_button_pressed.emit()
	)

	# 1b. Mode / Time Attack / Daily Challenge status badge under top bar
	_mode_pill = PanelContainer.new()
	_mode_pill.name = "ModeStatusPill"
	_mode_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_mode_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_pill.visible = false
	_mode_pill_label = Label.new()
	_mode_pill_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeBuilder.style_label_outlined(_mode_pill_label, 24, true, Color.WHITE, Color(0.06, 0.14, 0.22, 0.94), 4)
	_mode_pill.add_child(_mode_pill_label)
	ability_bar.add_child(_mode_pill)

	# 2. Golden Finch x2 Coin Aura indicator badge
	_coin_mult_badge = PanelContainer.new()
	_coin_mult_badge.name = "CoinMultiplierBadge"
	_coin_mult_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_coin_mult_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin_mult_badge.visible = false
	_coin_mult_badge.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.96, 0.72, 0.10, 0.94), Color(1.0, 0.96, 0.65), 18, 3, 14, 6, 4)
	)
	_coin_mult_label = Label.new()
	_coin_mult_label.text = "x2 COINS  10.0s"
	_coin_mult_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeBuilder.style_label_outlined(_coin_mult_label, 22, true, Color.WHITE, Color(0.45, 0.22, 0.02, 0.95), 4)
	_coin_mult_badge.add_child(_coin_mult_label)
	ability_bar.add_child(_coin_mult_badge)

	# 2b. Active Collectible Power-Up Badges (Shield, Magnet, Slow-Mo, 2x Coin)
	_powerup_bar = VBoxContainer.new()
	_powerup_bar.name = "ActivePowerupBar"
	_powerup_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_powerup_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_powerup_bar.add_theme_constant_override("separation", 6)
	ability_bar.add_child(_powerup_bar)

	var pu_defs := [
		{"key": "shield", "icon": "res://assets/icons/powerup_shield.png", "bg": Color(0.10, 0.62, 0.78, 0.92), "border": Color(0.68, 0.98, 1.0)},
		{"key": "magnet", "icon": "res://assets/icons/powerup_magnet.png", "bg": Color(0.66, 0.22, 0.78, 0.92), "border": Color(1.0, 0.72, 1.0)},
		{"key": "slowmo", "icon": "res://assets/icons/powerup_slowmo.png", "bg": Color(0.18, 0.50, 0.82, 0.92), "border": Color(0.76, 0.96, 1.0)},
		{"key": "2x_coin", "icon": "res://assets/icons/powerup_2xcoin.png", "bg": Color(0.88, 0.62, 0.08, 0.94), "border": Color(1.0, 0.94, 0.58)},
	]
	for pd in pu_defs:
		var key := str(pd["key"])
		var badge := PanelContainer.new()
		badge.name = "PowerupBadge_%s" % key
		badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.visible = false
		badge.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(pd["bg"], pd["border"], 16, 2, 10, 5, 3))
		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 6)
		var icon_p := str(pd["icon"])
		if ResourceLoader.exists(icon_p):
			var tex := TextureRect.new()
			tex.texture = load(icon_p)
			tex.custom_minimum_size = Vector2(36, 36)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hbox.add_child(tex)
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiThemeBuilder.style_label_outlined(lbl, 21, true, Color.WHITE, Color(0.06, 0.14, 0.22, 0.92), 3)
		hbox.add_child(lbl)
		badge.add_child(hbox)
		_powerup_bar.add_child(badge)
		_pu_badges[key] = badge
		_pu_labels[key] = lbl

	# 3. Frost Owl / Slow-Mo screen-edge frost vignette (non-interactive)
	_frost_overlay = Control.new()
	_frost_overlay.name = "FrostEdgeOverlay"
	_frost_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frost_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frost_overlay.visible = false
	_frost_overlay.draw.connect(_draw_frost_overlay)
	add_child(_frost_overlay)
	move_child(_frost_overlay, 0)

	# 3b. Subtle Nightmare Mode stormy vignette tint
	_nightmare_tint = ColorRect.new()
	_nightmare_tint.name = "NightmareTintOverlay"
	_nightmare_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_nightmare_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nightmare_tint.color = Color(0.14, 0.04, 0.22, 0.22)
	_nightmare_tint.visible = false
	add_child(_nightmare_tint)
	move_child(_nightmare_tint, 0)

	# 4. Brief impact flash overlay for dramatic collision feedback
	_impact_flash = ColorRect.new()
	_impact_flash.name = "ImpactFlashOverlay"
	_impact_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_impact_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact_flash.color = Color(1.0, 0.92, 0.85, 0.0)
	_impact_flash.visible = false
	add_child(_impact_flash)


func _draw_frost_overlay() -> void:
	if _frost_intensity <= 0.01 or _frost_overlay == null:
		return
	var sz := _frost_overlay.size
	var edge := 38.0
	var a := _frost_intensity * 0.34
	var icy := Color(0.68, 0.94, 1.0, a)
	_frost_overlay.draw_rect(Rect2(0.0, 0.0, sz.x, edge), icy)
	_frost_overlay.draw_rect(Rect2(0.0, sz.y - edge, sz.x, edge), icy)
	_frost_overlay.draw_rect(Rect2(0.0, edge, edge, sz.y - edge * 2.0), icy)
	_frost_overlay.draw_rect(Rect2(sz.x - edge, edge, edge, sz.y - edge * 2.0), icy)
	var inner_a := _frost_intensity * 0.16
	_frost_overlay.draw_rect(Rect2(edge, edge, sz.x - edge * 2.0, sz.y - edge * 2.0), Color(0.76, 0.96, 1.0, inner_a), false, 8.0)


func set_frost_intensity(intensity: float) -> void:
	_frost_intensity = clampf(intensity, 0.0, 1.0)
	if _frost_overlay != null:
		_frost_overlay.visible = _frost_intensity > 0.01
		if _frost_overlay.visible:
			_frost_overlay.queue_redraw()


func configure_mode_hud(mode_id: String, time_remaining: float = 60.0) -> void:
	if _nightmare_tint != null:
		_nightmare_tint.visible = (mode_id == "nightmare")
	if _mode_pill == null or _mode_pill_label == null:
		return
	var mode_data := SaveManager.get_mode_by_id(mode_id) if SaveManager != null else {}
	var accent: Color = mode_data.get("accent", Color(0.16, 0.62, 0.90))
	var border: Color = mode_data.get("border", Color(0.08, 0.36, 0.62))
	_mode_pill.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(accent, border, 18, 2, 16, 6, 4))

	match mode_id:
		"time_attack":
			_mode_pill.visible = true
			update_time_attack_timer(time_remaining)
		"daily_challenge":
			_mode_pill.visible = true
			var target := SaveManager.get_daily_challenge_target() if SaveManager != null else 15
			update_daily_challenge_progress(0, target)
		"coin_rush":
			_mode_pill.visible = true
			_mode_pill_label.text = "COIN RUSH"
		"nightmare":
			_mode_pill.visible = true
			_mode_pill_label.text = "NIGHTMARE MODE"
		_:
			_mode_pill.visible = false


func update_time_attack_timer(time_rem: float) -> void:
	if _mode_pill_label == null or _mode_pill == null:
		return
	var secs := maxf(0.0, time_rem)
	_mode_pill_label.text = "TIME: %.1fs" % secs
	if secs <= 10.0:
		_mode_pill.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(Color(0.88, 0.22, 0.22, 0.96), Color(1.0, 0.85, 0.55), 18, 3, 16, 6, 5))
		var pulse := 1.0 + absf(sin(secs * 6.5)) * 0.08
		_mode_pill.pivot_offset = _mode_pill.size * 0.5
		_mode_pill.scale = Vector2(pulse, pulse)
	else:
		_mode_pill.scale = Vector2.ONE


func update_daily_challenge_progress(score: int, target: int) -> void:
	if _mode_pill_label == null:
		return
	if score >= target:
		_mode_pill_label.text = "DAILY GOAL CLEARED! (%d/%d)" % [score, target]
	else:
		_mode_pill_label.text = "DAILY GOAL: %d / %d" % [score, target]


func update_powerups_hud(info: Dictionary) -> void:
	var shield_on := bool(info.get("shield", false))
	var magnet_t := float(info.get("magnet", 0.0))
	var slowmo_t := float(info.get("slowmo", 0.0))
	var x2_t := float(info.get("2x_coin", 0.0))

	if _pu_badges.has("shield"):
		(_pu_badges["shield"] as Control).visible = shield_on
		(_pu_labels["shield"] as Label).text = "SHIELD ACTIVE"
	if _pu_badges.has("magnet"):
		(_pu_badges["magnet"] as Control).visible = magnet_t > 0.0
		(_pu_labels["magnet"] as Label).text = "MAGNET %.1fs" % magnet_t
	if _pu_badges.has("slowmo"):
		(_pu_badges["slowmo"] as Control).visible = slowmo_t > 0.0
		(_pu_labels["slowmo"] as Label).text = "SLOW-MO %.1fs" % slowmo_t
	if _pu_badges.has("2x_coin"):
		(_pu_badges["2x_coin"] as Control).visible = x2_t > 0.0
		(_pu_labels["2x_coin"] as Label).text = "2x COINS %.1fs" % x2_t


func _apply_styles() -> void:
	UiThemeBuilder.style_label_outlined(score_label, 88, true, Color.WHITE, Color(0.08, 0.2, 0.32, 0.92), 9)
	UiThemeBuilder.style_hud_badge(coin_badge)
	UiThemeBuilder.style_label_outlined(coin_label, 40, true, Color(1.0, 0.92, 0.35), Color(0.24, 0.14, 0.02, 0.95), 4)
	UiThemeBuilder.style_button(pause_btn, Color(0.18, 0.62, 0.92), Color(0.08, 0.38, 0.65), 32, 24, 14, 12)

	UiThemeBuilder.style_hud_badge(ability_badge)
	UiThemeBuilder.style_label_outlined(ability_badge_label, 20, true, Color.WHITE, Color(0.05, 0.16, 0.24, 0.95), 3)

	UiThemeBuilder.style_card(ready_panel, Color(1.0, 0.98, 0.92, 0.95), Color(0.22, 0.72, 0.36))
	UiThemeBuilder.style_label_outlined(ready_title, 52, true, Color(0.14, 0.62, 0.28), Color.WHITE, 5)
	ready_hint.text = "Tap anywhere to flap" if DisplayServer.is_touchscreen_available() else "Click or press Space to flap"
	ready_hint.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	ready_hint.add_theme_font_size_override("font_size", 26)
	ready_hint.add_theme_color_override("font_color", Color(0.22, 0.30, 0.36))

	UiThemeBuilder.style_card(pause_card)
	UiThemeBuilder.style_label_outlined(pause_title, 56, true, Color(0.14, 0.56, 0.84), Color.WHITE, 5)
	UiThemeBuilder.style_button(resume_btn, Color(0.18, 0.76, 0.36), Color(0.09, 0.52, 0.22), 38, 24, 24, 16)
	UiThemeBuilder.style_button(pause_restart_btn, Color(0.96, 0.68, 0.14), Color(0.72, 0.45, 0.04), 34, 24, 24, 16)
	UiThemeBuilder.style_button(pause_menu_btn, Color(0.26, 0.58, 0.86), Color(0.12, 0.36, 0.62), 31, 24, 24, 16)

	UiThemeBuilder.style_card(game_over_card)
	UiThemeBuilder.style_label_outlined(game_over_title, 60, true, Color(0.92, 0.34, 0.22), Color.WHITE, 6)
	new_best_badge.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(Color(1.0, 0.78, 0.14), Color(0.78, 0.48, 0.04), 20, 3, 22, 8, 4))
	UiThemeBuilder.style_label_outlined(new_best_label, 30, true, Color.WHITE, Color(0.55, 0.28, 0.02), 4)

	for lbl in [final_score_key, best_score_key, coins_earned_key]:
		lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
		lbl.add_theme_font_size_override("font_size", 30)
		lbl.add_theme_color_override("font_color", Color(0.28, 0.34, 0.40))

	UiThemeBuilder.style_label_outlined(final_score_val, 46, true, Color(0.14, 0.56, 0.84), Color.WHITE, 4)
	UiThemeBuilder.style_label_outlined(best_score_val, 46, true, Color(0.92, 0.62, 0.08), Color.WHITE, 4)
	UiThemeBuilder.style_label_outlined(coins_earned_val, 44, true, Color(0.88, 0.58, 0.06), Color.WHITE, 4)

	UiThemeBuilder.style_button(play_again_btn, Color(0.18, 0.78, 0.36), Color(0.09, 0.52, 0.22), 44, 28, 28, 18)
	UiThemeBuilder.style_button(home_btn, Color(0.26, 0.58, 0.86), Color(0.12, 0.36, 0.62), 34, 24, 24, 16)

	for b in [pause_btn, resume_btn, pause_restart_btn, pause_menu_btn, play_again_btn, home_btn]:
		UiThemeBuilder.attach_juicy_button(b)


func _connect_signals() -> void:
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.score_changed.connect(_on_score_changed)
	GameManager.coins_changed.connect(_on_coins_changed)
	GameManager.run_finished.connect(_on_run_finished)

	pause_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		GameManager.set_paused(true)
	)
	resume_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		GameManager.set_paused(false)
	)
	pause_restart_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		GameManager.restart_run()
	)
	pause_menu_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		GameManager.go_to_main_menu()
	)
	music_toggle_btn.pressed.connect(func() -> void:
		AudioManager.toggle_music()
		AudioManager.play_button()
		_refresh_audio_buttons()
	)
	sfx_toggle_btn.pressed.connect(func() -> void:
		AudioManager.toggle_sfx()
		_refresh_audio_buttons()
	)
	play_again_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		GameManager.restart_run()
	)
	home_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		GameManager.go_to_main_menu()
	)


func update_ability_hud(info: Dictionary) -> void:
	_last_ability_info = info
	var ability_type := str(info.get("ability_type", "PASSIVE"))
	var ability_id := str(info.get("ability_id", ""))
	var state := int(info.get("state", Bird.AbilityState.UNAVAILABLE))
	var accent: Color = info.get("accent_color", Color(0.20, 0.76, 0.52))
	var ability_name := str(info.get("ability_name", ""))
	var time_rem := float(info.get("time_remaining", 0.0))

	ability_action_btn.visible = false

	if _ability_hud_btn != null:
		_ability_hud_btn.update_state(info)
		if GameManager.state != GameManager.GameState.PLAYING and GameManager.state != GameManager.GameState.READY:
			_ability_hud_btn.visible = false

	# Top-left passive badge only shown for passive birds (Sky Robin)
	if ability_type == "PASSIVE":
		ability_badge.visible = true
		ability_badge_label.text = ability_name.to_upper()
		var pill_bg := Color(accent.r, accent.g, accent.b, 0.86)
		ability_badge.add_theme_stylebox_override(
			"panel",
			UiThemeBuilder.make_pill_style(pill_bg, Color(1.0, 1.0, 1.0, 0.65), 18, 2, 16, 8, 4)
		)
	else:
		ability_badge.visible = false

	# Golden Finch x2 Coin Aura HUD indicator & countdown
	if _coin_mult_badge != null:
		var show_x2 := (ability_id == "coin_aura" and state == Bird.AbilityState.ACTIVE)
		_coin_mult_badge.visible = show_x2
		if show_x2:
			_coin_mult_label.text = "x2 COINS • %.1fs" % time_rem


func _refresh_audio_buttons() -> void:
	var music_on := SaveManager.is_music_enabled()
	var sfx_on := SaveManager.is_sfx_enabled()
	music_toggle_btn.text = "MUSIC: ON" if music_on else "MUSIC: OFF"
	sfx_toggle_btn.text = "SFX: ON" if sfx_on else "SFX: OFF"
	UiThemeBuilder.style_button(
		music_toggle_btn,
		Color(0.22, 0.72, 0.44) if music_on else Color(0.55, 0.6, 0.66),
		Color(0.1, 0.48, 0.26) if music_on else Color(0.35, 0.4, 0.46),
		26, 20, 16, 12
	)
	UiThemeBuilder.style_button(
		sfx_toggle_btn,
		Color(0.22, 0.72, 0.44) if sfx_on else Color(0.55, 0.6, 0.66),
		Color(0.1, 0.48, 0.26) if sfx_on else Color(0.35, 0.4, 0.46),
		26, 20, 16, 12
	)


func _animate_ready_prompt() -> void:
	ready_panel.pivot_offset = ready_panel.size * 0.5
	var tw := create_tween().set_loops()
	tw.tween_property(ready_panel, "scale", Vector2(1.04, 1.04), 0.65).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ready_panel, "scale", Vector2(1.0, 1.0), 0.65).set_ease(Tween.EASE_IN_OUT)


func _on_state_changed(new_state: GameManager.GameState) -> void:
	ready_panel.visible = (new_state == GameManager.GameState.READY)
	pause_btn.visible = (new_state == GameManager.GameState.PLAYING or new_state == GameManager.GameState.READY)
	if _ability_hud_btn != null and not _last_ability_info.is_empty():
		var ab_type := str(_last_ability_info.get("ability_type", "PASSIVE"))
		_ability_hud_btn.visible = (ab_type != "PASSIVE" and new_state == GameManager.GameState.PLAYING)
	if new_state == GameManager.GameState.PAUSED:
		pause_overlay.visible = true
		pause_overlay.modulate.a = 0.0
		pause_card.scale = Vector2(0.86, 0.86)
		pause_card.pivot_offset = pause_card.size * 0.5
		var tw := create_tween().set_parallel(true)
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(pause_overlay, "modulate:a", 1.0, 0.16)
		tw.tween_property(pause_card, "scale", Vector2(1.0, 1.0), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		pause_overlay.visible = false


func _on_score_changed(new_score: int, _is_perfect: bool) -> void:
	score_label.text = str(new_score)
	score_label.pivot_offset = score_label.size * 0.5
	var tw := create_tween()
	tw.tween_property(score_label, "scale", Vector2(1.26, 1.26), 0.08).set_ease(Tween.EASE_OUT)
	tw.tween_property(score_label, "scale", Vector2(1.0, 1.0), 0.14).set_ease(Tween.EASE_OUT)

	if not _announced_new_best and _prev_best_at_start > 0 and new_score > _prev_best_at_start:
		_announced_new_best = true
		if AudioManager != null:
			AudioManager.play_new_best()
		var vp_w := get_viewport().get_visible_rect().size.x
		show_floating_text("NEW PERSONAL BEST!", Color(1.0, 0.90, 0.22), Vector2(360.0, 230.0), true)
		spawn_confetti_burst(Vector2(vp_w * 0.5, 220.0), 26, [
			Color(1.0, 0.88, 0.22), Color(1.0, 0.60, 0.14), Color(1.0, 1.0, 0.82), Color(0.32, 0.94, 0.62)
		])


func trigger_milestone_celebration(score_val: int) -> void:
	var cheer := "MILESTONE!"
	if score_val >= 50:
		cheer = "LEGENDARY!"
	elif score_val >= 30:
		cheer = "UNSTOPPABLE!"
	elif score_val >= 20:
		cheer = "ON FIRE!"
	elif score_val >= 10:
		cheer = "AWESOME!"
	var vp_w := get_viewport().get_visible_rect().size.x
	show_floating_text("%d POINTS! %s" % [score_val, cheer], Color(0.36, 0.96, 1.0), Vector2(360.0, 310.0), true)
	spawn_confetti_burst(Vector2(vp_w * 0.5, 290.0), 22, [
		Color(1.0, 0.86, 0.20), Color(0.28, 0.92, 1.0), Color(0.98, 0.44, 0.78), Color(0.34, 0.94, 0.48)
	])
	if AudioManager != null:
		AudioManager.play_new_best()


func play_impact_flash() -> void:
	if _impact_flash == null:
		return
	_impact_flash.visible = true
	_impact_flash.color = Color(1.0, 0.92, 0.82, 0.58)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_impact_flash, "color:a", 0.0, 0.30).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if _impact_flash != null:
			_impact_flash.visible = false
	)


func spawn_confetti_burst(origin_screen: Vector2, count: int = 20, palette: Array = []) -> void:
	if floating_root == null:
		return
	var cols: Array = palette if not palette.is_empty() else [
		Color(1.0, 0.86, 0.20), Color(0.28, 0.92, 1.0), Color(0.98, 0.44, 0.78), Color(0.34, 0.94, 0.48)
	]
	for i in range(count):
		var piece := ColorRect.new()
		var sz := randf_range(8.0, 15.0)
		piece.size = Vector2(sz, sz * randf_range(0.55, 1.15))
		piece.pivot_offset = piece.size * 0.5
		piece.color = cols[i % cols.size()]
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.position = origin_screen - piece.size * 0.5
		piece.rotation = randf_range(0.0, TAU)
		floating_root.add_child(piece)

		var ang := randf_range(-PI * 0.92, -PI * 0.08) + randf_range(-0.35, 0.35)
		var dist := randf_range(120.0, 290.0)
		var end_pos := origin_screen + Vector2(cos(ang) * dist, sin(ang) * dist + randf_range(140.0, 260.0))
		var dur := randf_range(0.62, 1.05)
		var tw := create_tween()
		tw.set_ignore_time_scale(true)
		tw.set_parallel(true)
		tw.tween_property(piece, "position:x", end_pos.x, dur).set_ease(Tween.EASE_OUT)
		tw.tween_property(piece, "position:y", end_pos.y, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(piece, "rotation", piece.rotation + randf_range(-8.0, 8.0), dur)
		tw.tween_property(piece, "modulate:a", 0.0, dur * 0.45).set_delay(dur * 0.55)
		tw.chain().tween_callback(piece.queue_free)


func _on_coins_changed(run_coins: int) -> void:
	coin_label.text = str(run_coins)
	if run_coins > 0:
		coin_badge.pivot_offset = coin_badge.size * 0.5
		var tw := create_tween()
		tw.tween_property(coin_badge, "scale", Vector2(1.18, 1.18), 0.07).set_ease(Tween.EASE_OUT)
		tw.tween_property(coin_badge, "scale", Vector2(1.0, 1.0), 0.13).set_ease(Tween.EASE_OUT)


var _go_xp_val: Label
var _go_obs_val: Label
var _go_near_val: Label


func _ensure_extra_game_over_rows() -> void:
	if _go_xp_val != null:
		return
	var stats_box: VBoxContainer = final_score_val.get_parent().get_parent() as VBoxContainer
	if stats_box == null:
		return
	_go_xp_val = _add_game_over_stat_row(stats_box, "XP Earned", "+0 XP", Color(0.18, 0.72, 0.42))
	_go_obs_val = _add_game_over_stat_row(stats_box, "Obstacles Passed", "0", Color(0.16, 0.56, 0.86))
	_go_near_val = _add_game_over_stat_row(stats_box, "Near Misses", "0", Color(0.92, 0.44, 0.14))


func _add_game_over_stat_row(parent_box: VBoxContainer, key_text: String, init_val: String, val_color: Color) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var k_lbl := Label.new()
	k_lbl.text = key_text
	k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	k_lbl.add_theme_font_size_override("font_size", 26)
	k_lbl.add_theme_color_override("font_color", Color(0.28, 0.34, 0.40))
	row.add_child(k_lbl)

	var v_lbl := Label.new()
	v_lbl.text = init_val
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiThemeBuilder.style_label_outlined(v_lbl, 34, true, val_color, Color.WHITE, 4)
	row.add_child(v_lbl)
	parent_box.add_child(row)
	return v_lbl


func _on_run_finished(score: int, personal_best: int, is_new_best: bool, coins_earned: int) -> void:
	_ensure_extra_game_over_rows()
	var mode_id := GameManager.current_mode_id if GameManager != null else "classic"
	var run_res: Dictionary = GameManager.last_run_result if GameManager != null else {}
	var daily_cleared := bool(run_res.get("daily_challenge_cleared", false))
	var mode_data := SaveManager.get_mode_by_id(mode_id) if SaveManager != null else {}

	if mode_id == "time_attack":
		game_over_title.text = "TIME'S UP!"
	elif mode_id == "nightmare":
		game_over_title.text = "NIGHTMARE OVER"
	elif mode_id == "daily_challenge":
		game_over_title.text = "DAILY CHALLENGE"
	elif mode_id == "coin_rush":
		game_over_title.text = "COIN RUSH OVER"
	else:
		game_over_title.text = "FLIGHT COMPLETE"

	best_score_key.text = "%s Best" % str(mode_data.get("short", "Mode"))
	final_score_val.text = str(score)
	best_score_val.text = str(personal_best)
	coins_earned_val.text = "+%d" % coins_earned
	if _go_xp_val != null:
		_go_xp_val.text = "+%d XP" % int(run_res.get("xp_gained", 0))
	if _go_obs_val != null:
		_go_obs_val.text = str(int(run_res.get("obstacles_passed", score)))
	if _go_near_val != null:
		_go_near_val.text = str(int(run_res.get("near_misses", 0)))

	if daily_cleared:
		new_best_badge.visible = true
		new_best_label.text = "DAILY BONUS! +200 COINS & +10 GEMS"
	elif is_new_best:
		new_best_badge.visible = true
		new_best_label.text = "NEW MODE BEST!"
	else:
		new_best_badge.visible = false

	if _ability_hud_btn != null:
		_ability_hud_btn.visible = false
	if _coin_mult_badge != null:
		_coin_mult_badge.visible = false
	for k in _pu_badges.keys():
		(_pu_badges[k] as Control).visible = false
	set_frost_intensity(0.0)

	# Responsive card width so it fits cleanly on all mobile and desktop aspect ratios
	var vp_sz := get_viewport().get_visible_rect().size
	game_over_card.custom_minimum_size = Vector2(minf(vp_sz.x - 36.0, 590.0), 0.0)

	# Real-time delay so the slow-motion impact tumble plays out dramatically before the card appears
	await get_tree().create_timer(0.50, true, false, true).timeout
	if not is_inside_tree():
		return
	game_over_overlay.visible = true
	game_over_overlay.modulate.a = 0.0
	game_over_card.scale = Vector2(0.80, 0.80)
	game_over_card.pivot_offset = game_over_card.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(game_over_overlay, "modulate:a", 1.0, 0.24)
	tw.tween_property(game_over_card, "scale", Vector2(1.0, 1.0), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if is_new_best or daily_cleared:
		var vp := get_viewport().get_visible_rect().size
		spawn_confetti_burst(Vector2(vp.x * 0.5, vp.y * 0.34), 30, [
			Color(1.0, 0.88, 0.22), Color(1.0, 0.62, 0.14), Color(1.0, 1.0, 0.85), Color(0.30, 0.94, 0.58)
		])
		new_best_badge.pivot_offset = new_best_badge.size * 0.5
		var pulse_tw := create_tween().set_loops()
		pulse_tw.set_ignore_time_scale(true)
		pulse_tw.tween_property(new_best_badge, "scale", Vector2(1.08, 1.08), 0.45).set_ease(Tween.EASE_IN_OUT)
		pulse_tw.tween_property(new_best_badge, "scale", Vector2(1.0, 1.0), 0.45).set_ease(Tween.EASE_IN_OUT)


func spawn_flying_coin(world_pos: Vector2, count: int = 1) -> void:
	if floating_root == null or _coin_tex == null:
		return
	var start_screen := get_viewport().get_canvas_transform() * world_pos
	var target_screen := coin_icon.global_position + coin_icon.size * 0.5 if coin_icon != null else Vector2(64.0, 56.0)
	var visual_coins := mini(count, 3)
	for i in range(visual_coins):
		var spr := TextureRect.new()
		spr.texture = _coin_tex
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spr.size = Vector2(36.0, 36.0)
		spr.pivot_offset = spr.size * 0.5
		spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var start_p := start_screen - spr.size * 0.5 + Vector2(float(i) * 18.0 - 9.0, float(i) * -10.0)
		spr.position = start_p
		spr.scale = Vector2(0.55, 0.55)
		floating_root.add_child(spr)

		var dur := 0.44 + float(i) * 0.06
		var mid_p := start_p.lerp(target_screen - spr.size * 0.5, 0.45) + Vector2(randf_range(-42.0, 42.0), -64.0)
		var tw := create_tween()
		tw.tween_property(spr, "scale", Vector2(1.18, 1.18), 0.10).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(spr, "position", mid_p, dur * 0.42).set_ease(Tween.EASE_OUT)
		tw.tween_property(spr, "position", target_screen - spr.size * 0.5, dur * 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(spr, "scale", Vector2(0.72, 0.72), dur * 0.58)
		tw.tween_callback(func() -> void:
			if is_instance_valid(spr):
				spr.queue_free()
			if coin_icon != null:
				coin_icon.pivot_offset = coin_icon.size * 0.5
				var pop := create_tween()
				pop.tween_property(coin_icon, "scale", Vector2(1.25, 1.25), 0.06)
				pop.tween_property(coin_icon, "scale", Vector2(1.0, 1.0), 0.10)
		)


func show_floating_text(text_str: String, color: Color, world_pos: Vector2, is_announcement: bool = false) -> void:
	if floating_root == null:
		return
	var lbl := Label.new()
	lbl.text = text_str
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font_sz := 42 if is_announcement else 34
	UiThemeBuilder.style_label_outlined(lbl, font_sz, true, color, Color(0.08, 0.14, 0.22, 0.94), 6 if is_announcement else 5)
	floating_root.add_child(lbl)
	var screen_pos := get_viewport().get_canvas_transform() * world_pos
	var est_w := maxf(140.0, float(text_str.length()) * float(font_sz) * 0.52)
	lbl.position = Vector2(clampf(screen_pos.x - est_w * 0.5, 16.0, get_viewport().get_visible_rect().size.x - est_w - 16.0), screen_pos.y - 24.0)
	lbl.pivot_offset = Vector2(est_w * 0.5, 22.0)

	if is_announcement:
		# Fade in, slight scale-up, hold, fade out without blocking gameplay
		lbl.modulate.a = 0.0
		lbl.scale = Vector2(0.72, 0.72)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(lbl, "modulate:a", 1.0, 0.14).set_ease(Tween.EASE_OUT)
		tw.tween_property(lbl, "scale", Vector2(1.12, 1.12), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(lbl, "position:y", lbl.position.y - 34.0, 0.45).set_ease(Tween.EASE_OUT)
		tw.chain().tween_interval(0.32)
		tw.chain().set_parallel(true)
		tw.tween_property(lbl, "modulate:a", 0.0, 0.28).set_ease(Tween.EASE_IN)
		tw.tween_property(lbl, "position:y", lbl.position.y - 68.0, 0.28).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(lbl.queue_free)
	else:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(lbl, "position:y", lbl.position.y - 66.0, 0.65).set_ease(Tween.EASE_OUT)
		tw.tween_property(lbl, "modulate:a", 0.0, 0.65).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(lbl.queue_free)
