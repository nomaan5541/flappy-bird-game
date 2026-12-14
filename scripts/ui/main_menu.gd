extends Node2D
## Main Menu lobby screen with animated Emerald Valley backdrop, interactive living bird,
## player progression top bar, phone-game card-format Bird Collection & Shop,
## functional lobby drawers (Daily Reward, Missions, Worlds & Rank, Settings),
## and +30% larger mobile-friendly buttons and typography.

const BirdShopModal := preload("res://scripts/ui/bird_shop_modal.gd")
const CosmeticsShopTab := preload("res://scripts/ui/cosmetics_shop_tab.gd")
const MissionsModal := preload("res://scripts/ui/missions_modal.gd")
const DailyRewardsModal := preload("res://scripts/ui/daily_rewards_modal.gd")
const ProfileStatsModal := preload("res://scripts/ui/profile_stats_modal.gd")

@onready var parallax: ParallaxScroll = $ParallaxWorld
@onready var bird_preview: Bird = $BirdPreview
@onready var mode_atmosphere_overlay: ColorRect = $AtmosphereLayer/ModeAtmosphereOverlay

@onready var safe_margin: MarginContainer = $UILayer/SafeMargin
@onready var top_bar: HBoxContainer = $UILayer/SafeMargin/RootVBox/TopBar
@onready var profile_badge: PanelContainer = $UILayer/SafeMargin/RootVBox/TopBar/ProfileBadge
@onready var level_icon: TextureRect = $UILayer/SafeMargin/RootVBox/TopBar/ProfileBadge/ProfileHBox/LevelIcon
@onready var level_label: Label = $UILayer/SafeMargin/RootVBox/TopBar/ProfileBadge/ProfileHBox/ProfileVBox/LevelLabel
@onready var xp_bar: ProgressBar = $UILayer/SafeMargin/RootVBox/TopBar/ProfileBadge/ProfileHBox/ProfileVBox/XpBar
@onready var coin_badge: PanelContainer = $UILayer/SafeMargin/RootVBox/TopBar/CoinBadge
@onready var coin_icon: TextureRect = $UILayer/SafeMargin/RootVBox/TopBar/CoinBadge/CoinHBox/CoinIcon
@onready var coin_label: Label = $UILayer/SafeMargin/RootVBox/TopBar/CoinBadge/CoinHBox/CoinLabel
@onready var gem_badge: PanelContainer = $UILayer/SafeMargin/RootVBox/TopBar/GemBadge
@onready var gem_icon: TextureRect = $UILayer/SafeMargin/RootVBox/TopBar/GemBadge/GemHBox/GemIcon
@onready var gem_label: Label = $UILayer/SafeMargin/RootVBox/TopBar/GemBadge/GemHBox/GemLabel
@onready var settings_btn: Button = $UILayer/SafeMargin/RootVBox/TopBar/SettingsButton

@onready var title_top: Label = $UILayer/SafeMargin/RootVBox/TitleBox/TitleTop
@onready var title_bottom: Label = $UILayer/SafeMargin/RootVBox/TitleBox/TitleBottom
@onready var subtitle_badge: PanelContainer = $UILayer/SafeMargin/RootVBox/TitleBox/SubtitleBadge
@onready var subtitle_label: Label = $UILayer/SafeMargin/RootVBox/TitleBox/SubtitleBadge/SubtitleLabel
@onready var center_spacer: Control = $UILayer/SafeMargin/RootVBox/CenterSpacer

@onready var mode_preview_strip: ModePreviewStrip = $UILayer/SafeMargin/RootVBox/ModePreviewStrip

@onready var bottom_area: VBoxContainer = $UILayer/SafeMargin/RootVBox/BottomCenter/BottomArea
@onready var lobby_row: HBoxContainer = $UILayer/SafeMargin/RootVBox/BottomCenter/BottomArea/LobbyRow
@onready var daily_btn: Button = $UILayer/SafeMargin/RootVBox/BottomCenter/BottomArea/LobbyRow/DailyRewardBtn
@onready var missions_btn: Button = $UILayer/SafeMargin/RootVBox/BottomCenter/BottomArea/LobbyRow/MissionsBtn
@onready var birds_btn: Button = $UILayer/SafeMargin/RootVBox/BottomCenter/BottomArea/LobbyRow/BirdsBtn
@onready var worlds_btn: Button = $UILayer/SafeMargin/RootVBox/BottomCenter/BottomArea/LobbyRow/WorldsBtn
@onready var status_ticker: PanelContainer = $UILayer/SafeMargin/RootVBox/BottomCenter/BottomArea/StatusTicker
@onready var ticker_label: Label = $UILayer/SafeMargin/RootVBox/BottomCenter/BottomArea/StatusTicker/TickerLabel

@onready var play_btn: Button = $UILayer/SafeMargin/RootVBox/BottomCenter/BottomArea/PlayButton
@onready var controls_hint: Label = $UILayer/SafeMargin/RootVBox/BottomCenter/BottomArea/ControlsHint

@onready var modal_overlay: ColorRect = $ModalLayer/ModalOverlay
@onready var modal_card: PanelContainer = $ModalLayer/ModalOverlay/ModalCenter/ModalCard
@onready var modal_title: Label = $ModalLayer/ModalOverlay/ModalCenter/ModalCard/ModalVBox/ModalHeader/ModalTitle
@onready var modal_close_btn: Button = $ModalLayer/ModalOverlay/ModalCenter/ModalCard/ModalVBox/ModalHeader/CloseButton
@onready var modal_body: VBoxContainer = $ModalLayer/ModalOverlay/ModalCenter/ModalCard/ModalVBox/ModalBody

var _active_modal: String = ""
var _is_closing_modal: bool = false
var _anim_time: float = 0.0
var _button_anim_state: Dictionary = {}
var _atmosphere_tween: Tween
var _last_applied_mode_id: String = ""
var _shop_showcase_root: Control


func _ready() -> void:
	GameManager.set_state(GameManager.GameState.MENU)
	parallax.base_speed = 115.0
	# Keep midground windmill blades cleanly below the showcase bird's open sky lane on the home screen
	if parallax.midground_segments != null:
		parallax.midground_segments.position.y = 115.0
	if EnvironmentManager != null:
		parallax.apply_world(EnvironmentManager.get_current_world(), EnvironmentManager.current_weather)
	bird_preview.set_showcase_mode(true)
	bird_preview.apply_selected_cosmetic()

	_apply_styles()
	_refresh_all_ui()
	_apply_mode_atmosphere(SaveManager.get_selected_mode_id(), false)

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_responsive_layout):
		vp.size_changed.connect(_update_responsive_layout)
	call_deferred("_update_responsive_layout")

	SaveManager.profile_changed.connect(_refresh_all_ui)
	if EnvironmentManager != null:
		EnvironmentManager.world_changed.connect(_on_world_changed)
	if mode_preview_strip != null:
		mode_preview_strip.mode_selected.connect(_on_mode_card_selected)

	play_btn.pressed.connect(_on_play_pressed)
	settings_btn.pressed.connect(func() -> void: _open_modal("settings"))
	daily_btn.pressed.connect(func() -> void: _open_modal("daily"))
	missions_btn.pressed.connect(func() -> void: _open_modal("missions"))
	birds_btn.pressed.connect(func() -> void: _open_modal("birds"))
	worlds_btn.pressed.connect(func() -> void: _open_modal("worlds"))
	modal_close_btn.pressed.connect(_close_modal)

	# Make top-left Level & XP pill clickable to open Player Profile & Flight Statistics
	profile_badge.mouse_filter = Control.MOUSE_FILTER_STOP
	profile_badge.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	profile_badge.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			UiThemeBuilder.pulse_control(profile_badge, 1.08, Color(0.88, 0.98, 1.0))
			_open_modal("profile")
			get_viewport().set_input_as_handled()
	)

	# Make SubtitleBadge tappable to open the Mode & Worlds modal directly
	subtitle_badge.mouse_filter = Control.MOUSE_FILTER_STOP
	subtitle_badge.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	subtitle_badge.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			_open_modal("worlds")
			get_viewport().set_input_as_handled()
	)

	# Wire juicy hover/press squash-and-stretch + staggered idle breathing on all lobby buttons
	_register_juicy_button(daily_btn, 0.0, 0.022)
	_register_juicy_button(missions_btn, 0.85, 0.022)
	_register_juicy_button(birds_btn, 1.70, 0.022)
	_register_juicy_button(worlds_btn, 2.55, 0.022)
	_register_juicy_button(settings_btn, 1.20, 0.016)
	_register_juicy_button(play_btn, 0.40, 0.032)
	_register_juicy_button(modal_close_btn, 0.0, 0.0)


func _update_responsive_layout() -> void:
	var vp_size := get_viewport_rect().size
	var is_wide := vp_size.x >= 960.0

	if safe_margin != null:
		var side_m := 36 if is_wide else 16
		safe_margin.add_theme_constant_override("margin_left", side_m)
		safe_margin.add_theme_constant_override("margin_right", side_m)
		safe_margin.add_theme_constant_override("margin_top", 20 if is_wide else 16)
		safe_margin.add_theme_constant_override("margin_bottom", 20 if is_wide else 18)

	if top_bar != null:
		top_bar.add_theme_constant_override("separation", 14 if is_wide else 8)
	if level_icon != null:
		level_icon.custom_minimum_size = Vector2(56, 56) if is_wide else Vector2(46, 46)
	if xp_bar != null:
		xp_bar.custom_minimum_size = Vector2(132, 16) if is_wide else Vector2(82, 14)
	if coin_icon != null:
		coin_icon.custom_minimum_size = Vector2(54, 54) if is_wide else Vector2(44, 44)
	if gem_icon != null:
		gem_icon.custom_minimum_size = Vector2(54, 54) if is_wide else Vector2(44, 44)
	if settings_btn != null:
		settings_btn.custom_minimum_size = Vector2(212, 80) if is_wide else Vector2(162, 72)
		settings_btn.add_theme_constant_override("icon_max_width", 48 if is_wide else 38)
		settings_btn.add_theme_font_size_override("font_size", 24 if is_wide else 20)

	if bottom_area != null:
		bottom_area.custom_minimum_size.x = 768.0 if is_wide else minf(680.0, vp_size.x - 32.0)
	if lobby_row != null:
		lobby_row.add_theme_constant_override("separation", 14 if is_wide else 10)
	var lobby_btn_sz := Vector2(180, 148) if is_wide else Vector2(154, 136)
	var lobby_icon_w := 86 if is_wide else 74
	var lobby_font_sz := 24 if is_wide else 21
	for b in [daily_btn, missions_btn, birds_btn, worlds_btn]:
		if b != null:
			b.custom_minimum_size = lobby_btn_sz
			var max_w := (lobby_icon_w + 16) if b == worlds_btn else lobby_icon_w
			b.add_theme_constant_override("icon_max_width", max_w)
			b.add_theme_font_size_override("font_size", lobby_font_sz)

	if controls_hint != null:
		controls_hint.text = "Tap PLAY to Fly  •  Tap Bird to Say Hi!" if DisplayServer.is_touchscreen_available() else "Click PLAY or Press Space to Fly"

	if _active_modal == "birds" and _shop_showcase_root != null and _shop_showcase_root.visible:
		_populate_full_screen_shop()
	elif modal_overlay != null and modal_overlay.visible and not _active_modal.is_empty():
		_size_modal_for_kind(_active_modal)

	call_deferred("_position_showcase_bird")


func _position_showcase_bird() -> void:
	if bird_preview == null or center_spacer == null:
		return
	var spacer_rect := center_spacer.get_global_rect()
	if spacer_rect.size.y > 40.0:
		var screen_center := Vector2(
			spacer_rect.position.x + spacer_rect.size.x * 0.5,
			spacer_rect.position.y + spacer_rect.size.y * 0.50
		)
		var world_pt := get_canvas_transform().affine_inverse() * screen_center
		bird_preview.global_position = world_pt
	else:
		bird_preview.position = Vector2(360.0, 486.0)


func _register_juicy_button(btn: Button, phase: float, idle_amp: float) -> void:
	if btn == null:
		return
	_button_anim_state[btn] = {
		"phase": phase,
		"amp": idle_amp,
		"hovered": false,
		"pressed": false,
	}
	btn.mouse_entered.connect(func() -> void:
		if _button_anim_state.has(btn):
			_button_anim_state[btn]["hovered"] = true
	)
	btn.mouse_exited.connect(func() -> void:
		if _button_anim_state.has(btn):
			_button_anim_state[btn]["hovered"] = false
			_button_anim_state[btn]["pressed"] = false
	)
	btn.button_down.connect(func() -> void:
		if _button_anim_state.has(btn):
			_button_anim_state[btn]["pressed"] = true
	)
	btn.button_up.connect(func() -> void:
		if _button_anim_state.has(btn):
			_button_anim_state[btn]["pressed"] = false
	)


func _process(delta: float) -> void:
	_anim_time += delta

	# Lively idle breathing, hover/press squash-and-stretch, and notification badge pulse
	var daily_notify := SaveManager != null and SaveManager.has_daily_notification()
	var mission_notify := SaveManager != null and SaveManager.get_claimable_mission_count() > 0

	for raw_btn in _button_anim_state.keys():
		if not is_instance_valid(raw_btn):
			continue
		var btn: Button = raw_btn as Button
		if btn == null:
			continue
		var st: Dictionary = _button_anim_state[raw_btn]
		btn.pivot_offset = btn.size * 0.5
		var target_scale := Vector2.ONE
		if bool(st["pressed"]):
			target_scale = Vector2(1.07, 0.90)
		elif bool(st["hovered"]):
			target_scale = Vector2(1.06, 1.06)
		else:
			var amp := float(st["amp"])
			var is_notified: bool = (btn == daily_btn and daily_notify) or (btn == missions_btn and mission_notify)
			if is_notified:
				var pulse := 1.0 + absf(sin(_anim_time * 4.8 + float(st["phase"]))) * 0.075
				target_scale = Vector2(pulse, pulse)
			elif amp > 0.0:
				var s := 1.0 + sin(_anim_time * 2.5 + float(st["phase"])) * amp
				target_scale = Vector2(s, 1.0 + cos(_anim_time * 2.5 + float(st["phase"])) * amp * 0.65)
		btn.scale = btn.scale.lerp(target_scale, minf(1.0, delta * 14.0))

	# Gentle title & mode badge floating pulse
	if is_instance_valid(subtitle_badge):
		subtitle_badge.pivot_offset = subtitle_badge.size * 0.5
		var sb_s := 1.0 + sin(_anim_time * 2.2) * 0.022
		subtitle_badge.scale = Vector2(sb_s, sb_s)
	if is_instance_valid(title_top):
		title_top.pivot_offset = title_top.size * 0.5
		var tt_s := 1.0 + sin(_anim_time * 1.9) * 0.014
		title_top.scale = Vector2(tt_s, tt_s)


func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_update_responsive_layout):
		vp.size_changed.disconnect(_update_responsive_layout)
	if SaveManager != null and SaveManager.profile_changed.is_connected(_refresh_all_ui):
		SaveManager.profile_changed.disconnect(_refresh_all_ui)
	if EnvironmentManager != null and EnvironmentManager.world_changed.is_connected(_on_world_changed):
		EnvironmentManager.world_changed.disconnect(_on_world_changed)


func _on_world_changed(cfg: WorldEnvironmentConfig) -> void:
	if parallax != null and cfg != null:
		parallax.apply_world(cfg, EnvironmentManager.current_weather)
	_refresh_mode_badge()
	_apply_mode_atmosphere(SaveManager.get_selected_mode_id(), true)


func _input(event: InputEvent) -> void:
	if _active_modal == "birds" and _shop_showcase_root != null and _shop_showcase_root.visible:
		if event.is_action_pressed("pause"):
			_close_modal()
			get_viewport().set_input_as_handled()
			return
		var on_changed := func(_was_purchase: bool) -> void:
			bird_preview.play_happy_reaction()
		if BirdShopModal.handle_key_navigation(event, _shop_showcase_root, get_viewport_rect().size, on_changed, _close_modal):
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _active_modal == "birds" and _shop_showcase_root != null and _shop_showcase_root.visible:
		return

	if modal_overlay.visible:
		if event.is_action_pressed("pause"):
			_close_modal()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("flap"):
		get_viewport().set_input_as_handled()
		_on_play_pressed()
		return

	# Interactive tap on the bird preview in the sky triggers a playful chirp & hop
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var world_pt := get_global_mouse_position()
			if world_pt.distance_to(bird_preview.global_position) <= 145.0:
				bird_preview.play_happy_reaction()
				get_viewport().set_input_as_handled()


func _apply_styles() -> void:
	UiThemeBuilder.style_hud_badge(profile_badge)
	UiThemeBuilder.style_hud_badge(coin_badge)
	UiThemeBuilder.style_hud_badge(gem_badge)

	UiThemeBuilder.style_label_outlined(level_label, 27, true, Color(0.95, 1.0, 0.85), Color(0.06, 0.22, 0.30, 0.95), 4)
	UiThemeBuilder.style_label_outlined(coin_label, 35, true, Color(1.0, 0.92, 0.35), Color(0.24, 0.14, 0.02, 0.95), 4)
	UiThemeBuilder.style_label_outlined(gem_label, 35, true, Color(0.56, 0.96, 1.0), Color(0.04, 0.22, 0.38, 0.95), 4)

	# XP mini progress bar styling
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.05, 0.12, 0.20, 0.85)
	xp_bg.set_corner_radius_all(6)
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.28, 0.90, 0.44, 1.0)
	xp_fill.set_corner_radius_all(6)
	xp_bar.add_theme_stylebox_override("background", xp_bg)
	xp_bar.add_theme_stylebox_override("fill", xp_fill)

	UiThemeBuilder.style_button(settings_btn, Color(0.18, 0.62, 0.92), Color(0.08, 0.38, 0.65), 22, 22, 14, 10)

	UiThemeBuilder.style_label_outlined(title_top, 74, true, Color(1.0, 0.97, 0.82), Color(0.06, 0.32, 0.46, 0.96), 11)
	UiThemeBuilder.style_label_outlined(title_bottom, 60, true, Color(1.0, 0.82, 0.18), Color(0.36, 0.18, 0.02, 0.96), 10)

	UiThemeBuilder.style_label_outlined(subtitle_label, 23, true, Color.WHITE, Color(0.06, 0.20, 0.14, 0.88), 3)

	# Lobby action buttons with bold, crisp expanded icons and clean padding
	UiThemeBuilder.style_button(daily_btn, Color(0.95, 0.56, 0.16), Color(0.68, 0.32, 0.04), 22, 24, 8, 8)
	UiThemeBuilder.style_button(missions_btn, Color(0.22, 0.68, 0.92), Color(0.08, 0.42, 0.68), 22, 24, 8, 8)
	UiThemeBuilder.style_button(birds_btn, Color(0.56, 0.38, 0.88), Color(0.34, 0.18, 0.62), 22, 24, 8, 8)
	UiThemeBuilder.style_button(worlds_btn, Color(0.18, 0.72, 0.48), Color(0.08, 0.46, 0.28), 22, 24, 8, 8)

	status_ticker.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(Color(0.07, 0.20, 0.30, 0.78), Color(0.94, 0.98, 1.0, 0.48), 20, 2, 22, 8, 4))
	UiThemeBuilder.style_label_outlined(ticker_label, 21, false, Color(0.96, 0.99, 1.0), Color(0.05, 0.14, 0.22, 0.88), 3)

	UiThemeBuilder.style_button(play_btn, Color(0.16, 0.82, 0.36), Color(0.07, 0.52, 0.2), 58, 36, 32, 16)
	UiThemeBuilder.style_label_outlined(controls_hint, 24, false, Color.WHITE, Color(0.08, 0.2, 0.28, 0.9), 4)

	# Modal styling (+30% scale)
	UiThemeBuilder.style_card(modal_card)
	UiThemeBuilder.style_label_outlined(modal_title, 40, true, Color(0.14, 0.52, 0.82), Color.WHITE, 5)
	UiThemeBuilder.style_button(modal_close_btn, Color(0.88, 0.32, 0.26), Color(0.58, 0.16, 0.12), 29, 18, 14, 8)


func _on_mode_card_selected(mode_id: String) -> void:
	_apply_mode_atmosphere(mode_id, true)
	bird_preview.play_happy_reaction()
	UiThemeBuilder.pulse_control(subtitle_badge, 1.09, Color(1.0, 0.98, 0.84, 1.0))
	UiThemeBuilder.pulse_control(status_ticker, 1.06, Color(1.0, 0.98, 0.84, 1.0))


func _apply_mode_atmosphere(mode_id: String, animate: bool = true) -> void:
	if SaveManager == null:
		return
	var mode_data := SaveManager.get_mode_by_id(mode_id)
	var target_tint: Color = mode_data.get("atmosphere_tint", Color.WHITE)
	var target_overlay: Color = mode_data.get("overlay_color", Color(0.0, 0.0, 0.0, 0.0))
	var target_speed: float = float(mode_data.get("scroll_speed", 115.0))
	_last_applied_mode_id = mode_id

	if _atmosphere_tween != null and _atmosphere_tween.is_valid():
		_atmosphere_tween.kill()

	if not animate:
		if parallax != null:
			parallax.modulate = target_tint
			parallax.base_speed = target_speed
		if mode_atmosphere_overlay != null:
			mode_atmosphere_overlay.color = target_overlay
		return

	_atmosphere_tween = create_tween().set_parallel(true)
	if parallax != null:
		_atmosphere_tween.tween_property(parallax, "modulate", target_tint, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_atmosphere_tween.tween_property(parallax, "base_speed", target_speed, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if mode_atmosphere_overlay != null:
		_atmosphere_tween.tween_property(mode_atmosphere_overlay, "color", target_overlay, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _refresh_mode_badge() -> void:
	if SaveManager == null or not is_instance_valid(subtitle_label) or not is_instance_valid(subtitle_badge):
		return
	var mode_data := SaveManager.get_selected_mode_data()
	var world_name := "EMERALD VALLEY"
	if EnvironmentManager != null and EnvironmentManager.get_current_world() != null:
		world_name = EnvironmentManager.get_current_world().display_name.to_upper()
	subtitle_label.text = "%s  •  %s" % [world_name, str(mode_data.get("badge", "CLASSIC FLIGHT"))]
	var accent: Color = mode_data.get("accent", Color(0.14, 0.62, 0.32))
	subtitle_badge.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(accent.r, accent.g, accent.b, 0.94), Color(0.96, 0.99, 1.0, 0.88), 22, 2, 24, 8, 4)
	)


var _last_displayed_coins: int = -1
var _last_displayed_gems: int = -1


func _refresh_all_ui() -> void:
	level_label.text = "LV %d" % SaveManager.get_player_level()
	xp_bar.value = SaveManager.get_level_progress_ratio() * 100.0
	var cur_coins := SaveManager.get_coins()
	var cur_gems := SaveManager.get_gems()
	coin_label.text = str(cur_coins)
	gem_label.text = str(cur_gems)
	if _last_displayed_coins >= 0 and cur_coins != _last_displayed_coins:
		UiThemeBuilder.pulse_control(coin_badge, 1.18, Color(1.0, 0.94, 0.56, 1.0))
	if _last_displayed_gems >= 0 and cur_gems != _last_displayed_gems:
		UiThemeBuilder.pulse_control(gem_badge, 1.18, Color(0.68, 0.96, 1.0, 1.0))
	_last_displayed_coins = cur_coins
	_last_displayed_gems = cur_gems
	bird_preview.apply_selected_cosmetic()
	_refresh_mode_badge()

	var mode_id := SaveManager.get_selected_mode_id()
	if mode_preview_strip != null:
		mode_preview_strip.refresh_cards()
		if _last_applied_mode_id != "" and _last_applied_mode_id != mode_id:
			mode_preview_strip.scroll_to_selected(true)
			_apply_mode_atmosphere(mode_id, true)

	# Daily reward & free spin badge indicator
	daily_btn.text = "DAILY !" if SaveManager.has_daily_notification() else "DAILY"

	# Missions & achievements badge indicator
	var claimable := SaveManager.get_claimable_mission_count()
	missions_btn.text = "MISSIONS !" if claimable > 0 else "MISSIONS"

	birds_btn.text = "SHOP"
	worlds_btn.text = "WORLDS"

	var bird_data := SaveManager.get_selected_bird_data()
	var mode_data := SaveManager.get_mode_by_id(mode_id)
	var mode_best := SaveManager.get_mode_best(mode_id)
	var boost_tag := "  •  2x COINS!" if SaveManager.has_coin_boost() else ""
	ticker_label.text = "%s  •  %s Best: %d%s" % [
		str(bird_data.get("name", "Sky Robin")), str(mode_data.get("short", "CLASSIC")), mode_best, boost_tag
	]

	# Avoid tearing down self-managed modals (Daily spin wheel, Missions tabs, or Full-Screen Birds Showcase) on profile_changed
	if modal_overlay.visible and not _active_modal.is_empty() and _active_modal != "daily" and _active_modal != "missions" and _active_modal != "birds":
		_populate_modal(_active_modal)


func _ensure_shop_showcase_root() -> Control:
	if _shop_showcase_root != null and is_instance_valid(_shop_showcase_root):
		return _shop_showcase_root
	var layer := get_node_or_null("ModalLayer")
	if layer == null:
		return null
	_shop_showcase_root = Control.new()
	_shop_showcase_root.name = "FullScreenShopShowcase"
	_shop_showcase_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_showcase_root.visible = false
	layer.add_child(_shop_showcase_root)
	return _shop_showcase_root


func _populate_full_screen_shop() -> void:
	var root := _ensure_shop_showcase_root()
	if root == null:
		return
	var on_changed := func(_was_purchase: bool) -> void:
		bird_preview.play_happy_reaction()
	BirdShopModal.build_full_screen(root, get_viewport_rect().size, on_changed, _close_modal)


func _open_modal(kind: String) -> void:
	if _is_closing_modal:
		return
	AudioManager.play_button()
	if kind == "daily":
		DailyRewardsModal.reset_session_state()
	elif kind == "birds":
		BirdShopModal.reset_tab()
		_active_modal = "birds"
		modal_overlay.visible = false
		var root := _ensure_shop_showcase_root()
		if root != null:
			_populate_full_screen_shop()
			root.visible = true
			root.modulate.a = 0.0
			var tw_shop := create_tween()
			tw_shop.tween_property(root, "modulate:a", 1.0, 0.20).set_ease(Tween.EASE_OUT)
		return
	_active_modal = kind
	_size_modal_for_kind(kind)
	_populate_modal(kind)
	modal_overlay.visible = true
	modal_overlay.modulate.a = 0.0
	modal_card.scale = Vector2(0.86, 0.86)
	modal_card.pivot_offset = modal_card.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(modal_overlay, "modulate:a", 1.0, 0.18)
	tw.tween_property(modal_card, "scale", Vector2(1.0, 1.0), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _size_modal_for_kind(kind: String) -> void:
	var vp := get_viewport_rect().size
	if kind == "birds":
		var w := minf(vp.x - 28.0, 1040.0)
		var h := minf(vp.y - 44.0, 1120.0)
		modal_card.custom_minimum_size = Vector2(w, h)
	elif kind == "missions":
		var w := minf(vp.x - 28.0, 740.0)
		var h := minf(vp.y - 40.0, 1080.0)
		modal_card.custom_minimum_size = Vector2(w, h)
	elif kind == "daily":
		var w := minf(vp.x - 28.0, 680.0)
		var h := minf(vp.y - 40.0, 960.0)
		modal_card.custom_minimum_size = Vector2(w, h)
	elif kind == "worlds":
		var w := minf(vp.x - 28.0, 720.0)
		var h := minf(vp.y - 44.0, 1060.0)
		modal_card.custom_minimum_size = Vector2(w, h)
	elif kind == "profile":
		var w := minf(vp.x - 28.0, 720.0)
		var h := minf(vp.y - 44.0, 1020.0)
		modal_card.custom_minimum_size = Vector2(w, h)
	else:
		var w := minf(vp.x - 36.0, 650.0)
		modal_card.custom_minimum_size = Vector2(w, 0.0)


func _close_modal() -> void:
	if _is_closing_modal:
		return
	if _active_modal == "daily" and DailyRewardsModal.is_spinning:
		return
	if _active_modal == "birds" and CosmeticsShopTab.is_opening_box:
		return
	AudioManager.play_button()
	if _active_modal == "birds" and _shop_showcase_root != null and _shop_showcase_root.visible:
		_is_closing_modal = true
		var tw_shop := create_tween()
		tw_shop.tween_property(_shop_showcase_root, "modulate:a", 0.0, 0.14).set_ease(Tween.EASE_IN)
		tw_shop.tween_callback(func() -> void:
			_is_closing_modal = false
			_active_modal = ""
			if is_instance_valid(_shop_showcase_root):
				_shop_showcase_root.visible = false
				for ch in _shop_showcase_root.get_children():
					ch.queue_free()
		)
		return
	if _active_modal == "daily":
		DailyRewardsModal.reset_session_state()
	_is_closing_modal = true
	modal_card.pivot_offset = modal_card.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(modal_overlay, "modulate:a", 0.0, 0.14).set_ease(Tween.EASE_IN)
	tw.tween_property(modal_card, "scale", Vector2(0.88, 0.88), 0.14).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		_is_closing_modal = false
		_active_modal = ""
		modal_overlay.visible = false
	)


func _clear_modal_body() -> void:
	for child in modal_body.get_children():
		child.queue_free()


func _populate_modal(kind: String) -> void:
	_clear_modal_body()
	modal_body.clip_contents = true
	match kind:
		"daily":
			modal_title.text = "DAILY & LUCKY SPIN"
			_build_daily_modal()
		"missions":
			modal_title.text = "MISSIONS & BADGES"
			_build_missions_modal()
		"birds":
			modal_title.text = "BIRDS & SHOP"
			_build_birds_modal()
		"worlds":
			modal_title.text = "GAME MODES & WORLDS"
			_build_worlds_modal()
		"profile":
			modal_title.text = "PLAYER PROFILE"
			_build_profile_modal()
		"settings":
			modal_title.text = "SETTINGS"
			_build_settings_modal()


func _make_modal_label(text_str: String, font_size: int = 24, color: Color = Color(0.20, 0.26, 0.34)) -> Label:
	var lbl := Label.new()
	lbl.text = text_str
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _build_daily_modal() -> void:
	DailyRewardsModal.build_into(modal_body, get_viewport_rect().size, func() -> void:
		bird_preview.play_happy_reaction()
	)


func _build_missions_modal() -> void:
	var on_go := func(action: String) -> void:
		_close_modal()
		if action == "birds":
			_open_modal("birds")
		else:
			_on_play_pressed()
	var on_claimed := func() -> void:
		bird_preview.play_happy_reaction()
	MissionsModal.build_into(modal_body, get_viewport_rect().size, on_go, on_claimed)


func _build_birds_modal() -> void:
	BirdShopModal.build_into(modal_body, get_viewport_rect().size, func(_was_purchase: bool) -> void:
		bird_preview.play_happy_reaction()
	)


func _build_profile_modal() -> void:
	ProfileStatsModal.build_into(modal_body, get_viewport_rect().size, func() -> void:
		AudioManager.play_button()
		_active_modal = "missions"
		_size_modal_for_kind("missions")
		_populate_modal("missions")
	)


func _build_worlds_modal() -> void:
	var sep := HSeparator.new()
	modal_body.add_child(sep)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.clip_contents = true

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 14)
	scroll.add_child(pad)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	pad.add_child(list)
	modal_body.add_child(scroll)

	# Section 1: All 5 Game Modes
	var modes_hdr := Label.new()
	modes_hdr.text = "GAME MODES"
	UiThemeBuilder.style_label_outlined(modes_hdr, 24, true, Color(0.14, 0.48, 0.78), Color.WHITE, 3)
	list.add_child(modes_hdr)

	var mode_difficulty := {
		"classic": "Normal",
		"coin_rush": "Normal",
		"time_attack": "Fast",
		"nightmare": "Extreme",
		"daily_challenge": "Seeded",
	}

	var current_mode := SaveManager.get_selected_mode_id()
	for m in SaveManager.GAME_MODES:
		var mid := str(m["id"])
		var is_cur := (mid == current_mode)
		var accent: Color = m.get("accent", Color(0.18, 0.70, 0.44))
		var border: Color = m.get("border", Color(0.08, 0.44, 0.24))
		var m_best := SaveManager.get_mode_best(mid)
		var preview_path := str(m.get("preview_path", ""))
		var diff_str := str(mode_difficulty.get(mid, "Normal"))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color(0.92, 0.99, 0.95) if is_cur else Color(0.99, 0.98, 0.94)
		card.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(bg, accent, 18, 3 if is_cur else 2, 12, 10, 4))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		# Mode thumbnail icon
		if not preview_path.is_empty() and ResourceLoader.exists(preview_path):
			var thumb_frame := PanelContainer.new()
			thumb_frame.custom_minimum_size = Vector2(72, 72)
			thumb_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			thumb_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
			var tsb := StyleBoxFlat.new()
			tsb.bg_color = border
			tsb.set_corner_radius_all(12)
			thumb_frame.add_theme_stylebox_override("panel", tsb)
			var thumb := TextureRect.new()
			thumb.texture = load(preview_path)
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			thumb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
			thumb_frame.add_child(thumb)
			row.add_child(thumb_frame)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.add_theme_constant_override("separation", 2)

		var extra_tag := ""
		if mid == "daily_challenge":
			extra_tag = "  •  CLEARED!" if SaveManager.is_daily_challenge_completed_today() else "  •  GOAL: 15"

		var name_lbl := Label.new()
		name_lbl.text = "%s  •  Best: %d%s" % [str(m["name"]), m_best, extra_tag]
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
		name_lbl.add_theme_font_size_override("font_size", 20)
		name_lbl.add_theme_color_override("font_color", accent.darkened(0.24))
		info.add_child(name_lbl)

		var meta_lbl := _make_modal_label("%s  •  Difficulty: %s" % [str(m.get("tag", "Arcade")), diff_str], 15, accent.darkened(0.14))
		info.add_child(meta_lbl)

		var desc_lbl := _make_modal_label(str(m["desc"]), 15, Color(0.24, 0.32, 0.40))
		info.add_child(desc_lbl)
		row.add_child(info)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(128, 54)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.focus_mode = Control.FOCUS_NONE
		if is_cur:
			btn.text = "ACTIVE"
			btn.disabled = true
			UiThemeBuilder.style_button(btn, Color(0.16, 0.76, 0.36), Color(0.08, 0.50, 0.20), 19, 16, 10, 8)
			btn.add_theme_stylebox_override("disabled", UiThemeBuilder.make_pill_style(Color(0.16, 0.74, 0.36), Color(0.08, 0.50, 0.20), 16, 2, 10, 8, 3))
		else:
			btn.text = "SELECT"
			UiThemeBuilder.style_button(btn, accent, border, 19, 16, 10, 8)
			UiThemeBuilder.attach_juicy_button(btn)
			btn.pressed.connect(func() -> void:
				AudioManager.play_button()
				SaveManager.set_selected_mode_id(mid)
				bird_preview.play_happy_reaction()
			)
		row.add_child(btn)
		list.add_child(card)

	# Section 2: All 6 Worlds
	var best := SaveManager.get_personal_best()
	var rank := maxi(1, 25 - int(best / 2))
	var worlds_hdr := Label.new()
	worlds_hdr.text = "WORLDS  •  RANK #%d (BEST: %d)" % [rank, best]
	UiThemeBuilder.style_label_outlined(worlds_hdr, 23, true, Color(0.14, 0.54, 0.28), Color.WHITE, 3)
	list.add_child(worlds_hdr)

	if EnvironmentManager == null:
		return
	var core_world_ids := [
		"emerald_valley",
		"tropical_paradise",
		"frozen_kingdom",
		"neon_cyber_city",
		"sunset_kingdom",
		"space_galaxy",
	]
	for wid in core_world_ids:
		var w := EnvironmentManager.get_world(wid)
		var unlocked := EnvironmentManager.is_world_unlocked(w.world_id)
		var is_cur := (EnvironmentManager.current_world_id == w.world_id)
		var w_best := SaveManager.get_world_best(w.world_id)
		var weather_name := EnvironmentManager.get_weather_name(w.default_weather)
		var w_desc := EnvironmentManager.get_world_description(w.world_id)

		var w_card := PanelContainer.new()
		w_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var w_accent := w.sky_mid_color.lerp(w.sky_top_color, 0.45)
		var w_bg := Color(0.92, 0.99, 0.95) if is_cur else Color(0.99, 0.98, 0.94)
		w_card.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(w_bg, Color(0.16, 0.76, 0.36) if is_cur else w_accent, 18, 3 if is_cur else 2, 12, 10, 4))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		w_card.add_child(row)

		# World sky-gradient thumbnail preview
		var swatch := PanelContainer.new()
		swatch.custom_minimum_size = Vector2(72, 72)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var sw_sb := StyleBoxFlat.new()
		sw_sb.bg_color = w.sky_top_color
		sw_sb.border_color = Color.WHITE
		sw_sb.set_border_width_all(2)
		sw_sb.set_corner_radius_all(12)
		swatch.add_theme_stylebox_override("panel", sw_sb)

		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		grad.colors = PackedColorArray([w.sky_top_color, w.sky_mid_color, w.sky_horizon_color])
		var gtex := GradientTexture2D.new()
		gtex.gradient = grad
		gtex.width = 16
		gtex.height = 64
		gtex.fill = GradientTexture2D.FILL_LINEAR
		gtex.fill_from = Vector2(0.5, 0.0)
		gtex.fill_to = Vector2(0.5, 1.0)
		var sw_tex := TextureRect.new()
		sw_tex.texture = gtex
		sw_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sw_tex.stretch_mode = TextureRect.STRETCH_SCALE
		sw_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
		swatch.add_child(sw_tex)
		_decorate_world_thumbnail(swatch, w.world_id)
		row.add_child(swatch)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.add_theme_constant_override("separation", 2)

		var w_name := Label.new()
		w_name.text = "%s  •  Best: %d" % [w.display_name, w_best]
		w_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w_name.add_theme_font_override("font", UiThemeBuilder.get_display_font())
		w_name.add_theme_font_size_override("font_size", 20)
		w_name.add_theme_color_override("font_color", Color(0.10, 0.22, 0.34))
		info.add_child(w_name)

		var status_txt := "Unlocked  •  Weather: %s" % weather_name if unlocked else "%s  •  Weather: %s" % [w.unlock_description, weather_name]
		var w_status := _make_modal_label(status_txt, 15, Color(0.12, 0.56, 0.28) if unlocked else Color(0.72, 0.38, 0.10))
		info.add_child(w_status)

		var w_desc_lbl := _make_modal_label(w_desc, 14, Color(0.26, 0.34, 0.42))
		info.add_child(w_desc_lbl)
		row.add_child(info)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(128, 54)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.focus_mode = Control.FOCUS_NONE
		if is_cur:
			btn.text = "ACTIVE"
			btn.disabled = true
			UiThemeBuilder.style_button(btn, Color(0.16, 0.76, 0.36), Color(0.08, 0.50, 0.20), 19, 16, 10, 8)
			btn.add_theme_stylebox_override("disabled", UiThemeBuilder.make_pill_style(Color(0.16, 0.74, 0.36), Color(0.08, 0.50, 0.20), 16, 2, 10, 8, 3))
		elif unlocked:
			btn.text = "TRAVEL"
			UiThemeBuilder.style_button(btn, Color(0.20, 0.64, 0.92), Color(0.08, 0.40, 0.68), 19, 16, 10, 8)
			UiThemeBuilder.attach_juicy_button(btn)
			var target_wid := w.world_id
			btn.pressed.connect(func() -> void:
				AudioManager.play_button()
				EnvironmentManager.select_world(target_wid)
				_refresh_all_ui()
			)
		else:
			btn.text = "LOCKED"
			btn.disabled = true
			UiThemeBuilder.style_button(btn, Color(0.55, 0.60, 0.66), Color(0.35, 0.40, 0.46), 19, 16, 10, 8)
		row.add_child(btn)
		list.add_child(w_card)


func _decorate_world_thumbnail(swatch: Control, world_id: String) -> void:
	var art := Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	swatch.add_child(art)

	var make_poly := func(pts: Array, col: Color) -> Polygon2D:
		var p := Polygon2D.new()
		var arr := PackedVector2Array()
		arr.resize(pts.size())
		for i in range(pts.size()):
			arr[i] = pts[i]
		p.polygon = arr
		p.color = col
		return p

	match world_id:
		"emerald_valley":
			art.add_child(make_poly.call([Vector2(0, 72), Vector2(0, 48), Vector2(24, 38), Vector2(50, 46), Vector2(72, 36), Vector2(72, 72)], Color(0.18, 0.68, 0.28)))
			art.add_child(make_poly.call([Vector2(44, 48), Vector2(49, 26), Vector2(56, 26), Vector2(60, 48)], Color(0.76, 0.50, 0.24)))
			art.add_child(make_poly.call([Vector2(40, 22), Vector2(64, 32), Vector2(62, 35), Vector2(38, 25)], Color(0.98, 0.90, 0.68)))
			art.add_child(make_poly.call([Vector2(57, 16), Vector2(47, 40), Vector2(44, 38), Vector2(54, 14)], Color(0.98, 0.90, 0.68)))
		"tropical_paradise":
			art.add_child(make_poly.call([Vector2(0, 48), Vector2(72, 48), Vector2(72, 72), Vector2(0, 72)], Color(0.06, 0.56, 0.84)))
			art.add_child(make_poly.call([Vector2(28, 72), Vector2(42, 54), Vector2(64, 54), Vector2(72, 72)], Color(0.96, 0.82, 0.46)))
			art.add_child(make_poly.call([Vector2(48, 56), Vector2(52, 56), Vector2(46, 30), Vector2(42, 30)], Color(0.56, 0.34, 0.16)))
			art.add_child(make_poly.call([Vector2(44, 30), Vector2(24, 24), Vector2(36, 34), Vector2(58, 22), Vector2(64, 34)], Color(0.16, 0.76, 0.30)))
		"frozen_kingdom":
			art.add_child(make_poly.call([Vector2(0, 18), Vector2(34, 10), Vector2(72, 20), Vector2(72, 28), Vector2(34, 18), Vector2(0, 26)], Color(0.26, 0.96, 0.78, 0.68)))
			art.add_child(make_poly.call([Vector2(0, 72), Vector2(22, 32), Vector2(44, 72)], Color(0.76, 0.92, 1.0)))
			art.add_child(make_poly.call([Vector2(26, 72), Vector2(52, 26), Vector2(72, 72)], Color(0.92, 0.98, 1.0)))
		"neon_cyber_city":
			art.add_child(make_poly.call([Vector2(6, 72), Vector2(6, 30), Vector2(24, 30), Vector2(24, 72)], Color(0.08, 0.08, 0.24)))
			art.add_child(make_poly.call([Vector2(28, 72), Vector2(28, 18), Vector2(48, 18), Vector2(48, 72)], Color(0.10, 0.08, 0.28)))
			art.add_child(make_poly.call([Vector2(52, 72), Vector2(52, 36), Vector2(68, 36), Vector2(68, 72)], Color(0.08, 0.08, 0.24)))
			art.add_child(make_poly.call([Vector2(28, 18), Vector2(48, 18), Vector2(48, 22), Vector2(28, 22)], Color(0.18, 0.96, 1.0)))
			art.add_child(make_poly.call([Vector2(6, 30), Vector2(24, 30), Vector2(24, 34), Vector2(6, 34)], Color(1.0, 0.24, 0.78)))
			art.add_child(make_poly.call([Vector2(32, 30), Vector2(44, 30), Vector2(44, 36), Vector2(32, 36)], Color(0.18, 0.96, 1.0)))
		"sunset_kingdom":
			art.add_child(make_poly.call([Vector2(24, 36), Vector2(36, 24), Vector2(48, 36), Vector2(36, 48)], Color(1.0, 0.86, 0.36, 0.92)))
			art.add_child(make_poly.call([Vector2(0, 72), Vector2(0, 52), Vector2(22, 46), Vector2(50, 50), Vector2(72, 46), Vector2(72, 72)], Color(0.32, 0.12, 0.28)))
			art.add_child(make_poly.call([Vector2(28, 52), Vector2(28, 32), Vector2(36, 20), Vector2(44, 32), Vector2(44, 52)], Color(0.28, 0.10, 0.26)))
		"space_galaxy":
			art.add_child(make_poly.call([Vector2(10, 44), Vector2(36, 26), Vector2(62, 28), Vector2(36, 46)], Color(0.88, 0.76, 1.0, 0.65)))
			art.add_child(make_poly.call([Vector2(24, 36), Vector2(36, 24), Vector2(48, 36), Vector2(36, 48)], Color(0.48, 0.32, 0.90)))
			art.add_child(make_poly.call([Vector2(14, 16), Vector2(18, 16), Vector2(18, 20), Vector2(14, 20)], Color(1.0, 0.98, 0.86)))
			art.add_child(make_poly.call([Vector2(56, 54), Vector2(60, 54), Vector2(60, 58), Vector2(56, 58)], Color(0.48, 0.94, 1.0)))


func _build_settings_modal() -> void:
	var music_btn := Button.new()
	music_btn.custom_minimum_size = Vector2(0, 68)
	var m_on := SaveManager.is_music_enabled()
	music_btn.text = "MUSIC: ON" if m_on else "MUSIC: OFF"
	UiThemeBuilder.style_button(music_btn, Color(0.22, 0.72, 0.44) if m_on else Color(0.55, 0.6, 0.66), Color(0.1, 0.48, 0.26) if m_on else Color(0.35, 0.4, 0.46), 26, 20, 20, 12)
	music_btn.pressed.connect(func() -> void:
		AudioManager.toggle_music()
		AudioManager.play_button()
		_populate_modal("settings")
	)
	modal_body.add_child(music_btn)

	# Music Volume Slider
	var m_vol := SaveManager.get_music_volume()
	var m_vol_row := HBoxContainer.new()
	m_vol_row.add_theme_constant_override("separation", 12)
	var m_vol_lbl := _make_modal_label("Music Volume: %d%%" % int(round(m_vol * 100.0)), 20, Color(0.14, 0.24, 0.34))
	m_vol_lbl.custom_minimum_size = Vector2(210, 0)
	m_vol_row.add_child(m_vol_lbl)
	var m_slider := HSlider.new()
	m_slider.min_value = 0.0
	m_slider.max_value = 100.0
	m_slider.step = 5.0
	m_slider.value = round(m_vol * 100.0)
	m_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m_slider.custom_minimum_size = Vector2(180, 36)
	m_slider.value_changed.connect(func(v: float) -> void:
		m_vol_lbl.text = "Music Volume: %d%%" % int(round(v))
		AudioManager.set_music_volume(v / 100.0)
	)
	m_vol_row.add_child(m_slider)
	modal_body.add_child(m_vol_row)

	var sfx_btn := Button.new()
	sfx_btn.custom_minimum_size = Vector2(0, 68)
	var s_on := SaveManager.is_sfx_enabled()
	sfx_btn.text = "SFX: ON" if s_on else "SFX: OFF"
	UiThemeBuilder.style_button(sfx_btn, Color(0.22, 0.72, 0.44) if s_on else Color(0.55, 0.6, 0.66), Color(0.1, 0.48, 0.26) if s_on else Color(0.35, 0.4, 0.46), 26, 20, 20, 12)
	sfx_btn.pressed.connect(func() -> void:
		AudioManager.toggle_sfx()
		_populate_modal("settings")
	)
	modal_body.add_child(sfx_btn)

	# SFX Volume Slider
	var s_vol := SaveManager.get_sfx_volume()
	var s_vol_row := HBoxContainer.new()
	s_vol_row.add_theme_constant_override("separation", 12)
	var s_vol_lbl := _make_modal_label("SFX Volume: %d%%" % int(round(s_vol * 100.0)), 20, Color(0.14, 0.24, 0.34))
	s_vol_lbl.custom_minimum_size = Vector2(210, 0)
	s_vol_row.add_child(s_vol_lbl)
	var s_slider := HSlider.new()
	s_slider.min_value = 0.0
	s_slider.max_value = 100.0
	s_slider.step = 5.0
	s_slider.value = round(s_vol * 100.0)
	s_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s_slider.custom_minimum_size = Vector2(180, 36)
	s_slider.value_changed.connect(func(v: float) -> void:
		s_vol_lbl.text = "SFX Volume: %d%%" % int(round(v))
		AudioManager.set_sfx_volume(v / 100.0)
	)
	s_slider.drag_ended.connect(func(_changed: bool) -> void:
		AudioManager.play_button()
	)
	s_vol_row.add_child(s_slider)
	modal_body.add_child(s_vol_row)

	if EnvironmentManager != null:
		var weather_btn := Button.new()
		weather_btn.custom_minimum_size = Vector2(0, 68)
		weather_btn.text = "SKY WEATHER: %s" % EnvironmentManager.get_weather_name().to_upper()
		UiThemeBuilder.style_button(weather_btn, Color(0.20, 0.60, 0.90), Color(0.08, 0.36, 0.62), 24, 20, 20, 12)
		weather_btn.pressed.connect(func() -> void:
			AudioManager.play_button()
			EnvironmentManager.cycle_weather()
			_populate_modal("settings")
		)
		modal_body.add_child(weather_btn)


func _on_play_pressed() -> void:
	AudioManager.play_button()
	GameManager.start_run(SaveManager.get_selected_mode_id())
