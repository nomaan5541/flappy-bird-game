class_name MissionsModal
extends RefCounted
## Modular Daily Missions (with 5-Chest Milestone Bar), Weekly Missions,
## and Permanent Achievements modal matching the Skyward: Feather Quest cartoon UI.

const COIN_ICON := "res://assets/icons/coin_icon.png"
const GEM_ICON := "res://assets/icons/gem_icon.png"
const GIFT_ICON := "res://assets/icons/gift_icon.png"
const TROPHY_ICON := "res://assets/icons/trophy_icon.png"

static var active_tab: String = "daily"
static var _last_toast_text: String = ""


static func build_into(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_go_action: Callable,
	on_reward_claimed: Callable
) -> void:
	SaveManager.ensure_daily_weekly_fresh(false)

	# 1. Tab Switcher Bar: DAILY | WEEKLY | ACHIEVEMENTS
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER

	var d_count := SaveManager.get_claimable_daily_tab_count()
	var w_count := SaveManager.get_claimable_weekly_tab_count()
	var a_count := SaveManager.get_claimable_achievements_tab_count()

	var tabs := [
		{"id": "daily", "label": "DAILY (%d)" % d_count if d_count > 0 else "DAILY"},
		{"id": "weekly", "label": "WEEKLY (%d)" % w_count if w_count > 0 else "WEEKLY"},
		{"id": "achievements", "label": "BADGES (%d)" % a_count if a_count > 0 else "ACHIEVEMENTS"},
	]
	for t in tabs:
		var tid := str(t["id"])
		var is_sel := (active_tab == tid)
		var btn := Button.new()
		btn.text = str(t["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 62)
		if is_sel:
			UiThemeBuilder.style_button(btn, Color(0.18, 0.66, 0.94), Color(0.08, 0.40, 0.66), 23, 18, 10, 8)
		else:
			UiThemeBuilder.style_button(btn, Color(0.36, 0.48, 0.60), Color(0.20, 0.30, 0.40), 21, 18, 10, 8)
		btn.pressed.connect(func() -> void:
			AudioManager.play_button()
			active_tab = tid
			_last_toast_text = ""
			_rebuild(container, viewport_size, on_go_action, on_reward_claimed)
		)
		tab_row.add_child(btn)
	container.add_child(tab_row)

	# 2. Optional Reward Toast Banner
	if not _last_toast_text.is_empty():
		var toast := PanelContainer.new()
		toast.add_theme_stylebox_override(
			"panel",
			UiThemeBuilder.make_pill_style(Color(0.14, 0.72, 0.34, 0.96), Color(0.06, 0.44, 0.18), 16, 2, 14, 8, 4)
		)
		var toast_lbl := Label.new()
		toast_lbl.text = _last_toast_text
		toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeBuilder.style_label_outlined(toast_lbl, 22, true, Color(1.0, 0.98, 0.84), Color(0.05, 0.28, 0.10, 0.92), 3)
		toast.add_child(toast_lbl)
		container.add_child(toast)

	# 3. Tab Content
	match active_tab:
		"daily":
			_build_daily_tab(container, viewport_size, on_go_action, on_reward_claimed)
		"weekly":
			_build_weekly_tab(container, viewport_size, on_go_action, on_reward_claimed)
		"achievements":
			_build_achievements_tab(container, viewport_size, on_reward_claimed)


static func _rebuild(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_go_action: Callable,
	on_reward_claimed: Callable
) -> void:
	for child in container.get_children():
		child.queue_free()
	build_into(container, viewport_size, on_go_action, on_reward_claimed)


static func _build_daily_tab(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_go_action: Callable,
	on_reward_claimed: Callable
) -> void:
	# Top Milestone Chest Bar (20 / 40 / 60 / 80 / 100 PTS)
	var qp := SaveManager.get_daily_quest_points()
	var chest_panel := PanelContainer.new()
	chest_panel.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.16, 0.26, 0.42, 0.95), Color(0.88, 0.66, 0.22), 20, 3, 14, 12, 6)
	)
	var chest_vbox := VBoxContainer.new()
	chest_vbox.add_theme_constant_override("separation", 8)
	chest_panel.add_child(chest_vbox)

	var top_info := HBoxContainer.new()
	top_info.add_theme_constant_override("separation", 10)
	var pts_lbl := Label.new()
	pts_lbl.text = "DAILY CHESTS: %d / 100 PTS" % qp
	pts_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeBuilder.style_label_outlined(pts_lbl, 22, true, Color(1.0, 0.92, 0.42), Color(0.10, 0.14, 0.22, 0.95), 3)
	top_info.add_child(pts_lbl)

	var date_lbl := Label.new()
	date_lbl.text = "Rotates Daily"
	UiThemeBuilder.style_label_outlined(date_lbl, 18, false, Color(0.84, 0.94, 1.0), Color(0.06, 0.14, 0.24, 0.9), 2)
	top_info.add_child(date_lbl)
	chest_vbox.add_child(top_info)

	# Progress bar 0..100
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 18)
	bar.max_value = 100.0
	bar.value = float(qp)
	bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.08, 0.14, 0.24, 0.9)
	bar_bg.set_corner_radius_all(8)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.98, 0.72, 0.16, 1.0)
	bar_fill.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background", bar_bg)
	bar.add_theme_stylebox_override("fill", bar_fill)
	chest_vbox.add_child(bar)

	# 5 Clickable Milestone Chests
	var chests_row := HBoxContainer.new()
	chests_row.add_theme_constant_override("separation", 8)
	for c in SaveManager.DAILY_MILESTONE_CHESTS:
		var pts_req: int = int(c["points"])
		var is_grand: bool = bool(c.get("is_grand", false))
		var claimed := SaveManager.is_daily_chest_claimed(pts_req)
		var ready := SaveManager.can_claim_daily_chest(pts_req)

		var cbtn := Button.new()
		cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtn.custom_minimum_size = Vector2(0, 74)
		if ResourceLoader.exists(GIFT_ICON):
			cbtn.icon = load(GIFT_ICON)
			cbtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cbtn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			cbtn.expand_icon = true

		if claimed:
			cbtn.text = "DONE"
			cbtn.disabled = true
			UiThemeBuilder.style_button(cbtn, Color(0.32, 0.44, 0.36), Color(0.18, 0.28, 0.22), 16, 14, 4, 6)
		elif ready:
			cbtn.text = "OPEN!" if not is_grand else "150+!"
			UiThemeBuilder.style_button(cbtn, Color(0.18, 0.80, 0.36) if not is_grand else Color(0.98, 0.64, 0.10), Color(0.08, 0.50, 0.20) if not is_grand else Color(0.68, 0.34, 0.02), 18, 14, 4, 6)
			cbtn.pressed.connect(func() -> void:
				var res := SaveManager.claim_daily_chest(pts_req)
				if res.get("ok", false):
					AudioManager.play_new_best()
					var prefix := "ALL MISSIONS GRAND CHEST! " if bool(res.get("is_grand", false)) else "CHEST OPENED! "
					_last_toast_text = "%s+%d Coins, +%d Gems, +%d XP!" % [prefix, int(res["coins"]), int(res["gems"]), int(res["xp"])]
					if on_reward_claimed.is_valid():
						on_reward_claimed.call()
					_rebuild(container, viewport_size, on_go_action, on_reward_claimed)
			)
		else:
			cbtn.text = "%d PTS" % pts_req if not is_grand else "100★"
			cbtn.disabled = true
			var bg := Color(0.24, 0.38, 0.56) if not is_grand else Color(0.56, 0.38, 0.14)
			var bd := Color(0.14, 0.24, 0.38) if not is_grand else Color(0.38, 0.22, 0.04)
			UiThemeBuilder.style_button(cbtn, bg, bd, 16, 14, 4, 6)
		chests_row.add_child(cbtn)
	chest_vbox.add_child(chests_row)
	container.add_child(chest_panel)

	# Scrollable Daily Mission List
	var list_vbox := _make_scroll_list(container)
	for m in SaveManager.get_active_daily_missions():
		var mid := str(m["id"])
		var target := int(m["target"])
		var prog := mini(SaveManager.get_daily_mission_progress(m), target)
		var claimed := SaveManager.is_daily_mission_claimed(mid)
		var can_claim := SaveManager.can_claim_daily_mission(m)

		var claim_cb := func() -> void:
			var res := SaveManager.claim_daily_mission(mid)
			if res.get("ok", false):
				AudioManager.play_new_best()
				_last_toast_text = "CLAIMED! +%d Coins, +%d Gems, +%d PTS!" % [int(res["coins"]), int(res["gems"]), int(res["points"])]
				if on_reward_claimed.is_valid():
					on_reward_claimed.call()
				_rebuild(container, viewport_size, on_go_action, on_reward_claimed)

		var card := _build_mission_card(
			str(m["title"]),
			"",
			str(m.get("icon", GIFT_ICON)),
			prog,
			target,
			int(m.get("reward_coins", 30)),
			int(m.get("reward_gems", 0)),
			int(m.get("reward_xp", 25)),
			int(m.get("points", 20)),
			claimed,
			can_claim,
			str(m.get("go_action", "play")),
			false,
			claim_cb,
			on_go_action
		)
		list_vbox.add_child(card)


static func _build_weekly_tab(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_go_action: Callable,
	on_reward_claimed: Callable
) -> void:
	var header := PanelContainer.new()
	header.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.32, 0.22, 0.56, 0.94), Color(0.68, 0.52, 0.96), 18, 2, 14, 10, 4)
	)
	var h_lbl := Label.new()
	h_lbl.text = "WEEKLY CHALLENGES  •  Big Coin & Gem Payouts!"
	h_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeBuilder.style_label_outlined(h_lbl, 22, true, Color(1.0, 0.96, 0.80), Color(0.14, 0.08, 0.28, 0.92), 3)
	header.add_child(h_lbl)
	container.add_child(header)

	var list_vbox := _make_scroll_list(container)
	for m in SaveManager.get_weekly_missions():
		var mid := str(m["id"])
		var target := int(m["target"])
		var prog := mini(SaveManager.get_weekly_mission_progress(m), target)
		var claimed := SaveManager.is_weekly_mission_claimed(mid)
		var can_claim := SaveManager.can_claim_weekly_mission(m)

		var claim_cb := func() -> void:
			var res := SaveManager.claim_weekly_mission(mid)
			if res.get("ok", false):
				AudioManager.play_new_best()
				_last_toast_text = "WEEKLY CLAIMED! +%d Coins, +%d Gems!" % [int(res["coins"]), int(res["gems"])]
				if on_reward_claimed.is_valid():
					on_reward_claimed.call()
				_rebuild(container, viewport_size, on_go_action, on_reward_claimed)

		var card := _build_mission_card(
			str(m["title"]),
			"",
			str(m.get("icon", TROPHY_ICON)),
			prog,
			target,
			int(m.get("reward_coins", 200)),
			int(m.get("reward_gems", 5)),
			int(m.get("reward_xp", 80)),
			0,
			claimed,
			can_claim,
			str(m.get("go_action", "play")),
			false,
			claim_cb,
			on_go_action
		)
		list_vbox.add_child(card)


static func _build_achievements_tab(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_reward_claimed: Callable
) -> void:
	var unlocked := SaveManager.get_unlocked_achievement_count()
	var total := SaveManager.ACHIEVEMENTS.size()
	var header := PanelContainer.new()
	header.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.12, 0.44, 0.34, 0.94), Color(0.58, 0.92, 0.70), 18, 2, 14, 10, 4)
	)
	var h_lbl := Label.new()
	h_lbl.text = "LIFETIME ACHIEVEMENTS  •  %d / %d UNLOCKED" % [unlocked, total]
	h_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeBuilder.style_label_outlined(h_lbl, 22, true, Color(1.0, 0.96, 0.78), Color(0.04, 0.22, 0.14, 0.92), 3)
	header.add_child(h_lbl)
	container.add_child(header)

	var list_vbox := _make_scroll_list(container)
	for a in SaveManager.get_achievements():
		var aid := str(a["id"])
		var target := int(a["target"])
		var prog := mini(SaveManager.get_achievement_progress(a), target)
		var is_unlocked := SaveManager.is_achievement_unlocked(a)
		var claimed := SaveManager.is_achievement_claimed(aid)
		var can_claim := SaveManager.can_claim_achievement(a)
		var is_secret_hidden := bool(a.get("secret", false)) and not is_unlocked

		var title_str := "Secret Achievement" if is_secret_hidden else str(a["title"])
		var desc_str := "??? — Discover this hidden milestone!" if is_secret_hidden else str(a.get("desc", ""))

		var claim_cb := func() -> void:
			var res := SaveManager.claim_achievement(aid)
			if res.get("ok", false):
				AudioManager.play_new_best()
				_last_toast_text = "ACHIEVEMENT UNLOCKED! +%d Coins, +%d Gems!" % [int(res["coins"]), int(res["gems"])]
				if on_reward_claimed.is_valid():
					on_reward_claimed.call()
				_rebuild(container, viewport_size, Callable(), on_reward_claimed)

		var card := _build_mission_card(
			title_str,
			desc_str,
			str(a.get("icon", TROPHY_ICON)),
			0 if is_secret_hidden else prog,
			1 if is_secret_hidden else target,
			int(a.get("reward_coins", 50)),
			int(a.get("reward_gems", 5)),
			int(a.get("reward_xp", 40)),
			0,
			claimed,
			can_claim,
			"",
			is_secret_hidden,
			claim_cb,
			Callable()
		)
		list_vbox.add_child(card)


static func _make_scroll_list(container: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 2)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 6)
	scroll.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)
	container.add_child(scroll)
	return vbox


static func _build_mission_card(
	title_str: String,
	desc_str: String,
	icon_path: String,
	prog: int,
	target: int,
	reward_coins: int,
	reward_gems: int,
	reward_xp: int,
	quest_pts: int,
	claimed: bool,
	can_claim: bool,
	go_action: String,
	is_secret_hidden: bool,
	on_claim: Callable,
	on_go_action: Callable
) -> PanelContainer:
	var bg_col := Color(0.96, 0.93, 0.85, 0.98)
	var border_col := Color(0.82, 0.68, 0.42)
	if claimed:
		bg_col = Color(0.84, 0.87, 0.85, 0.88)
		border_col = Color(0.56, 0.64, 0.58)
	elif can_claim:
		bg_col = Color(0.94, 1.0, 0.92, 0.99)
		border_col = Color(0.20, 0.78, 0.36)
	elif is_secret_hidden:
		bg_col = Color(0.24, 0.22, 0.36, 0.96)
		border_col = Color(0.56, 0.44, 0.82)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(bg_col, border_col, 20, 3, 14, 12, 4))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(hbox)

	# Left Icon + optional Quest Points pill
	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 4)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER

	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(58, 58)
	var icon_bg := Color(0.96, 0.62, 0.16) if not is_secret_hidden else Color(0.46, 0.30, 0.76)
	if claimed:
		icon_bg = Color(0.54, 0.64, 0.58)
	icon_box.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(icon_bg, icon_bg.darkened(0.3), 16, 2, 8, 8, 2))
	if ResourceLoader.exists(icon_path):
		var tr := TextureRect.new()
		tr.texture = load(icon_path)
		tr.custom_minimum_size = Vector2(36, 36)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_box.add_child(tr)
	left_col.add_child(icon_box)

	if quest_pts > 0:
		var qp_lbl := Label.new()
		qp_lbl.text = "+%d PTS" % quest_pts
		qp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiThemeBuilder.style_label_outlined(qp_lbl, 15, true, Color(0.98, 0.72, 0.14), Color(0.24, 0.14, 0.02, 0.95), 3)
		left_col.add_child(qp_lbl)
	hbox.add_child(left_col)

	# Middle: Title, optional Desc, Progress Bar, Reward Badges
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 6)

	var t_lbl := Label.new()
	t_lbl.text = title_str
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
	t_lbl.add_theme_font_size_override("font_size", 24)
	t_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 1.0) if is_secret_hidden else Color(0.14, 0.22, 0.32))
	mid.add_child(t_lbl)

	if not desc_str.is_empty():
		var d_lbl := Label.new()
		d_lbl.text = desc_str
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
		d_lbl.add_theme_font_size_override("font_size", 18)
		d_lbl.add_theme_color_override("font_color", Color(0.80, 0.76, 0.92) if is_secret_hidden else Color(0.32, 0.38, 0.46))
		mid.add_child(d_lbl)

	# Progress Bar + counter
	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 10)
	var pbar := ProgressBar.new()
	pbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pbar.custom_minimum_size = Vector2(120, 20)
	pbar.max_value = float(maxi(1, target))
	pbar.value = float(prog)
	pbar.show_percentage = false
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0.76, 0.72, 0.64, 0.9) if not is_secret_hidden else Color(0.14, 0.12, 0.24, 0.9)
	pbg.set_corner_radius_all(8)
	var pfill := StyleBoxFlat.new()
	pfill.bg_color = Color(0.20, 0.78, 0.36) if (can_claim or claimed) else Color(0.92, 0.48, 0.16)
	pfill.set_corner_radius_all(8)
	pbar.add_theme_stylebox_override("background", pbg)
	pbar.add_theme_stylebox_override("fill", pfill)
	prog_row.add_child(pbar)

	var p_lbl := Label.new()
	p_lbl.text = "???" if is_secret_hidden else "%d/%d" % [prog, target]
	p_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
	p_lbl.add_theme_font_size_override("font_size", 20)
	p_lbl.add_theme_color_override("font_color", Color(0.90, 0.86, 1.0) if is_secret_hidden else Color(0.22, 0.28, 0.36))
	prog_row.add_child(p_lbl)
	mid.add_child(prog_row)

	# Reward Chips
	var rew_row := HBoxContainer.new()
	rew_row.add_theme_constant_override("separation", 10)
	if reward_coins > 0:
		rew_row.add_child(_make_reward_chip(COIN_ICON, "+%d" % reward_coins, Color(0.98, 0.88, 0.30)))
	if reward_gems > 0:
		rew_row.add_child(_make_reward_chip(GEM_ICON, "+%d" % reward_gems, Color(0.56, 0.96, 1.0)))
	if reward_xp > 0:
		rew_row.add_child(_make_reward_chip("", "+%d XP" % reward_xp, Color(0.68, 1.0, 0.66)))
	mid.add_child(rew_row)
	hbox.add_child(mid)

	# Right Action Button (CLAIM / GO / CLAIMED / LOCKED)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(138, 66)
	if claimed:
		btn.text = "CLAIMED"
		btn.disabled = true
		UiThemeBuilder.style_button(btn, Color(0.52, 0.58, 0.62), Color(0.34, 0.40, 0.44), 21, 18, 10, 8)
	elif can_claim:
		btn.text = "CLAIM"
		UiThemeBuilder.style_button(btn, Color(0.16, 0.80, 0.36), Color(0.07, 0.50, 0.20), 25, 18, 12, 8)
		btn.pressed.connect(on_claim)
	elif not go_action.is_empty() and on_go_action.is_valid():
		btn.text = "GO"
		UiThemeBuilder.style_button(btn, Color(0.94, 0.50, 0.14), Color(0.64, 0.28, 0.04), 26, 18, 12, 8)
		btn.pressed.connect(func() -> void:
			AudioManager.play_button()
			on_go_action.call(go_action)
		)
	else:
		btn.text = "LOCKED"
		btn.disabled = true
		UiThemeBuilder.style_button(btn, Color(0.40, 0.48, 0.58), Color(0.24, 0.30, 0.38), 20, 18, 10, 8)
	hbox.add_child(btn)

	return card


static func _make_reward_chip(icon_path: String, text_str: String, text_color: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.12, 0.22, 0.34, 0.90), Color(0.85, 0.92, 1.0, 0.35), 12, 1, 8, 4, 2)
	)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var tr := TextureRect.new()
		tr.texture = load(icon_path)
		tr.custom_minimum_size = Vector2(22, 22)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
	var lbl := Label.new()
	lbl.text = text_str
	UiThemeBuilder.style_label_outlined(lbl, 17, true, text_color, Color(0.05, 0.10, 0.18, 0.95), 2)
	h.add_child(lbl)
	pill.add_child(h)
	return pill
