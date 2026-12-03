class_name DailyRewardsModal
extends RefCounted
## Switchable 2-Tab Daily Bonus (7-Day Streak + Day 7 Grand Reward)
## & Lucky Spin Wheel modal matching the Skyward: Feather Quest cartoon UI.

const LuckySpinWheelScript := preload("res://scripts/ui/lucky_spin_wheel.gd")
const COIN_ICON := "res://assets/icons/coin_icon.png"
const GEM_ICON := "res://assets/icons/gem_icon.png"
const GIFT_ICON := "res://assets/icons/gift_icon.png"

static var active_tab: String = "bonus"
static var is_spinning: bool = false
static var _celebration_title: String = ""
static var _celebration_detail: String = ""
static var _last_wheel_angle: float = 0.0


static func reset_session_state() -> void:
	is_spinning = false
	_celebration_title = ""
	_celebration_detail = ""


static func build_into(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_reward_celebration: Callable
) -> void:
	# 1. Top 2-Tab Bar: DAILY BONUS | LUCKY SPIN
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER

	var bonus_ready := SaveManager.can_claim_daily_bonus()
	var free_spin_ready := SaveManager.can_free_spin()

	var bonus_tab_btn := Button.new()
	bonus_tab_btn.text = "DAILY BONUS !" if bonus_ready else "DAILY BONUS"
	bonus_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bonus_tab_btn.custom_minimum_size = Vector2(0, 62)
	if active_tab == "bonus":
		UiThemeBuilder.style_button(bonus_tab_btn, Color(0.95, 0.56, 0.14), Color(0.66, 0.30, 0.04), 24, 18, 10, 8)
	else:
		UiThemeBuilder.style_button(bonus_tab_btn, Color(0.36, 0.48, 0.60), Color(0.20, 0.30, 0.40), 22, 18, 10, 8)
	bonus_tab_btn.pressed.connect(func() -> void:
		if is_spinning:
			return
		AudioManager.play_button()
		active_tab = "bonus"
		_celebration_title = ""
		_celebration_detail = ""
		_rebuild(container, viewport_size, on_reward_celebration)
	)
	tab_row.add_child(bonus_tab_btn)

	var spin_tab_btn := Button.new()
	spin_tab_btn.text = "LUCKY SPIN (FREE!)" if free_spin_ready else "LUCKY SPIN"
	spin_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin_tab_btn.custom_minimum_size = Vector2(0, 62)
	if active_tab == "spin":
		UiThemeBuilder.style_button(spin_tab_btn, Color(0.62, 0.32, 0.90), Color(0.38, 0.14, 0.62), 24, 18, 10, 8)
	else:
		UiThemeBuilder.style_button(spin_tab_btn, Color(0.36, 0.48, 0.60), Color(0.20, 0.30, 0.40), 22, 18, 10, 8)
	spin_tab_btn.pressed.connect(func() -> void:
		if is_spinning:
			return
		AudioManager.play_button()
		active_tab = "spin"
		_celebration_title = ""
		_celebration_detail = ""
		_rebuild(container, viewport_size, on_reward_celebration)
	)
	tab_row.add_child(spin_tab_btn)
	container.add_child(tab_row)

	# 2. Live Currency + Active 2x Coin Boost Strip
	var cur_row := HBoxContainer.new()
	cur_row.add_theme_constant_override("separation", 10)
	cur_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cur_row.add_child(_make_currency_pill(COIN_ICON, str(SaveManager.get_coins()), Color(1.0, 0.92, 0.35)))
	cur_row.add_child(_make_currency_pill(GEM_ICON, str(SaveManager.get_gems()), Color(0.56, 0.96, 1.0)))
	var boost_runs := SaveManager.get_coin_boost_runs()
	if boost_runs > 0:
		cur_row.add_child(_make_currency_pill("", "2x COINS (%d)" % boost_runs, Color(0.46, 1.0, 0.56)))
	container.add_child(cur_row)

	# 3. Celebratory Prize Banner (when a reward was just claimed/won)
	if not _celebration_title.is_empty():
		var celeb := PanelContainer.new()
		celeb.add_theme_stylebox_override(
			"panel",
			UiThemeBuilder.make_pill_style(Color(0.14, 0.74, 0.34, 0.98), Color(1.0, 0.88, 0.28), 18, 3, 14, 10, 6)
		)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		var ct := Label.new()
		ct.text = _celebration_title
		ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiThemeBuilder.style_label_outlined(ct, 26, true, Color(1.0, 0.96, 0.55), Color(0.06, 0.28, 0.10, 0.95), 4)
		cv.add_child(ct)
		if not _celebration_detail.is_empty():
			var cd := Label.new()
			cd.text = _celebration_detail
			cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			UiThemeBuilder.style_label_outlined(cd, 20, false, Color.WHITE, Color(0.05, 0.24, 0.10, 0.90), 3)
			cv.add_child(cd)
		celeb.add_child(cv)
		container.add_child(celeb)

	# 4. Tab Body
	if active_tab == "bonus":
		_build_daily_bonus_tab(container, viewport_size, on_reward_celebration)
	else:
		_build_lucky_spin_tab(container, viewport_size, on_reward_celebration)


static func _rebuild(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_reward_celebration: Callable
) -> void:
	for child in container.get_children():
		child.queue_free()
	build_into(container, viewport_size, on_reward_celebration)


static func _build_daily_bonus_tab(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_reward_celebration: Callable
) -> void:
	var can_claim := SaveManager.can_claim_daily_bonus()
	var claimed_count := SaveManager.get_daily_bonus_claimed_count()
	var current_idx := SaveManager.get_current_daily_bonus_index()

	# Scrollable Days 1-6 + Day 7 Grand Card so both portrait & landscape fit comfortably
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	scroll.add_child(inner)
	container.add_child(scroll)

	# 3x2 Grid for Days 1-6
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	inner.add_child(grid)

	for i in range(6):
		var reward: Dictionary = SaveManager.DAILY_BONUS_REWARDS[i]
		var is_claimed := i < claimed_count
		var is_today := can_claim and (i == current_idx)
		grid.add_child(_build_day_card(reward, is_claimed, is_today))

	# Highlighted Full-Width Day 7 Grand Reward Card
	var day7: Dictionary = SaveManager.DAILY_BONUS_REWARDS[6]
	var day7_claimed := claimed_count >= 7
	var day7_today := can_claim and (current_idx == 6)
	inner.add_child(_build_day7_card(day7, day7_claimed, day7_today))

	# Bottom Claim Button
	var claim_btn := Button.new()
	claim_btn.custom_minimum_size = Vector2(0, 76)
	if can_claim:
		claim_btn.text = "CLAIM DAY %d REWARD!" % (current_idx + 1)
		UiThemeBuilder.style_button(claim_btn, Color(0.16, 0.80, 0.36), Color(0.07, 0.50, 0.20), 28, 22, 18, 12)
		claim_btn.pressed.connect(func() -> void:
			var res := SaveManager.claim_daily_bonus()
			if res.get("ok", false):
				AudioManager.play_new_best()
				var day_num := int(res["day"])
				var c_amt := int(res["coins"])
				var g_amt := int(res["gems"])
				_celebration_title = "DAY %d BONUS CLAIMED!" % day_num
				if bool(res.get("had_mystery_box", false)):
					_celebration_detail = "Mystery Box Opened! Total: +%d Coins, +%d Gems!" % [c_amt, g_amt]
				elif c_amt > 0 and g_amt > 0:
					_celebration_detail = "+%d Coins  &  +%d Gems!" % [c_amt, g_amt]
				elif c_amt > 0:
					_celebration_detail = "+%d Coins added to your balance!" % c_amt
				else:
					_celebration_detail = "+%d Gems added to your balance!" % g_amt
				if on_reward_celebration.is_valid():
					on_reward_celebration.call()
				_rebuild(container, viewport_size, on_reward_celebration)
		)
	else:
		claim_btn.text = "CLAIMED TODAY  •  COME BACK TOMORROW"
		claim_btn.disabled = true
		UiThemeBuilder.style_button(claim_btn, Color(0.50, 0.56, 0.62), Color(0.32, 0.38, 0.44), 22, 22, 16, 12)
	container.add_child(claim_btn)


static func _build_day_card(reward: Dictionary, is_claimed: bool, is_today: bool) -> PanelContainer:
	var bg := Color(0.56, 0.86, 0.98, 0.96)
	var border := Color(0.18, 0.56, 0.82)
	if is_claimed:
		bg = Color(0.76, 0.90, 0.80, 0.92)
		border = Color(0.24, 0.68, 0.38)
	elif is_today:
		bg = Color(1.0, 0.92, 0.62, 0.99)
		border = Color(0.96, 0.56, 0.08)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 148)
	card.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(bg, border, 18, 4 if is_today else 3, 10, 10, 5 if is_today else 3))

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var day_lbl := Label.new()
	day_lbl.text = "DAY %d" % int(reward["day"])
	day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeBuilder.style_label_outlined(day_lbl, 22, true, Color.WHITE, Color(0.12, 0.32, 0.52, 0.95) if not is_today else Color(0.56, 0.24, 0.02, 0.95), 4)
	vb.add_child(day_lbl)

	var icon_path := str(reward.get("icon", COIN_ICON))
	if ResourceLoader.exists(icon_path):
		var icon_center := CenterContainer.new()
		var tr := TextureRect.new()
		tr.texture = load(icon_path)
		tr.custom_minimum_size = Vector2(48, 48)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_center.add_child(tr)
		vb.add_child(icon_center)

	var val_lbl := Label.new()
	val_lbl.text = "CLAIMED ✓" if is_claimed else str(reward["label"])
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var val_col := Color(0.10, 0.52, 0.24) if is_claimed else Color(0.14, 0.24, 0.36)
	val_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
	val_lbl.add_theme_font_size_override("font_size", 20)
	val_lbl.add_theme_color_override("font_color", val_col)
	vb.add_child(val_lbl)

	return card


static func _build_day7_card(reward: Dictionary, is_claimed: bool, is_today: bool) -> PanelContainer:
	var bg := Color(0.98, 0.72, 0.20, 0.98) if not is_claimed else Color(0.76, 0.90, 0.80, 0.94)
	var border := Color(0.86, 0.36, 0.06) if not is_claimed else Color(0.24, 0.68, 0.38)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 126)
	card.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(bg, border, 22, 4 if is_today else 3, 16, 12, 8))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(hb)

	if ResourceLoader.exists(GIFT_ICON):
		var tr := TextureRect.new()
		tr.texture = load(GIFT_ICON)
		tr.custom_minimum_size = Vector2(72, 72)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(tr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)

	var title := Label.new()
	title.text = "DAY 7 GRAND REWARD!" if not is_claimed else "DAY 7 GRAND REWARD — CLAIMED ✓"
	UiThemeBuilder.style_label_outlined(title, 26, true, Color.WHITE, Color(0.54, 0.20, 0.02, 0.96), 4)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = str(reward["label"])
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeBuilder.style_label_outlined(sub, 21, false, Color(1.0, 0.98, 0.88), Color(0.42, 0.16, 0.02, 0.90), 3)
	vb.add_child(sub)

	return card


static func _build_lucky_spin_tab(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_reward_celebration: Callable
) -> void:
	# Responsive wheel sizing for portrait (720x1280) vs widescreen (1280x720 / 820x720)
	var is_short_screen := viewport_size.y < 860.0
	var wheel_dim := 264.0 if is_short_screen else 360.0

	var wheel_center := CenterContainer.new()
	wheel_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var wheel := LuckySpinWheelScript.new()
	wheel.custom_minimum_size = Vector2(wheel_dim, wheel_dim)
	wheel.set_wheel_angle(_last_wheel_angle)
	wheel_center.add_child(wheel)
	container.add_child(wheel_center)

	var can_free := SaveManager.can_free_spin()
	var can_paid := SaveManager.can_paid_spin()
	var paid_cost := SaveManager.get_paid_spin_cost()

	var spin_btn := Button.new()
	spin_btn.custom_minimum_size = Vector2(0, 76)
	if can_free:
		spin_btn.text = "FREE DAILY SPIN!"
		UiThemeBuilder.style_button(spin_btn, Color(0.16, 0.80, 0.36), Color(0.07, 0.50, 0.20), 30, 22, 18, 12)
	elif can_paid:
		spin_btn.text = "SPIN AGAIN  (%d COINS)" % paid_cost
		UiThemeBuilder.style_button(spin_btn, Color(0.96, 0.58, 0.14), Color(0.68, 0.32, 0.04), 28, 22, 18, 12)
	else:
		spin_btn.text = "NEED %d COINS TO SPIN" % paid_cost
		spin_btn.disabled = true
		UiThemeBuilder.style_button(spin_btn, Color(0.50, 0.56, 0.62), Color(0.32, 0.38, 0.44), 24, 22, 16, 12)
	container.add_child(spin_btn)

	wheel.slice_tick.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_sfx("button", 0.02, -8.5, 1.38)
	)

	wheel.spin_finished.connect(func(landed_idx: int) -> void:
		is_spinning = false
		_last_wheel_angle = wheel.get_wheel_angle()
		var prize := SaveManager.grant_wheel_prize(landed_idx)
		if AudioManager != null:
			AudioManager.play_new_best()
		_celebration_title = "YOU WON: %s" % str(prize.get("title", "PRIZE!"))
		_celebration_detail = str(prize.get("detail", ""))
		if on_reward_celebration.is_valid():
			on_reward_celebration.call()
		_rebuild(container, viewport_size, on_reward_celebration)
	)

	spin_btn.pressed.connect(func() -> void:
		if is_spinning or wheel.is_spinning():
			return
		var use_free := SaveManager.can_free_spin()
		if not SaveManager.consume_spin_cost(use_free):
			return
		is_spinning = true
		_celebration_title = ""
		_celebration_detail = ""
		spin_btn.disabled = true
		spin_btn.text = "SPINNING..."
		if AudioManager != null:
			AudioManager.play_button()
		var target_idx := SaveManager.roll_wheel_slice_index()
		wheel.spin_to_slice(target_idx)
	)


static func _make_currency_pill(icon_path: String, value_str: String, text_color: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.08, 0.22, 0.34, 0.88), Color(0.95, 0.98, 1.0, 0.55), 16, 2, 12, 6, 3)
	)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var icon := TextureRect.new()
		icon.texture = load(icon_path)
		icon.custom_minimum_size = Vector2(26, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hbox.add_child(icon)
	var lbl := Label.new()
	lbl.text = value_str
	UiThemeBuilder.style_label_outlined(lbl, 22, true, text_color, Color(0.06, 0.14, 0.22, 0.95), 3)
	hbox.add_child(lbl)
	pill.add_child(hbox)
	return pill
