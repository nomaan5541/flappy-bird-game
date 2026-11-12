class_name BirdShopModal
extends RefCounted
## Premium Full-Screen Bird Showcase, Collection & Customisation System.
## Integrates into SHOP -> BIRDS while preserving all 5 shop tabs
## (BIRDS, HATS, TRAILS, BOXES, BUNDLES), exact bird data/prices/abilities,
## mastery progression, TRY ABILITY live preview, CUSTOMISE quick-access panel
## (Headwear, Flight Trails, Accessories), and side-by-side COMPARE view.

const BirdShowcaseStageScript := preload("res://scripts/ui/bird_showcase_stage.gd")
const CosmeticsShopTabScript := preload("res://scripts/ui/cosmetics_shop_tab.gd")

const COIN_ICON_PATH := "res://assets/icons/coin_icon.png"
const GEM_ICON_PATH := "res://assets/icons/gem_icon.png"
const FEATHER_ICON_PATH := "res://assets/icons/feather_icon.png"
const ABILITY_ICONS := {
	"balanced_flight": "res://assets/icons/feather_icon.png",
	"feather_dash": "res://assets/icons/feather_icon.png",
	"aegis_shield": "res://assets/icons/powerup_shield.png",
	"coin_aura": "res://assets/icons/powerup_2xcoin.png",
	"coin_magnet": "res://assets/icons/powerup_magnet.png",
	"chill_breeze": "res://assets/icons/powerup_slowmo.png",
	"ghost_phase": "res://assets/icons/ability_ghost.png",
	"phoenix_revival": "res://assets/icons/ability_phoenix.png",
}

static var _preview_bird_id: String = ""
static var _active_tab: String = "birds"
static var _compare_mode: bool = false
static var _customise_mode: bool = false
static var _customise_cat: String = "hats"
static var _confirm_buy_bird_id: String = ""
static var _compare_left_id: String = "sky_robin"
static var _compare_right_id: String = "gale_swift"


static func reset_tab() -> void:
	_active_tab = "birds"
	_compare_mode = false
	_customise_mode = false
	_customise_cat = "hats"
	_confirm_buy_bird_id = ""
	CosmeticsShopTabScript.is_opening_box = false


static func build_into(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_bird_changed: Callable
) -> void:
	# Fallback entry point if called from legacy modal containers
	build_full_screen(container, viewport_size, on_bird_changed, Callable())


static func handle_key_navigation(
	event: InputEvent,
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> bool:
	if _active_tab != "birds" or _compare_mode:
		return false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_LEFT or ke.keycode == KEY_A:
				_step_preview_bird(-1, root, viewport_size, on_bird_changed, on_close)
				return true
			elif ke.keycode == KEY_RIGHT or ke.keycode == KEY_D:
				_step_preview_bird(1, root, viewport_size, on_bird_changed, on_close)
				return true
	return false


static func _get_bird_index(bird_id: String) -> int:
	for i in range(SaveManager.BIRD_CATALOG.size()):
		if str(SaveManager.BIRD_CATALOG[i]["id"]) == bird_id:
			return i
	return 0


static func _step_preview_bird(
	delta_idx: int,
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> void:
	var idx := _get_bird_index(_preview_bird_id)
	var next_idx := wrapi(idx + delta_idx, 0, SaveManager.BIRD_CATALOG.size())
	var next_entry: Dictionary = SaveManager.BIRD_CATALOG[next_idx]
	_select_preview_bird(next_entry, float(delta_idx), root, viewport_size, on_bird_changed, on_close)


static func _select_preview_bird(
	entry: Dictionary,
	switch_dir: float,
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> void:
	var bid := str(entry["id"])
	_preview_bird_id = bid
	_confirm_buy_bird_id = ""
	if AudioManager != null:
		if str(entry.get("rarity", "Common")) == "Legendary":
			AudioManager.play_legendary_select()
		else:
			AudioManager.play_bird_select()

	var stage := _get_or_create_stage(root)
	if stage != null:
		stage.set_bird(entry, true, switch_dir)
	_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)


static func _get_or_create_stage(root: Control) -> BirdShowcaseStage:
	if root == null:
		return null
	var existing := root.get_node_or_null("FullScreenStage")
	if existing is BirdShowcaseStage:
		return existing as BirdShowcaseStage
	var stage := BirdShowcaseStageScript.new()
	stage.name = "FullScreenStage"
	stage.full_screen_mode = true
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(stage)
	root.move_child(stage, 0)
	return stage


static func build_full_screen(
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> void:
	if root == null:
		return
	var selected_id := SaveManager.get_selected_bird_id()
	if _preview_bird_id.is_empty():
		_preview_bird_id = selected_id
	var preview_entry := SaveManager.get_bird_by_id(_preview_bird_id)

	var stage := _get_or_create_stage(root)
	if stage != null:
		stage.set_bird(preview_entry, false)
	_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)


static func _rebuild_foreground(
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> void:
	if root == null:
		return
	var old_fg := root.get_node_or_null("ShowcaseForeground")
	if old_fg != null:
		old_fg.name = "ShowcaseForeground_Old"
		old_fg.queue_free()

	var is_desktop := viewport_size.x >= 900.0
	var is_birds_showcase := (_active_tab == "birds" and not _compare_mode)
	var stage := _get_or_create_stage(root)
	if stage != null:
		for conn in stage.ability_demo_state_changed.get_connections():
			var cb: Callable = conn["callable"]
			if stage.ability_demo_state_changed.is_connected(cb):
				stage.ability_demo_state_changed.disconnect(cb)
		stage.show_bird = is_birds_showcase
		if is_desktop:
			stage.bird_anchor_ratio = Vector2(0.32, 0.44)
			stage.bird_size_scale = 1.08
		else:
			stage.bird_anchor_ratio = Vector2(0.50, 0.29)
			stage.bird_size_scale = 0.96
		stage.queue_redraw()

	var fg := MarginContainer.new()
	fg.name = "ShowcaseForeground"
	fg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fg.mouse_filter = Control.MOUSE_FILTER_PASS
	var pad_x := 18 if is_desktop else 12
	var pad_y := 12 if is_desktop else 12
	fg.add_theme_constant_override("margin_left", pad_x)
	fg.add_theme_constant_override("margin_right", pad_x)
	fg.add_theme_constant_override("margin_top", pad_y)
	fg.add_theme_constant_override("margin_bottom", pad_y)
	root.add_child(fg)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_theme_constant_override("separation", 10 if is_desktop else 8)
	fg.add_child(root_vbox)

	# 1. TOP BAR (Logo + Currency Balances + Shop Tabs + Close/Back)
	root_vbox.add_child(_build_top_bar(is_desktop, root, viewport_size, on_bird_changed, on_close))

	var rebuild_cb := func() -> void:
		_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)

	# 2. NON-BIRDS TABS (HATS | TRAILS | BOXES | BUNDLES) inside a sleek glass container
	if _active_tab != "birds":
		var tab_glass := PanelContainer.new()
		tab_glass.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_glass.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tab_glass.add_theme_stylebox_override(
			"panel",
			_make_glass_style(Color(0.95, 0.97, 1.0, 0.93), Color(0.28, 0.62, 0.94, 0.90), 24, 3, 14, 12)
		)
		var tab_vbox := VBoxContainer.new()
		tab_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tab_vbox.add_theme_constant_override("separation", 10)
		tab_glass.add_child(tab_vbox)
		root_vbox.add_child(tab_glass)

		if _active_tab == "hats":
			CosmeticsShopTabScript.build_hats_tab(tab_vbox, viewport_size, on_bird_changed, rebuild_cb)
		elif _active_tab == "trails":
			CosmeticsShopTabScript.build_trails_tab(tab_vbox, viewport_size, on_bird_changed, rebuild_cb)
		elif _active_tab == "boxes":
			CosmeticsShopTabScript.build_boxes_tab(tab_vbox, viewport_size, on_bird_changed, rebuild_cb)
		elif _active_tab == "bundles":
			CosmeticsShopTabScript.build_bundles_tab(tab_vbox, viewport_size, on_bird_changed, rebuild_cb)
		return

	# 3. BIRD COMPARISON VIEW
	if _compare_mode:
		root_vbox.add_child(_build_compare_view(root, viewport_size, on_bird_changed, on_close))
		return

	# 4. PREMIUM BIRDS SHOWCASE (Large Animated Bird + Glassmorphism Info / Customise Panel + Bottom Carousel)
	var selected_id := SaveManager.get_selected_bird_id()
	var preview_entry := SaveManager.get_bird_by_id(_preview_bird_id)

	if is_desktop:
		var mid_hbox := HBoxContainer.new()
		mid_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mid_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
		mid_hbox.add_theme_constant_override("separation", 16)
		root_vbox.add_child(mid_hbox)

		# Left/Center: Transparent interactive stage controls (< arrow, demo banner, > arrow)
		var stage_overlay := _build_stage_overlay_controls(true, stage, root, viewport_size, on_bird_changed, on_close)
		stage_overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_overlay.size_flags_stretch_ratio = 1.25
		mid_hbox.add_child(stage_overlay)

		# Right: Glassmorphism Character Info Panel OR Customise Drawer
		var right_panel: Control
		if _customise_mode:
			right_panel = _build_customise_panel(true, stage, root, viewport_size, on_bird_changed, on_close)
		else:
			right_panel = _build_character_info_panel(preview_entry, selected_id, true, stage, root, viewport_size, on_bird_changed, on_close)
		right_panel.custom_minimum_size.x = clampf(viewport_size.x * 0.36, 390.0, 470.0)
		right_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mid_hbox.add_child(right_panel)
	else:
		# Mobile Portrait: Bird stage top -> Glassmorphism Info/Customise middle -> Carousel bottom
		var stage_overlay := _build_stage_overlay_controls(false, stage, root, viewport_size, on_bird_changed, on_close)
		stage_overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage_overlay.custom_minimum_size.y = clampf(viewport_size.y * 0.27, 230.0, 340.0)
		root_vbox.add_child(stage_overlay)

		var info_panel: Control
		if _customise_mode:
			info_panel = _build_customise_panel(false, stage, root, viewport_size, on_bird_changed, on_close)
		else:
			info_panel = _build_character_info_panel(preview_entry, selected_id, false, stage, root, viewport_size, on_bird_changed, on_close)
		info_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		root_vbox.add_child(info_panel)

	# 5. BOTTOM HORIZONTAL BIRD COLLECTION CAROUSEL
	root_vbox.add_child(_build_bottom_carousel(selected_id, is_desktop, root, viewport_size, on_bird_changed, on_close))


static func _build_top_bar(
	is_desktop: bool,
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> Control:
	var tab_defs := [
		{"id": "birds", "label": "BIRDS", "color": Color(0.56, 0.34, 0.92), "border": Color(0.32, 0.14, 0.64)},
		{"id": "hats", "label": "HATS", "color": Color(0.16, 0.64, 0.94), "border": Color(0.08, 0.38, 0.66)},
		{"id": "trails", "label": "TRAILS", "color": Color(0.16, 0.74, 0.48), "border": Color(0.08, 0.46, 0.28)},
		{"id": "boxes", "label": "BOXES", "color": Color(0.94, 0.58, 0.14), "border": Color(0.66, 0.34, 0.04)},
		{"id": "bundles", "label": "BUNDLES", "color": Color(0.88, 0.30, 0.50), "border": Color(0.56, 0.12, 0.28)},
	]

	var logo_pill := PanelContainer.new()
	logo_pill.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.18, 0.36, 0.84), Color(1.0, 0.84, 0.28, 0.92), 18, 2, 14, 6)
	)
	var logo_lbl := Label.new()
	logo_lbl.text = "SKYWARD: FEATHER QUEST" if is_desktop else "SKYWARD SHOP"
	UiThemeBuilder.style_label_outlined(logo_lbl, 20 if is_desktop else 19, true, Color(1.0, 0.95, 0.72), Color(0.06, 0.20, 0.38, 0.95), 4)
	logo_pill.add_child(logo_lbl)

	var coins_pill := _make_currency_pill(COIN_ICON_PATH, _format_number(SaveManager.get_coins()), Color(1.0, 0.92, 0.36), Color(0.24, 0.14, 0.02, 0.95))
	var gems_pill := _make_currency_pill(GEM_ICON_PATH, _format_number(SaveManager.get_gems()), Color(0.56, 0.96, 1.0), Color(0.04, 0.22, 0.38, 0.95))

	var close_btn := Button.new()
	close_btn.text = "BACK" if is_desktop else "X"
	close_btn.custom_minimum_size = Vector2(94 if is_desktop else 56, 48)
	close_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(close_btn, Color(0.88, 0.30, 0.26), Color(0.56, 0.14, 0.12), 19, 16, 12, 6)
	UiThemeBuilder.attach_juicy_button(close_btn)
	close_btn.pressed.connect(func() -> void:
		if CosmeticsShopTabScript.is_opening_box:
			return
		if on_close.is_valid():
			on_close.call()
	)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 6)
	var tab_font := 16 if is_desktop else 15
	for td in tab_defs:
		var tid := str(td["id"])
		var is_active := (_active_tab == tid)
		var tbtn := Button.new()
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not is_desktop else Control.SIZE_SHRINK_CENTER
		tbtn.custom_minimum_size = Vector2(92 if is_desktop else 0, 44)
		tbtn.text = str(td["label"])
		tbtn.focus_mode = Control.FOCUS_NONE
		if is_active:
			UiThemeBuilder.style_button(tbtn, td["color"], td["border"], tab_font, 14, 10, 6)
		else:
			UiThemeBuilder.style_button(tbtn, Color(0.14, 0.24, 0.42, 0.88), Color(0.42, 0.56, 0.78, 0.75), tab_font - 1, 14, 10, 6)
		UiThemeBuilder.attach_juicy_button(tbtn)
		tbtn.pressed.connect(func() -> void:
			if CosmeticsShopTabScript.is_opening_box:
				return
			AudioManager.play_button()
			_active_tab = tid
			_compare_mode = false
			_customise_mode = false
			_confirm_buy_bird_id = ""
			_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
		)
		tabs_row.add_child(tbtn)

	if is_desktop:
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 10)
		bar.add_child(logo_pill)
		bar.add_child(coins_pill)
		bar.add_child(gems_pill)
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(sp)
		bar.add_child(tabs_row)
		bar.add_child(close_btn)
		return bar
	else:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		var row1 := HBoxContainer.new()
		row1.add_theme_constant_override("separation", 8)
		row1.add_child(logo_pill)
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row1.add_child(sp)
		row1.add_child(coins_pill)
		row1.add_child(gems_pill)
		row1.add_child(close_btn)
		col.add_child(row1)
		col.add_child(tabs_row)
		return col


static func _build_stage_overlay_controls(
	is_desktop: bool,
	stage: BirdShowcaseStage,
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> Control:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)

	var top_sp := Control.new()
	top_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top_sp)

	# Left / Right bird switch arrows flanking the large animated bird
	var arrow_row := HBoxContainer.new()
	arrow_row.mouse_filter = Control.MOUSE_FILTER_PASS
	var prev_btn := Button.new()
	prev_btn.text = "<"
	prev_btn.custom_minimum_size = Vector2(54, 54)
	prev_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(prev_btn, Color(0.10, 0.22, 0.42, 0.84), Color(0.76, 0.90, 1.0, 0.80), 28, 27, 8, 4)
	UiThemeBuilder.attach_juicy_button(prev_btn)
	prev_btn.pressed.connect(func() -> void:
		_step_preview_bird(-1, root, viewport_size, on_bird_changed, on_close)
	)
	arrow_row.add_child(prev_btn)

	var mid_sp := Control.new()
	mid_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_row.add_child(mid_sp)

	var next_btn := Button.new()
	next_btn.text = ">"
	next_btn.custom_minimum_size = Vector2(54, 54)
	next_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(next_btn, Color(0.10, 0.22, 0.42, 0.84), Color(0.76, 0.90, 1.0, 0.80), 28, 27, 8, 4)
	UiThemeBuilder.attach_juicy_button(next_btn)
	next_btn.pressed.connect(func() -> void:
		_step_preview_bird(1, root, viewport_size, on_bird_changed, on_close)
	)
	arrow_row.add_child(next_btn)
	box.add_child(arrow_row)

	var bot_sp := Control.new()
	bot_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bot_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bot_sp)

	# Floating Ability Demo Banner (appears when TRY ABILITY is playing)
	var demo_banner := PanelContainer.new()
	demo_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	demo_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_banner.visible = stage != null and stage.is_demo_active()
	demo_banner.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.16, 0.34, 0.88), Color(0.46, 0.88, 1.0, 0.95), 16, 2, 16, 8)
	)
	var demo_lbl := Label.new()
	demo_lbl.text = ""
	demo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	demo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	demo_lbl.custom_minimum_size.x = 320.0 if is_desktop else 280.0
	UiThemeBuilder.style_label_outlined(demo_lbl, 16, true, Color(0.96, 0.99, 1.0), Color(0.04, 0.12, 0.24, 0.95), 3)
	demo_banner.add_child(demo_lbl)
	box.add_child(demo_banner)

	if stage != null:
		stage.ability_demo_state_changed.connect(func(is_active: bool, caption: String) -> void:
			if not is_instance_valid(demo_banner) or not is_instance_valid(demo_lbl):
				return
			demo_banner.visible = is_active
			demo_lbl.text = caption
			if is_active:
				UiThemeBuilder.pulse_control(demo_banner, 1.06, Color(0.92, 0.98, 1.0))
		)

	return box


static func _build_character_info_panel(
	entry: Dictionary,
	selected_id: String,
	is_desktop: bool,
	stage: BirdShowcaseStage,
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> PanelContainer:
	var bid := str(entry["id"])
	var unlocked := SaveManager.is_bird_unlocked(bid)
	var is_equipped := (bid == selected_id)
	var rarity := str(entry.get("rarity", "Common"))
	var rarity_color: Color = entry.get("rarity_color", Color(0.18, 0.72, 0.56))
	var ability_type := str(entry.get("ability_type", "PASSIVE"))
	var ability_id := str(entry.get("ability_id", "balanced_flight"))
	var cost: int = SaveManager.get_bird_price(bid)
	var needed: int = SaveManager.get_coins_needed_for_bird(bid)
	var can_afford := SaveManager.can_afford_bird(entry)
	var mastery_lvl := SaveManager.get_bird_mastery_level(bid)
	var mastery_pts := SaveManager.get_bird_mastery_points(bid)
	var mastery_next := SaveManager.get_bird_mastery_next_threshold(bid)
	var bird_runs := SaveManager.get_bird_runs(bid)
	var cfg := SaveManager.get_economy_config()
	var dur := cfg.get_ability_duration(ability_id)
	var cd := cfg.get_ability_cooldown(ability_id)

	# Premium dark-navy frosted glass card with rarity-tinted border & glow
	var border_col := rarity_color.lightened(0.18) if rarity != "Common" else Color(0.64, 0.84, 0.98, 0.85)
	var border_w := 4 if (rarity == "Legendary" or rarity == "Epic") else 3
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.14, 0.28, 0.84), border_col, 24, border_w, 16 if is_desktop else 14, 14 if is_desktop else 12)
	)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10 if is_desktop else 8)
	card.add_child(vbox)

	# 1. Header: Rarity Pill + Bird Name + Title
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 0)

	var name_lbl := Label.new()
	name_lbl.text = str(entry["name"])
	UiThemeBuilder.style_label_outlined(name_lbl, 30 if is_desktop else 26, true, Color.WHITE, Color(0.04, 0.08, 0.18, 0.95), 5)
	title_col.add_child(name_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = str(entry.get("title", ""))
	sub_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	sub_lbl.add_theme_font_size_override("font_size", 15)
	sub_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 1.0, 0.92))
	title_col.add_child(sub_lbl)
	hdr_row.add_child(title_col)

	var rarity_pill := PanelContainer.new()
	rarity_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rarity_pill.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(rarity_color, rarity_color.lightened(0.35), 14, 2, 12, 5, 4)
	)
	var rarity_lbl := Label.new()
	rarity_lbl.text = rarity.to_upper()
	UiThemeBuilder.style_label_outlined(rarity_lbl, 15, true, Color.WHITE, rarity_color.darkened(0.55), 3)
	rarity_pill.add_child(rarity_lbl)
	hdr_row.add_child(rarity_pill)
	vbox.add_child(hdr_row)

	# 2. Special Ability Glass Sub-Card (Animated Ability Icon + Name + Explanation + Duration & Cooldown)
	var ab_panel := PanelContainer.new()
	ab_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.12, 0.20, 0.38, 0.72), Color(border_col.r, border_col.g, border_col.b, 0.52), 16, 2, 12, 10)
	)
	var ab_hbox := HBoxContainer.new()
	ab_hbox.add_theme_constant_override("separation", 12)
	ab_panel.add_child(ab_hbox)

	var ab_icon_wrap := PanelContainer.new()
	ab_icon_wrap.custom_minimum_size = Vector2(62, 62)
	ab_icon_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ab_icon_wrap.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.28), border_col, 16, 2, 6, 6)
	)
	var ab_icon_path := str(ABILITY_ICONS.get(ability_id, FEATHER_ICON_PATH))
	var ab_icon := TextureRect.new()
	if ResourceLoader.exists(ab_icon_path):
		ab_icon.texture = load(ab_icon_path)
	ab_icon.custom_minimum_size = Vector2(48, 48)
	ab_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ab_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ab_icon.pivot_offset = Vector2(24, 24)
	ab_icon_wrap.add_child(ab_icon)
	# Gentle breathing animation on ability icon
	var ab_tw := ab_icon.create_tween().set_loops()
	ab_tw.tween_property(ab_icon, "scale", Vector2(1.08, 1.08), 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ab_tw.tween_property(ab_icon, "scale", Vector2(0.96, 0.96), 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ab_hbox.add_child(ab_icon_wrap)

	var ab_info := VBoxContainer.new()
	ab_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab_info.add_theme_constant_override("separation", 4)

	var ab_name_lbl := Label.new()
	ab_name_lbl.text = str(entry.get("ability_name", "Balanced Flight"))
	UiThemeBuilder.style_label_outlined(ab_name_lbl, 20, true, Color(1.0, 0.90, 0.42), Color(0.14, 0.08, 0.02, 0.95), 3)
	ab_info.add_child(ab_name_lbl)

	var ab_desc_lbl := Label.new()
	ab_desc_lbl.text = str(entry.get("ability_desc", ""))
	ab_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ab_desc_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	ab_desc_lbl.add_theme_font_size_override("font_size", 14)
	ab_desc_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	ab_info.add_child(ab_desc_lbl)

	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 8)
	var dur_txt := "Duration: %.1fs" % dur if ability_type == "ACTIVE" else ("Safety: 2.0s" if ability_type == "AUTO" else "Always Active")
	var cd_txt := "Cooldown: %ds" % int(cd) if ability_type == "ACTIVE" else ("Once / Run" if ability_type == "AUTO" else "Passive")
	stats_row.add_child(_make_stat_chip(dur_txt, Color(0.18, 0.62, 0.92, 0.40), Color(0.54, 0.90, 1.0)))
	stats_row.add_child(_make_stat_chip(cd_txt, Color(0.52, 0.30, 0.86, 0.40), Color(0.94, 0.78, 1.0)))
	ab_info.add_child(stats_row)
	ab_hbox.add_child(ab_info)
	vbox.add_child(ab_panel)

	# 3. Character Mastery Progression Bar
	var m_vbox := VBoxContainer.new()
	m_vbox.add_theme_constant_override("separation", 4)
	var m_top := HBoxContainer.new()
	var m_lbl := Label.new()
	var m_prog := "MAX" if mastery_lvl >= 5 else "%d / %d XP" % [mastery_pts, mastery_next]
	m_lbl.text = "Mastery Lv.%d  (%s)" % [mastery_lvl, m_prog]
	m_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
	m_lbl.add_theme_font_size_override("font_size", 15)
	m_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.66))
	m_top.add_child(m_lbl)

	var flights_lbl := Label.new()
	flights_lbl.text = "%d Flights" % bird_runs
	flights_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	flights_lbl.add_theme_font_size_override("font_size", 14)
	flights_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.98))
	m_top.add_child(flights_lbl)
	m_vbox.add_child(m_top)

	var m_bar := ProgressBar.new()
	m_bar.custom_minimum_size = Vector2(0, 12)
	m_bar.max_value = float(maxi(1, mastery_next))
	m_bar.value = float(mini(mastery_pts, mastery_next))
	m_bar.show_percentage = false
	var m_bg := StyleBoxFlat.new()
	m_bg.bg_color = Color(0.04, 0.08, 0.16, 0.85)
	m_bg.set_corner_radius_all(6)
	var m_fill := StyleBoxFlat.new()
	m_fill.bg_color = rarity_color.lightened(0.14)
	m_fill.set_corner_radius_all(6)
	m_bar.add_theme_stylebox_override("background", m_bg)
	m_bar.add_theme_stylebox_override("fill", m_fill)
	m_vbox.add_child(m_bar)
	vbox.add_child(m_vbox)

	# 4. Feature Buttons Row: TRY ABILITY | CUSTOMISE | COMPARE
	var feat_row := HBoxContainer.new()
	feat_row.add_theme_constant_override("separation", 8)

	var try_btn := Button.new()
	try_btn.text = "TRY ABILITY"
	try_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	try_btn.custom_minimum_size = Vector2(0, 46)
	try_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(try_btn, Color(0.16, 0.68, 0.86), Color(0.06, 0.40, 0.58), 16, 14, 8, 6)
	UiThemeBuilder.attach_juicy_button(try_btn)
	try_btn.pressed.connect(func() -> void:
		if stage != null:
			stage.trigger_ability_demo()
	)
	feat_row.add_child(try_btn)

	var cust_btn := Button.new()
	cust_btn.text = "CUSTOMISE"
	cust_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cust_btn.custom_minimum_size = Vector2(0, 46)
	cust_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(cust_btn, Color(0.58, 0.34, 0.88), Color(0.36, 0.16, 0.62), 16, 14, 8, 6)
	UiThemeBuilder.attach_juicy_button(cust_btn)
	cust_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		_customise_mode = true
		_confirm_buy_bird_id = ""
		_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
	)
	feat_row.add_child(cust_btn)

	var cmp_btn := Button.new()
	cmp_btn.text = "COMPARE"
	cmp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cmp_btn.custom_minimum_size = Vector2(0, 46)
	cmp_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(cmp_btn, Color(0.28, 0.44, 0.84), Color(0.14, 0.24, 0.56), 16, 14, 8, 6)
	UiThemeBuilder.attach_juicy_button(cmp_btn)
	cmp_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		_compare_left_id = bid
		if _compare_right_id == bid:
			_compare_right_id = "gale_swift" if bid != "gale_swift" else "sky_robin"
		_compare_mode = true
		_confirm_buy_bird_id = ""
		_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
	)
	feat_row.add_child(cmp_btn)
	vbox.add_child(feat_row)

	# 5. Primary Purchase / Confirmation / Equip Button
	if not unlocked and _confirm_buy_bird_id == bid and can_afford:
		var conf_row := HBoxContainer.new()
		conf_row.add_theme_constant_override("separation", 8)

		var cancel_btn := Button.new()
		cancel_btn.text = "CANCEL"
		cancel_btn.custom_minimum_size = Vector2(110, 54)
		cancel_btn.focus_mode = Control.FOCUS_NONE
		UiThemeBuilder.style_button(cancel_btn, Color(0.46, 0.52, 0.62), Color(0.26, 0.30, 0.38), 18, 16, 10, 8)
		UiThemeBuilder.attach_juicy_button(cancel_btn)
		cancel_btn.pressed.connect(func() -> void:
			AudioManager.play_button()
			_confirm_buy_bird_id = ""
			_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
		)
		conf_row.add_child(cancel_btn)

		var confirm_btn := Button.new()
		confirm_btn.text = "CONFIRM (%s COINS)" % _format_number(cost)
		confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		confirm_btn.custom_minimum_size = Vector2(0, 54)
		confirm_btn.focus_mode = Control.FOCUS_NONE
		UiThemeBuilder.style_button(confirm_btn, Color(0.16, 0.78, 0.36), Color(0.08, 0.48, 0.18), 19, 16, 12, 8)
		UiThemeBuilder.attach_juicy_button(confirm_btn)
		confirm_btn.pressed.connect(func() -> void:
			_confirm_buy_bird_id = ""
			if SaveManager.select_or_buy_bird(bid):
				if AudioManager != null:
					AudioManager.play_purchase()
				if stage != null:
					stage.trigger_cheer()
				if on_bird_changed.is_valid():
					on_bird_changed.call(true)
				_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
		)
		conf_row.add_child(confirm_btn)
		vbox.add_child(conf_row)
	else:
		var action_btn := Button.new()
		action_btn.custom_minimum_size = Vector2(0, 54)
		action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_btn.focus_mode = Control.FOCUS_NONE
		if is_equipped:
			action_btn.text = "EQUIPPED"
			action_btn.disabled = true
			UiThemeBuilder.style_button(action_btn, Color(0.16, 0.76, 0.36), Color(0.08, 0.48, 0.20), 22, 18, 14, 8)
			action_btn.add_theme_stylebox_override(
				"disabled",
				UiThemeBuilder.make_pill_style(Color(0.16, 0.74, 0.36), Color(0.08, 0.48, 0.20), 18, 3, 14, 8, 4)
			)
		elif unlocked:
			action_btn.text = "EQUIP"
			UiThemeBuilder.style_button(action_btn, Color(0.16, 0.66, 0.96), Color(0.06, 0.40, 0.68), 22, 18, 14, 8)
			UiThemeBuilder.attach_juicy_button(action_btn)
			action_btn.pressed.connect(func() -> void:
				if SaveManager.select_or_buy_bird(bid):
					if AudioManager != null:
						AudioManager.play_equip()
					if stage != null:
						stage.trigger_cheer()
					if on_bird_changed.is_valid():
						on_bird_changed.call(false)
					_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
			)
		else:
			if ResourceLoader.exists(COIN_ICON_PATH):
				action_btn.icon = load(COIN_ICON_PATH)
				action_btn.expand_icon = true
				action_btn.add_theme_constant_override("icon_max_width", 28)
			action_btn.text = "BUY WITH %s COINS" % _format_number(cost) if can_afford else "NEED %s MORE COINS" % _format_number(needed)
			action_btn.disabled = not can_afford
			UiThemeBuilder.style_button(action_btn, Color(0.96, 0.66, 0.12), Color(0.68, 0.38, 0.04), 20, 18, 14, 8)
			UiThemeBuilder.attach_juicy_button(action_btn)
			action_btn.pressed.connect(func() -> void:
				if not can_afford:
					return
				AudioManager.play_button()
				_confirm_buy_bird_id = bid
				_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
			)
		vbox.add_child(action_btn)

	return card


static func _build_customise_panel(
	is_desktop: bool,
	stage: BirdShowcaseStage,
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.14, 0.28, 0.88), Color(0.70, 0.50, 1.0, 0.90), 24, 3, 14, 12)
	)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	# Header + DONE button
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "CUSTOMISE BIRD"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeBuilder.style_label_outlined(title, 22, true, Color.WHITE, Color(0.14, 0.06, 0.30, 0.95), 4)
	hdr.add_child(title)

	var done_btn := Button.new()
	done_btn.text = "DONE"
	done_btn.custom_minimum_size = Vector2(90, 40)
	done_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(done_btn, Color(0.16, 0.74, 0.42), Color(0.08, 0.46, 0.24), 16, 12, 10, 4)
	UiThemeBuilder.attach_juicy_button(done_btn)
	done_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		_customise_mode = false
		if stage != null:
			stage.clear_cosmetic_previews()
		_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
	)
	hdr.add_child(done_btn)
	vbox.add_child(hdr)

	# 3 Category Tabs: HEADWEAR | TRAILS | ACCESSORIES
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	var cats := [
		{"id": "hats", "label": "HEADWEAR"},
		{"id": "trails", "label": "TRAILS"},
		{"id": "accessories", "label": "ACCESSORIES"},
	]
	for c in cats:
		var cid := str(c["id"])
		var active := (_customise_cat == cid)
		var cbtn := Button.new()
		cbtn.text = str(c["label"])
		cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtn.custom_minimum_size = Vector2(0, 38)
		cbtn.focus_mode = Control.FOCUS_NONE
		if active:
			UiThemeBuilder.style_button(cbtn, Color(0.58, 0.34, 0.92), Color(0.34, 0.14, 0.62), 14, 12, 6, 4)
		else:
			UiThemeBuilder.style_button(cbtn, Color(0.18, 0.26, 0.44), Color(0.36, 0.48, 0.70), 14, 12, 6, 4)
		UiThemeBuilder.attach_juicy_button(cbtn)
		cbtn.pressed.connect(func() -> void:
			AudioManager.play_button()
			_customise_cat = cid
			_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
		)
		cat_row.add_child(cbtn)
	vbox.add_child(cat_row)

	# Scrollable items grid
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 270 if is_desktop else 230)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	vbox.add_child(scroll)

	var catalog: Array = SaveManager.HAT_CATALOG
	var equipped_id := SaveManager.get_selected_hat_id()
	if _customise_cat == "trails":
		catalog = SaveManager.TRAIL_CATALOG
		equipped_id = SaveManager.get_selected_trail_id()
	elif _customise_cat == "accessories":
		catalog = SaveManager.ACCESSORY_CATALOG
		equipped_id = SaveManager.get_selected_accessory_id()

	for entry in catalog:
		var cid := str(entry["id"])
		var is_eq := (cid == equipped_id)
		var is_owned := false
		var can_buy := false
		if _customise_cat == "hats":
			is_owned = SaveManager.is_hat_unlocked(cid)
			can_buy = SaveManager.can_afford_hat(entry)
		elif _customise_cat == "trails":
			is_owned = SaveManager.is_trail_unlocked(cid)
			can_buy = SaveManager.can_afford_trail(entry)
		else:
			is_owned = SaveManager.is_accessory_unlocked(cid)
			can_buy = SaveManager.can_afford_accessory(entry)

		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override(
			"panel",
			_make_glass_style(
				Color(0.14, 0.32, 0.28, 0.78) if is_eq else Color(0.12, 0.20, 0.36, 0.72),
				Color(0.24, 0.86, 0.48) if is_eq else Color(0.46, 0.62, 0.86, 0.45),
				12, 2, 10, 6
			)
		)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_panel.add_child(row)

		# Preview button (icon or color swatch)
		var prev_btn := Button.new()
		prev_btn.flat = true
		prev_btn.custom_minimum_size = Vector2(44, 40)
		prev_btn.focus_mode = Control.FOCUS_NONE
		var icon_path := str(entry.get("icon_path", ""))
		if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
			var tr := TextureRect.new()
			tr.texture = load(icon_path)
			tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			prev_btn.add_child(tr)
		elif _customise_cat == "trails":
			var cols: Array = entry.get("colors", [Color.WHITE])
			var dot := PanelContainer.new()
			dot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(cols[0], Color.WHITE, 10, 2, 0, 0, 2))
			prev_btn.add_child(dot)
		var entry_copy: Dictionary = entry
		prev_btn.pressed.connect(func() -> void:
			AudioManager.play_button()
			if stage != null:
				if _customise_cat == "hats":
					stage.set_preview_hat(entry_copy)
				elif _customise_cat == "trails":
					stage.set_preview_trail(entry_copy)
				else:
					stage.set_preview_accessory(entry_copy)
		)
		row.add_child(prev_btn)

		var name_lbl := Label.new()
		name_lbl.text = str(entry["name"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(name_lbl)

		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(112, 38)
		act_btn.focus_mode = Control.FOCUS_NONE
		if is_eq:
			act_btn.text = "EQUIPPED"
			act_btn.disabled = true
			UiThemeBuilder.style_button(act_btn, Color(0.16, 0.74, 0.36), Color(0.08, 0.48, 0.20), 14, 12, 8, 4)
			act_btn.add_theme_stylebox_override("disabled", UiThemeBuilder.make_pill_style(Color(0.16, 0.74, 0.36), Color(0.08, 0.48, 0.20), 12, 2, 8, 4, 2))
		elif is_owned:
			act_btn.text = "EQUIP"
			UiThemeBuilder.style_button(act_btn, Color(0.18, 0.64, 0.94), Color(0.08, 0.40, 0.68), 15, 12, 8, 4)
			UiThemeBuilder.attach_juicy_button(act_btn)
			act_btn.pressed.connect(func() -> void:
				var ok := false
				if _customise_cat == "hats":
					ok = SaveManager.select_or_buy_hat(cid)
				elif _customise_cat == "trails":
					ok = SaveManager.select_or_buy_trail(cid)
				else:
					ok = SaveManager.select_or_buy_accessory(cid)
				if ok:
					if AudioManager != null:
						AudioManager.play_equip()
					if stage != null:
						stage.clear_cosmetic_previews()
						stage.trigger_cheer()
					if on_bird_changed.is_valid():
						on_bird_changed.call(false)
					_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
			)
		else:
			var is_gems := str(entry.get("currency", "coins")) == "gems"
			var cost := int(entry.get("cost", 0))
			act_btn.text = "%d %s" % [cost, "GEMS" if is_gems else "COINS"]
			act_btn.disabled = not can_buy
			var c_base := Color(0.58, 0.32, 0.90) if is_gems else Color(0.94, 0.64, 0.12)
			var c_bord := Color(0.36, 0.14, 0.62) if is_gems else Color(0.68, 0.38, 0.04)
			UiThemeBuilder.style_button(act_btn, c_base, c_bord, 14, 12, 8, 4)
			UiThemeBuilder.attach_juicy_button(act_btn)
			act_btn.pressed.connect(func() -> void:
				var ok := false
				if _customise_cat == "hats":
					ok = SaveManager.select_or_buy_hat(cid)
				elif _customise_cat == "trails":
					ok = SaveManager.select_or_buy_trail(cid)
				else:
					ok = SaveManager.select_or_buy_accessory(cid)
				if ok:
					if AudioManager != null:
						AudioManager.play_purchase()
					if stage != null:
						stage.clear_cosmetic_previews()
						stage.trigger_cheer()
					if on_bird_changed.is_valid():
						on_bird_changed.call(true)
					_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
			)
		row.add_child(act_btn)
		list.add_child(row_panel)

	var hint := Label.new()
	hint.text = "Tap any icon to preview live • Cosmetics are purely visual!"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.78, 0.88, 1.0, 0.85))
	vbox.add_child(hint)

	return card


static func _build_bottom_carousel(
	selected_id: String,
	is_desktop: bool,
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> Control:
	var wrap := HBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 8)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 148 if is_desktop else 156)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var left_btn := Button.new()
	left_btn.text = "<"
	left_btn.custom_minimum_size = Vector2(44, 90)
	left_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(left_btn, Color(0.10, 0.22, 0.42, 0.88), Color(0.76, 0.90, 1.0, 0.78), 24, 16, 6, 4)
	UiThemeBuilder.attach_juicy_button(left_btn)
	left_btn.pressed.connect(func() -> void:
		scroll.scroll_horizontal = maxi(0, scroll.scroll_horizontal - 160)
		_step_preview_bird(-1, root, viewport_size, on_bird_changed, on_close)
	)
	wrap.add_child(left_btn)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 4)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	scroll.add_child(pad)

	var hbox := HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 10)
	pad.add_child(hbox)

	for entry in SaveManager.BIRD_CATALOG:
		var card := _build_carousel_card(entry, selected_id, _preview_bird_id, is_desktop, root, viewport_size, on_bird_changed, on_close)
		hbox.add_child(card)

	var active_idx := _get_bird_index(_preview_bird_id)
	var est_card_stride := 146 if is_desktop else 138
	var target_scroll := maxi(0, active_idx * est_card_stride - int(viewport_size.x * 0.25))
	scroll.call_deferred("set", "scroll_horizontal", target_scroll)

	wrap.add_child(scroll)

	var right_btn := Button.new()
	right_btn.text = ">"
	right_btn.custom_minimum_size = Vector2(44, 90)
	right_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(right_btn, Color(0.10, 0.22, 0.42, 0.88), Color(0.76, 0.90, 1.0, 0.78), 24, 16, 6, 4)
	UiThemeBuilder.attach_juicy_button(right_btn)
	right_btn.pressed.connect(func() -> void:
		scroll.scroll_horizontal += 160
		_step_preview_bird(1, root, viewport_size, on_bird_changed, on_close)
	)
	wrap.add_child(right_btn)

	return wrap


static func _build_carousel_card(
	entry: Dictionary,
	selected_id: String,
	preview_id: String,
	is_desktop: bool,
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> Button:
	var bid := str(entry["id"])
	var unlocked := SaveManager.is_bird_unlocked(bid)
	var is_equipped := (bid == selected_id)
	var is_previewed := (bid == preview_id)
	var rarity := str(entry.get("rarity", "Common"))
	var rarity_color: Color = entry.get("rarity_color", Color(0.18, 0.72, 0.56))
	var cost: int = SaveManager.get_bird_price(bid)

	var card_w := 134.0 if is_desktop else 128.0
	var card_h := 132.0 if is_desktop else 140.0
	if is_previewed:
		card_w += 8.0
		card_h += 4.0

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(card_w, card_h)
	btn.focus_mode = Control.FOCUS_NONE

	var bg := Color(0.12, 0.20, 0.36, 0.86)
	if is_previewed:
		bg = rarity_color.darkened(0.45)
		bg.a = 0.94
	elif rarity == "Legendary":
		bg = Color(0.24, 0.16, 0.06, 0.88)

	var border := rarity_color.lightened(0.32) if is_previewed else (Color(1.0, 0.80, 0.22) if rarity == "Legendary" else Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.80))
	var bw := 4 if is_previewed else (3 if rarity == "Legendary" else 2)
	var sb_norm := _make_glass_style(bg, border, 18, bw, 6, 6)
	if is_previewed:
		sb_norm.shadow_color = Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.65)
		sb_norm.shadow_size = 12
	var sb_hov := _make_glass_style(bg.lightened(0.08), border.lightened(0.15), 18, bw, 6, 6)
	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb_norm)
	UiThemeBuilder.attach_juicy_button(btn)

	var inner := MarginContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.add_theme_constant_override("margin_left", 6)
	inner.add_theme_constant_override("margin_right", 6)
	inner.add_theme_constant_override("margin_top", 5)
	inner.add_theme_constant_override("margin_bottom", 6)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(inner)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(vbox)

	# Portrait
	var icon_center := CenterContainer.new()
	icon_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_path := str(entry.get("icon_path", "res://assets/birds/sky_robin.png"))
	if ResourceLoader.exists(icon_path):
		var tex := TextureRect.new()
		tex.texture = load(icon_path)
		tex.custom_minimum_size = Vector2(68, 68) if is_previewed else Vector2(60, 60)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not unlocked:
			tex.modulate = Color(0.72, 0.78, 0.88, 0.90)
		icon_center.add_child(tex)
	vbox.add_child(icon_center)

	# Bird name
	var name_lbl := Label.new()
	name_lbl.text = str(entry["name"])
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeBuilder.style_label_outlined(name_lbl, 15, true, Color(1.0, 0.96, 0.72) if is_previewed else Color.WHITE, Color(0.04, 0.08, 0.16, 0.92), 3)
	vbox.add_child(name_lbl)

	# Status / Rarity / Price footer pill
	var status_lbl := Label.new()
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_equipped:
		status_lbl.text = "EQUIPPED"
		UiThemeBuilder.style_label_outlined(status_lbl, 13, true, Color(0.42, 1.0, 0.62), Color(0.04, 0.24, 0.10, 0.95), 2)
	elif unlocked:
		status_lbl.text = "OWNED"
		UiThemeBuilder.style_label_outlined(status_lbl, 13, true, Color(0.56, 0.90, 1.0), Color(0.04, 0.18, 0.34, 0.95), 2)
	else:
		status_lbl.text = "%s COINS" % _format_number(cost)
		UiThemeBuilder.style_label_outlined(status_lbl, 13, true, Color(1.0, 0.88, 0.38), Color(0.24, 0.12, 0.02, 0.95), 2)
	vbox.add_child(status_lbl)

	var cur_idx := _get_bird_index(_preview_bird_id)
	var target_idx := _get_bird_index(bid)
	var dir := 1.0 if target_idx >= cur_idx else -1.0
	btn.pressed.connect(func() -> void:
		if bid == _preview_bird_id:
			var st := _get_or_create_stage(root)
			if st != null:
				st.trigger_cheer()
			return
		_select_preview_bird(entry, dir, root, viewport_size, on_bird_changed, on_close)
	)

	return btn


static func _build_compare_view(
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> PanelContainer:
	var glass := PanelContainer.new()
	glass.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glass.size_flags_vertical = Control.SIZE_EXPAND_FILL
	glass.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.14, 0.28, 0.90), Color(0.48, 0.72, 1.0, 0.85), 24, 3, 16, 14)
	)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 12)
	glass.add_child(vbox)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	var title := Label.new()
	title.text = "BIRD COMPARISON"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeBuilder.style_label_outlined(title, 26, true, Color.WHITE, Color(0.08, 0.14, 0.30, 0.95), 4)
	top_bar.add_child(title)

	var back_btn := Button.new()
	back_btn.text = "BACK TO SHOWCASE"
	back_btn.custom_minimum_size = Vector2(200, 46)
	back_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(back_btn, Color(0.18, 0.64, 0.94), Color(0.08, 0.38, 0.66), 17, 14, 12, 6)
	UiThemeBuilder.attach_juicy_button(back_btn)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		_compare_mode = false
		_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
	)
	top_bar.add_child(back_btn)
	vbox.add_child(top_bar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	cols.add_child(_build_compare_column(true, root, viewport_size, on_bird_changed, on_close))
	cols.add_child(_build_compare_column(false, root, viewport_size, on_bird_changed, on_close))
	scroll.add_child(cols)
	vbox.add_child(scroll)
	return glass


static func _build_compare_column(
	is_left: bool,
	root: Control,
	viewport_size: Vector2,
	on_bird_changed: Callable,
	on_close: Callable
) -> PanelContainer:
	var bid := _compare_left_id if is_left else _compare_right_id
	var entry := SaveManager.get_bird_by_id(bid)
	var rarity := str(entry.get("rarity", "Common"))
	var rarity_color: Color = entry.get("rarity_color", Color(0.18, 0.72, 0.56))
	var ability_id := str(entry.get("ability_id", ""))
	var ability_type := str(entry.get("ability_type", "PASSIVE"))
	var cfg := SaveManager.get_economy_config()
	var dur := cfg.get_ability_duration(ability_id)
	var cd := cfg.get_ability_cooldown(ability_id)
	var mastery_lvl := SaveManager.get_bird_mastery_level(bid)
	var unlocked := SaveManager.is_bird_unlocked(bid)
	var cost := SaveManager.get_bird_price(bid)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.12, 0.20, 0.36, 0.84), rarity_color.lightened(0.20), 20, 3, 14, 12)
	)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 6)
	var prev_btn := Button.new()
	prev_btn.text = "<"
	prev_btn.custom_minimum_size = Vector2(42, 42)
	prev_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(prev_btn, Color(0.20, 0.56, 0.88), Color(0.10, 0.34, 0.58), 20, 12, 6, 4)
	prev_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		_step_compare_bird(is_left, -1)
		_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
	)
	nav.add_child(prev_btn)

	var name_lbl := Label.new()
	name_lbl.text = str(entry["name"])
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeBuilder.style_label_outlined(name_lbl, 22, true, Color.WHITE, Color(0.04, 0.10, 0.22, 0.95), 4)
	nav.add_child(name_lbl)

	var next_btn := Button.new()
	next_btn.text = ">"
	next_btn.custom_minimum_size = Vector2(42, 42)
	next_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(next_btn, Color(0.20, 0.56, 0.88), Color(0.10, 0.34, 0.58), 20, 12, 6, 4)
	next_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		_step_compare_bird(is_left, 1)
		_rebuild_foreground(root, viewport_size, on_bird_changed, on_close)
	)
	nav.add_child(next_btn)
	vbox.add_child(nav)

	var icon_center := CenterContainer.new()
	icon_center.custom_minimum_size = Vector2(0, 114)
	var icon_path := str(entry.get("icon_path", ""))
	if ResourceLoader.exists(icon_path):
		var tex := TextureRect.new()
		tex.texture = load(icon_path)
		tex.custom_minimum_size = Vector2(106, 106)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_center.add_child(tex)
	vbox.add_child(icon_center)

	var rows := [
		["Rarity", rarity],
		["Ability", str(entry.get("ability_name", ""))],
		["Type", ability_type],
		["Duration", "%.1fs" % dur if ability_type == "ACTIVE" else ("2.0s Auto" if ability_type == "AUTO" else "Always On")],
		["Cooldown", "%ds" % int(cd) if ability_type == "ACTIVE" else ("Once / Run" if ability_type == "AUTO" else "None")],
		["Mastery", "Lv.%d (%d XP)" % [mastery_lvl, SaveManager.get_bird_mastery_points(bid)]],
		["Status", "Owned" if unlocked else "%s Coins" % _format_number(cost)],
	]
	for pair in rows:
		var r := HBoxContainer.new()
		var k_lbl := Label.new()
		k_lbl.text = str(pair[0])
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
		k_lbl.add_theme_font_size_override("font_size", 15)
		k_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.98))
		r.add_child(k_lbl)

		var v_lbl := Label.new()
		v_lbl.text = str(pair[1])
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
		v_lbl.add_theme_font_size_override("font_size", 16)
		v_lbl.add_theme_color_override("font_color", rarity_color.lightened(0.28) if str(pair[0]) == "Rarity" else Color.WHITE)
		r.add_child(v_lbl)
		vbox.add_child(r)

	var adv_lbl := Label.new()
	adv_lbl.text = str(entry.get("ability_desc", ""))
	adv_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	adv_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	adv_lbl.add_theme_font_size_override("font_size", 14)
	adv_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	vbox.add_child(adv_lbl)

	return card


static func _step_compare_bird(is_left: bool, delta_idx: int) -> void:
	var cur_id := _compare_left_id if is_left else _compare_right_id
	var idx := _get_bird_index(cur_id)
	var next_idx := wrapi(idx + delta_idx, 0, SaveManager.BIRD_CATALOG.size())
	var next_id := str(SaveManager.BIRD_CATALOG[next_idx]["id"])
	if is_left:
		_compare_left_id = next_id
	else:
		_compare_right_id = next_id


static func _make_glass_style(
	bg_color: Color,
	border_color: Color,
	corner_radius: int = 20,
	border_width: int = 3,
	pad_x: int = 14,
	pad_y: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.02, 0.06, 0.14, 0.45)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func _make_stat_chip(text_str: String, bg: Color, text_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _make_glass_style(bg, Color(text_col.r, text_col.g, text_col.b, 0.45), 10, 1, 8, 3))
	var l := Label.new()
	l.text = text_str
	l.add_theme_font_override("font", UiThemeBuilder.get_display_font())
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", text_col)
	p.add_child(l)
	return p


static func _make_currency_pill(icon_path: String, value_str: String, text_color: Color, outline_color: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.06, 0.16, 0.30, 0.86), Color(0.88, 0.94, 1.0, 0.55), 18, 2, 12, 6)
	)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	if ResourceLoader.exists(icon_path):
		var icon := TextureRect.new()
		icon.texture = load(icon_path)
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hbox.add_child(icon)
	var lbl := Label.new()
	lbl.text = value_str
	UiThemeBuilder.style_label_outlined(lbl, 21, true, text_color, outline_color, 3)
	hbox.add_child(lbl)
	pill.add_child(hbox)
	return pill


static func _format_number(val: int) -> String:
	var s := str(val)
	if s.length() <= 3:
		return s
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return out
