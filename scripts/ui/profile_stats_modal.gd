class_name ProfileStatsModal
extends RefCounted
## Player Profile & Flight Statistics modal opened from the top-left Level & XP pill.

const LEVEL_ICON_PATH := "res://assets/icons/level_icon.png"
const TROPHY_ICON_PATH := "res://assets/icons/trophy_icon.png"
const COIN_ICON_PATH := "res://assets/icons/coin_icon.png"
const FEATHER_ICON_PATH := "res://assets/icons/feather_icon.png"


static func build_into(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_open_achievements: Callable
) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)
	container.add_child(scroll)

	# 1. Level & XP Hero Card
	var lvl := SaveManager.get_player_level()
	var total_xp := SaveManager.get_xp()
	var cur_xp := total_xp % 100

	var hero_card := PanelContainer.new()
	hero_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_card.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.10, 0.34, 0.56, 0.96), Color(0.32, 0.78, 0.98), 20, 3, 16, 14, 6)
	)
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 14)
	hero_card.add_child(hero_row)

	if ResourceLoader.exists(LEVEL_ICON_PATH):
		var lv_icon := TextureRect.new()
		lv_icon.texture = load(LEVEL_ICON_PATH)
		lv_icon.custom_minimum_size = Vector2(72, 72)
		lv_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lv_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lv_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hero_row.add_child(lv_icon)

	var hero_info := VBoxContainer.new()
	hero_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero_info.add_theme_constant_override("separation", 6)

	var lv_lbl := Label.new()
	lv_lbl.text = "SKYWARD PILOT  •  LEVEL %d" % lvl
	lv_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeBuilder.style_label_outlined(lv_lbl, 24, true, Color(1.0, 0.95, 0.72), Color(0.04, 0.14, 0.24), 4)
	hero_info.add_child(lv_lbl)

	var xp_lbl := Label.new()
	xp_lbl.text = "XP Progress: %d / 100 to Level %d  (Total XP: %d)" % [cur_xp, lvl + 1, total_xp]
	xp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	xp_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	xp_lbl.add_theme_font_size_override("font_size", 16)
	xp_lbl.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0))
	hero_info.add_child(xp_lbl)

	var xp_bar := ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 18)
	xp_bar.max_value = 100.0
	xp_bar.value = float(cur_xp)
	xp_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.05, 0.12, 0.22, 0.90)
	bar_bg.set_corner_radius_all(8)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.24, 0.88, 0.44, 1.0)
	bar_fill.set_corner_radius_all(8)
	xp_bar.add_theme_stylebox_override("background", bar_bg)
	xp_bar.add_theme_stylebox_override("fill", bar_fill)
	hero_info.add_child(xp_bar)

	hero_row.add_child(hero_info)
	vbox.add_child(hero_card)

	# 2. Equipped & Favourite Bird Summary Card
	var eq_bird := SaveManager.get_selected_bird_data()
	var eq_id := str(eq_bird.get("id", "sky_robin"))
	var fav_id := SaveManager.get_favourite_bird_id()
	var fav_bird := SaveManager.get_bird_by_id(fav_id)
	var unlocked_birds := SaveManager.get_unlocked_bird_count()
	var total_birds := SaveManager.BIRD_CATALOG.size()

	var bird_card := PanelContainer.new()
	bird_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bird_card.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.98, 0.99, 1.0), Color(0.22, 0.64, 0.90), 18, 3, 14, 12, 4)
	)
	var bird_row := HBoxContainer.new()
	bird_row.add_theme_constant_override("separation", 12)
	bird_card.add_child(bird_row)

	var eq_icon_path := str(eq_bird.get("icon_path", ""))
	if ResourceLoader.exists(eq_icon_path):
		var b_tex := TextureRect.new()
		b_tex.texture = load(eq_icon_path)
		b_tex.custom_minimum_size = Vector2(76, 76)
		b_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		b_tex.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bird_row.add_child(b_tex)

	var bird_info := VBoxContainer.new()
	bird_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bird_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bird_info.add_theme_constant_override("separation", 3)

	var eq_lbl := Label.new()
	eq_lbl.text = "Equipped: %s (Mastery Lv.%d)" % [str(eq_bird.get("name", "Sky Robin")), SaveManager.get_bird_mastery_level(eq_id)]
	eq_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eq_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
	eq_lbl.add_theme_font_size_override("font_size", 21)
	eq_lbl.add_theme_color_override("font_color", Color(0.10, 0.22, 0.34))
	bird_info.add_child(eq_lbl)

	var fav_runs := SaveManager.get_bird_runs(fav_id)
	var fav_text := "%s (%d flights)" % [str(fav_bird.get("name", "Sky Robin")), fav_runs] if fav_runs > 0 else str(fav_bird.get("name", "Sky Robin"))
	var flock_lbl := Label.new()
	flock_lbl.text = "Favourite Bird: %s  •  Collection: %d / %d Birds" % [fav_text, unlocked_birds, total_birds]
	flock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flock_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	flock_lbl.add_theme_font_size_override("font_size", 16)
	flock_lbl.add_theme_color_override("font_color", Color(0.24, 0.34, 0.44))
	bird_info.add_child(flock_lbl)

	bird_row.add_child(bird_info)
	vbox.add_child(bird_card)

	# 3. Flight Statistics Grid
	var stats_hdr := Label.new()
	stats_hdr.text = "FLIGHT STATISTICS"
	UiThemeBuilder.style_label_outlined(stats_hdr, 22, true, Color(0.14, 0.50, 0.80), Color.WHITE, 3)
	vbox.add_child(stats_hdr)

	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.columns = 3 if viewport_size.x >= 720.0 else 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)

	var stat_items := [
		{"label": "Total Flights", "value": str(SaveManager.get_total_runs()), "color": Color(0.16, 0.58, 0.90)},
		{"label": "Highest Score", "value": str(SaveManager.get_personal_best()), "color": Color(0.92, 0.58, 0.08)},
		{"label": "Coins Collected", "value": str(SaveManager.get_total_coins_earned()), "color": Color(0.88, 0.56, 0.06)},
		{"label": "Obstacles Passed", "value": str(SaveManager.get_total_obstacles_passed()), "color": Color(0.14, 0.68, 0.38)},
		{"label": "Near Misses", "value": str(SaveManager.get_total_near_misses()), "color": Color(0.90, 0.36, 0.16)},
		{"label": "Best Survival", "value": "%ds" % SaveManager.get_best_survival_sec(), "color": Color(0.56, 0.34, 0.88)},
		{"label": "Abilities Used", "value": str(SaveManager.get_total_abilities_used()), "color": Color(0.18, 0.68, 0.78)},
		{"label": "Unlocked Birds", "value": "%d / %d" % [unlocked_birds, total_birds], "color": Color(0.20, 0.56, 0.84)},
	]

	for item in stat_items:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accent: Color = item["color"]
		tile.add_theme_stylebox_override(
			"panel",
			UiThemeBuilder.make_pill_style(Color(0.99, 0.98, 0.94), accent, 16, 2, 12, 10, 3)
		)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 2)
		var val_lbl := Label.new()
		val_lbl.text = str(item["value"])
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
		val_lbl.add_theme_font_size_override("font_size", 28)
		val_lbl.add_theme_color_override("font_color", accent.darkened(0.16))
		tv.add_child(val_lbl)

		var key_lbl := Label.new()
		key_lbl.text = str(item["label"])
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		key_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
		key_lbl.add_theme_font_size_override("font_size", 15)
		key_lbl.add_theme_color_override("font_color", Color(0.28, 0.36, 0.44))
		tv.add_child(key_lbl)

		tile.add_child(tv)
		grid.add_child(tile)
	vbox.add_child(grid)

	# 4. Achievements Summary Card
	var unlocked_ach := SaveManager.get_unlocked_achievement_count()
	var total_ach := SaveManager.ACHIEVEMENTS.size()
	var pct := int(round((float(unlocked_ach) / float(maxi(1, total_ach))) * 100.0))

	var ach_card := PanelContainer.new()
	ach_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_card.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.99, 0.97, 0.90), Color(0.92, 0.62, 0.12), 18, 3, 14, 12, 4)
	)
	var ach_row := HBoxContainer.new()
	ach_row.add_theme_constant_override("separation", 12)
	ach_card.add_child(ach_row)

	if ResourceLoader.exists(TROPHY_ICON_PATH):
		var t_icon := TextureRect.new()
		t_icon.texture = load(TROPHY_ICON_PATH)
		t_icon.custom_minimum_size = Vector2(54, 54)
		t_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ach_row.add_child(t_icon)

	var ach_info := VBoxContainer.new()
	ach_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_info.add_theme_constant_override("separation", 5)

	var ach_title := Label.new()
	ach_title.text = "ACHIEVEMENTS: %d / %d (%d%%)" % [unlocked_ach, total_ach, pct]
	ach_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ach_title.add_theme_font_override("font", UiThemeBuilder.get_display_font())
	ach_title.add_theme_font_size_override("font_size", 20)
	ach_title.add_theme_color_override("font_color", Color(0.58, 0.32, 0.04))
	ach_info.add_child(ach_title)

	var ach_bar := ProgressBar.new()
	ach_bar.custom_minimum_size = Vector2(0, 14)
	ach_bar.max_value = float(maxi(1, total_ach))
	ach_bar.value = float(unlocked_ach)
	ach_bar.show_percentage = false
	var abg := StyleBoxFlat.new()
	abg.bg_color = Color(0.86, 0.80, 0.68)
	abg.set_corner_radius_all(6)
	var afill := StyleBoxFlat.new()
	afill.bg_color = Color(0.94, 0.66, 0.12)
	afill.set_corner_radius_all(6)
	ach_bar.add_theme_stylebox_override("background", abg)
	ach_bar.add_theme_stylebox_override("fill", afill)
	ach_info.add_child(ach_bar)
	ach_row.add_child(ach_info)

	var view_btn := Button.new()
	view_btn.text = "BADGES"
	view_btn.custom_minimum_size = Vector2(126, 54)
	view_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(view_btn, Color(0.94, 0.62, 0.12), Color(0.68, 0.36, 0.04), 19, 16, 12, 8)
	UiThemeBuilder.attach_juicy_button(view_btn)
	view_btn.pressed.connect(func() -> void:
		if on_open_achievements.is_valid():
			on_open_achievements.call()
	)
	ach_row.add_child(view_btn)
	vbox.add_child(ach_card)
