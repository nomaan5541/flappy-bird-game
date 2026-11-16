class_name CosmeticsShopTab
extends RefCounted
## Builds the Hats, Trails, and animated Mystery Boxes & Bundles tabs inside the Birds & Shop modal.

const BirdShowcaseStageScript := preload("res://scripts/ui/bird_showcase_stage.gd")
const COIN_ICON_PATH := "res://assets/icons/coin_icon.png"
const GEM_ICON_PATH := "res://assets/icons/gem_icon.png"

static var is_opening_box: bool = false


static func build_hats_tab(
	container: VBoxContainer,
	viewport_size: Vector2,
	on_changed: Callable,
	on_rebuild: Callable
) -> void:
	var selected_bird := SaveManager.get_selected_bird_data()
	var selected_hat := SaveManager.get_selected_hat_id()

	# Live preview stage showing equipped bird wearing the active or tapped preview hat
	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_panel.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.98, 0.99, 1.0, 1.0), Color(0.22, 0.64, 0.92), 20, 3, 10, 10, 6)
	)
	var stage := BirdShowcaseStageScript.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(0.0, 176.0)
	stage.set_bird(selected_bird, false)
	stage_panel.add_child(stage)
	container.add_child(stage_panel)

	var scroll := _make_scroll()
	var grid := _make_grid(3 if viewport_size.x >= 620.0 else 2)
	scroll.get_child(0).add_child(grid)

	var card_idx := 0
	for entry in SaveManager.HAT_CATALOG:
		var hid := str(entry["id"])
		var unlocked := SaveManager.is_hat_unlocked(hid)
		var equipped := (hid == selected_hat)
		var rarity_color: Color = entry.get("rarity_color", Color(0.18, 0.72, 0.56))
		var cost := int(entry.get("cost", 0))
		var is_gems := str(entry.get("currency", "coins")) == "gems"
		var can_afford := SaveManager.can_afford_hat(entry)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color(0.92, 0.99, 0.94) if equipped else Color(0.99, 0.98, 0.94)
		var border := Color(0.14, 0.78, 0.36) if equipped else rarity_color
		card.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(bg, border, 18, 3, 10, 10, 4))

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		card.add_child(vbox)

		# Tapping the icon previews the hat live on the bird stage!
		var preview_btn := Button.new()
		preview_btn.flat = true
		preview_btn.focus_mode = Control.FOCUS_NONE
		preview_btn.custom_minimum_size = Vector2(0, 74)
		var icon_center := CenterContainer.new()
		icon_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon_path := str(entry.get("icon_path", ""))
		if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
			var tex := TextureRect.new()
			tex.texture = load(icon_path)
			tex.custom_minimum_size = Vector2(68, 68)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if not unlocked:
				tex.modulate = Color(0.84, 0.88, 0.94, 0.95)
			icon_center.add_child(tex)
		else:
			var none_lbl := Label.new()
			none_lbl.text = "NONE"
			none_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UiThemeBuilder.style_label_outlined(none_lbl, 22, true, Color(0.50, 0.58, 0.66), Color.WHITE, 3)
			icon_center.add_child(none_lbl)
		preview_btn.add_child(icon_center)
		var hat_copy: Dictionary = entry
		preview_btn.pressed.connect(func() -> void:
			AudioManager.play_button()
			stage.set_preview_hat(hat_copy)
		)
		UiThemeBuilder.attach_juicy_button(preview_btn)
		vbox.add_child(preview_btn)

		var name_lbl := Label.new()
		name_lbl.text = str(entry["name"])
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
		name_lbl.add_theme_font_size_override("font_size", 17)
		name_lbl.add_theme_color_override("font_color", Color(0.10, 0.22, 0.34))
		vbox.add_child(name_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 46)
		btn.focus_mode = Control.FOCUS_NONE
		if equipped:
			btn.text = "EQUIPPED"
			btn.disabled = true
			UiThemeBuilder.style_button(btn, Color(0.16, 0.76, 0.36), Color(0.08, 0.50, 0.20), 17, 14, 8, 6)
			btn.add_theme_stylebox_override("disabled", UiThemeBuilder.make_pill_style(Color(0.16, 0.74, 0.36), Color(0.08, 0.50, 0.20), 14, 2, 8, 6, 3))
		elif unlocked:
			btn.text = "EQUIP"
			UiThemeBuilder.style_button(btn, Color(0.18, 0.64, 0.94), Color(0.08, 0.40, 0.68), 18, 14, 8, 6)
			UiThemeBuilder.attach_juicy_button(btn)
			btn.pressed.connect(func() -> void:
				AudioManager.play_button()
				if SaveManager.select_or_buy_hat(hid):
					if on_changed.is_valid():
						on_changed.call(false)
					if on_rebuild.is_valid():
						on_rebuild.call()
			)
		else:
			btn.text = "%d %s" % [cost, "GEMS" if is_gems else "COINS"]
			btn.disabled = not can_afford
			var c_base := Color(0.58, 0.32, 0.90) if is_gems else Color(0.94, 0.64, 0.12)
			var c_bord := Color(0.36, 0.14, 0.62) if is_gems else Color(0.68, 0.38, 0.04)
			UiThemeBuilder.style_button(btn, c_base, c_bord, 17, 14, 8, 6)
			UiThemeBuilder.attach_juicy_button(btn)
			btn.pressed.connect(func() -> void:
				if SaveManager.select_or_buy_hat(hid):
					AudioManager.play_new_best()
					if on_changed.is_valid():
						on_changed.call(true)
					if on_rebuild.is_valid():
						on_rebuild.call()
			)
		vbox.add_child(btn)
		grid.add_child(card)
		UiThemeBuilder.animate_card_pop(card, card_idx)
		card_idx += 1

	container.add_child(scroll)


static func build_trails_tab(
	container: VBoxContainer,
	_viewport_size: Vector2,
	on_changed: Callable,
	on_rebuild: Callable
) -> void:
	var selected_bird := SaveManager.get_selected_bird_data()
	var selected_trail := SaveManager.get_selected_trail_id()

	# Live preview stage showing the bird flying with the active or tapped preview trail!
	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_panel.add_theme_stylebox_override(
		"panel",
		UiThemeBuilder.make_pill_style(Color(0.98, 0.99, 1.0, 1.0), Color(0.18, 0.74, 0.48), 20, 3, 10, 10, 6)
	)
	var stage := BirdShowcaseStageScript.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(0.0, 168.0)
	stage.set_bird(selected_bird, false)
	stage_panel.add_child(stage)
	container.add_child(stage_panel)

	var scroll := _make_scroll()
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.get_child(0).add_child(list)

	var card_idx := 0
	for entry in SaveManager.TRAIL_CATALOG:
		var tid := str(entry["id"])
		var unlocked := SaveManager.is_trail_unlocked(tid)
		var equipped := (tid == selected_trail)
		var rarity_color: Color = entry.get("rarity_color", Color(0.18, 0.72, 0.56))
		var cost := int(entry.get("cost", 0))
		var is_gems := str(entry.get("currency", "coins")) == "gems"
		var can_afford := SaveManager.can_afford_trail(entry)
		var colors: Array = entry.get("colors", [Color.WHITE])

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color(0.92, 0.99, 0.94) if equipped else Color(0.99, 0.98, 0.94)
		var border := Color(0.14, 0.78, 0.36) if equipped else rarity_color
		card.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(bg, border, 18, 3, 14, 10, 5))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		# Clickable color swatch preview strip — tapping previews the trail live on the bird!
		var swatch_btn := Button.new()
		swatch_btn.flat = true
		swatch_btn.focus_mode = Control.FOCUS_NONE
		swatch_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var swatch_box := HBoxContainer.new()
		swatch_box.add_theme_constant_override("separation", 4)
		swatch_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for col in colors:
			var dot := PanelContainer.new()
			dot.custom_minimum_size = Vector2(16, 40)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(col, Color.WHITE, 8, 2, 0, 0, 2))
			swatch_box.add_child(dot)
		swatch_btn.custom_minimum_size = Vector2(maxf(36.0, float(colors.size()) * 20.0), 44.0)
		swatch_btn.add_child(swatch_box)
		var trail_copy: Dictionary = entry
		swatch_btn.pressed.connect(func() -> void:
			AudioManager.play_button()
			stage.set_preview_trail(trail_copy)
		)
		UiThemeBuilder.attach_juicy_button(swatch_btn)
		row.add_child(swatch_btn)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		var title_lbl := Label.new()
		title_lbl.text = "%s  (%s)" % [str(entry["name"]), str(entry.get("rarity", "Common"))]
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
		title_lbl.add_theme_font_size_override("font_size", 20)
		title_lbl.add_theme_color_override("font_color", Color(0.10, 0.22, 0.34))
		info.add_child(title_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(entry.get("desc", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
		desc_lbl.add_theme_font_size_override("font_size", 15)
		desc_lbl.add_theme_color_override("font_color", Color(0.24, 0.32, 0.40))
		info.add_child(desc_lbl)
		row.add_child(info)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(154, 52)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.focus_mode = Control.FOCUS_NONE
		if equipped:
			btn.text = "EQUIPPED"
			btn.disabled = true
			UiThemeBuilder.style_button(btn, Color(0.16, 0.76, 0.36), Color(0.08, 0.50, 0.20), 18, 16, 10, 8)
			btn.add_theme_stylebox_override("disabled", UiThemeBuilder.make_pill_style(Color(0.16, 0.74, 0.36), Color(0.08, 0.50, 0.20), 16, 2, 10, 8, 3))
		elif unlocked:
			btn.text = "EQUIP"
			UiThemeBuilder.style_button(btn, Color(0.18, 0.64, 0.94), Color(0.08, 0.40, 0.68), 19, 16, 10, 8)
			UiThemeBuilder.attach_juicy_button(btn)
			btn.pressed.connect(func() -> void:
				AudioManager.play_button()
				if SaveManager.select_or_buy_trail(tid):
					if on_changed.is_valid():
						on_changed.call(false)
					if on_rebuild.is_valid():
						on_rebuild.call()
			)
		else:
			btn.text = "%d %s" % [cost, "GEMS" if is_gems else "COINS"]
			btn.disabled = not can_afford
			var c_base := Color(0.58, 0.32, 0.90) if is_gems else Color(0.94, 0.64, 0.12)
			var c_bord := Color(0.36, 0.14, 0.62) if is_gems else Color(0.68, 0.38, 0.04)
			UiThemeBuilder.style_button(btn, c_base, c_bord, 18, 16, 10, 8)
			UiThemeBuilder.attach_juicy_button(btn)
			btn.pressed.connect(func() -> void:
				if SaveManager.select_or_buy_trail(tid):
					AudioManager.play_new_best()
					if on_changed.is_valid():
						on_changed.call(true)
					if on_rebuild.is_valid():
						on_rebuild.call()
			)
		row.add_child(btn)
		list.add_child(card)
		UiThemeBuilder.animate_card_pop(card, card_idx)
		card_idx += 1

	container.add_child(scroll)


static func build_boxes_tab(
	container: VBoxContainer,
	_viewport_size: Vector2,
	on_changed: Callable,
	on_rebuild: Callable
) -> void:
	is_opening_box = false

	# Stage container that either shows the scrollable Boxes & Bundles catalog or the live chest opening animation
	var stage_box := VBoxContainer.new()
	stage_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_box.add_theme_constant_override("separation", 12)
	container.add_child(stage_box)

	var scroll := _make_scroll()
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.get_child(0).add_child(list)
	stage_box.add_child(scroll)

	# Section 1: Mystery Boxes
	var box_hdr := Label.new()
	box_hdr.text = "MYSTERY BOXES"
	UiThemeBuilder.style_label_outlined(box_hdr, 22, true, Color(0.88, 0.48, 0.08), Color.WHITE, 3)
	list.add_child(box_hdr)

	var card_idx := 0
	for box in SaveManager.MYSTERY_BOXES:
		var bid := str(box["id"])
		var is_gems := str(box.get("currency", "coins")) == "gems"
		var cost := int(box.get("cost", 200))
		var can_afford := SaveManager.can_afford_mystery_box(bid)
		var accent: Color = box.get("accent", Color(0.94, 0.64, 0.12))
		var border: Color = box.get("border", Color(0.68, 0.40, 0.04))
		var icon_path := str(box.get("icon_path", ""))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(Color(0.99, 0.98, 0.94), accent, 20, 4, 14, 12, 6))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		card.add_child(hbox)

		var chest_tex := TextureRect.new()
		if ResourceLoader.exists(icon_path):
			chest_tex.texture = load(icon_path)
		chest_tex.custom_minimum_size = Vector2(98, 98)
		chest_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		chest_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chest_tex.pivot_offset = Vector2(49, 49)
		hbox.add_child(chest_tex)

		var idle_tw := chest_tex.create_tween().set_loops()
		idle_tw.tween_property(chest_tex, "scale", Vector2(1.06, 0.96), 0.72).set_ease(Tween.EASE_IN_OUT)
		idle_tw.tween_property(chest_tex, "scale", Vector2(0.98, 1.04), 0.72).set_ease(Tween.EASE_IN_OUT)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.add_theme_constant_override("separation", 5)

		var name_lbl := Label.new()
		name_lbl.text = str(box["name"])
		name_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
		name_lbl.add_theme_font_size_override("font_size", 23)
		name_lbl.add_theme_color_override("font_color", Color(0.10, 0.22, 0.34))
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(box.get("desc", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
		desc_lbl.add_theme_font_size_override("font_size", 16)
		desc_lbl.add_theme_color_override("font_color", Color(0.24, 0.32, 0.40))
		info.add_child(desc_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(204, 52)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = "OPEN (%d %s)" % [cost, "GEMS" if is_gems else "COINS"]
		btn.disabled = not can_afford
		UiThemeBuilder.style_button(btn, accent, border, 19, 16, 14, 8)
		UiThemeBuilder.attach_juicy_button(btn)
		btn.pressed.connect(func() -> void:
			if is_opening_box:
				return
			var res := SaveManager.purchase_mystery_box(bid)
			if not bool(res.get("ok", false)):
				return
			_play_chest_open_sequence(stage_box, icon_path, accent, res, on_changed, on_rebuild)
		)
		info.add_child(btn)
		hbox.add_child(info)
		list.add_child(card)
		UiThemeBuilder.animate_card_pop(card, card_idx)
		card_idx += 1


static func build_bundles_tab(
	container: VBoxContainer,
	_viewport_size: Vector2,
	on_changed: Callable,
	on_rebuild: Callable
) -> void:
	is_opening_box = false

	var stage_box := VBoxContainer.new()
	stage_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_box.add_theme_constant_override("separation", 12)
	container.add_child(stage_box)

	var scroll := _make_scroll()
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.get_child(0).add_child(list)
	stage_box.add_child(scroll)

	var bdl_hdr := Label.new()
	bdl_hdr.text = "THEMED BUNDLES & VALUE PACKS"
	UiThemeBuilder.style_label_outlined(bdl_hdr, 22, true, Color(0.14, 0.56, 0.84), Color.WHITE, 3)
	list.add_child(bdl_hdr)

	var card_idx := 0
	for bdl in SaveManager.SHOP_BUNDLES:
		var bundle_id := str(bdl["id"])
		var owned := SaveManager.is_bundle_owned(bundle_id)
		var is_gems := str(bdl.get("currency", "coins")) == "gems"
		var cost := int(bdl.get("cost", 450))
		var can_afford := SaveManager.can_afford_bundle(bundle_id)
		var accent: Color = bdl.get("accent", Color(0.16, 0.72, 0.50))
		var border: Color = bdl.get("border", Color(0.08, 0.46, 0.28))
		var icon_path := str(bdl.get("icon_path", ""))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_bg := Color(0.92, 0.99, 0.94) if owned else Color(0.98, 0.99, 1.0)
		card.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(card_bg, Color(0.14, 0.78, 0.36) if owned else accent, 20, 4, 14, 12, 6))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		card.add_child(hbox)

		var pack_tex := TextureRect.new()
		if ResourceLoader.exists(icon_path):
			pack_tex.texture = load(icon_path)
		pack_tex.custom_minimum_size = Vector2(90, 90)
		pack_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pack_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hbox.add_child(pack_tex)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.add_theme_constant_override("separation", 4)

		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 8)
		var name_lbl := Label.new()
		name_lbl.text = str(bdl["name"])
		name_lbl.add_theme_font_override("font", UiThemeBuilder.get_display_font())
		name_lbl.add_theme_font_size_override("font_size", 22)
		name_lbl.add_theme_color_override("font_color", Color(0.10, 0.22, 0.34))
		title_row.add_child(name_lbl)

		var tag_pill := PanelContainer.new()
		tag_pill.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(accent, border, 10, 2, 8, 3, 2))
		var tag_lbl := Label.new()
		tag_lbl.text = str(bdl.get("badge", "PACK"))
		UiThemeBuilder.style_label_outlined(tag_lbl, 13, true, Color.WHITE, border, 2)
		tag_pill.add_child(tag_lbl)
		title_row.add_child(tag_pill)
		info.add_child(title_row)

		var desc_lbl := Label.new()
		desc_lbl.text = str(bdl.get("desc", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
		desc_lbl.add_theme_font_size_override("font_size", 15)
		desc_lbl.add_theme_color_override("font_color", Color(0.24, 0.32, 0.40))
		info.add_child(desc_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(204, 50)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn.focus_mode = Control.FOCUS_NONE
		if owned:
			btn.text = "OWNED"
			btn.disabled = true
			UiThemeBuilder.style_button(btn, Color(0.16, 0.76, 0.36), Color(0.08, 0.50, 0.20), 18, 16, 14, 8)
			btn.add_theme_stylebox_override("disabled", UiThemeBuilder.make_pill_style(Color(0.16, 0.74, 0.36), Color(0.08, 0.50, 0.20), 16, 2, 14, 8, 3))
		else:
			btn.text = "BUY (%d %s)" % [cost, "GEMS" if is_gems else "COINS"]
			btn.disabled = not can_afford
			UiThemeBuilder.style_button(btn, accent, border, 18, 16, 14, 8)
			UiThemeBuilder.attach_juicy_button(btn)
			btn.pressed.connect(func() -> void:
				if is_opening_box:
					return
				var res := SaveManager.purchase_bundle(bundle_id)
				if not bool(res.get("ok", false)):
					return
				_play_chest_open_sequence(stage_box, icon_path, accent, res, on_changed, on_rebuild)
			)
		info.add_child(btn)
		hbox.add_child(info)
		list.add_child(card)
		UiThemeBuilder.animate_card_pop(card, card_idx)
		card_idx += 1


static func _play_chest_open_sequence(
	stage_box: VBoxContainer,
	chest_icon_path: String,
	accent: Color,
	result: Dictionary,
	on_changed: Callable,
	on_rebuild: Callable
) -> void:
	is_opening_box = true
	for child in stage_box.get_children():
		child.queue_free()

	var anim_card := PanelContainer.new()
	anim_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	anim_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	anim_card.add_theme_stylebox_override("panel", UiThemeBuilder.make_pill_style(Color(0.98, 0.99, 1.0), accent, 24, 4, 24, 24, 10))
	stage_box.add_child(anim_card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	anim_card.add_child(vbox)

	var status_lbl := Label.new()
	status_lbl.text = "OPENING REWARD..."
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeBuilder.style_label_outlined(status_lbl, 30, true, accent, Color.WHITE, 4)
	vbox.add_child(status_lbl)

	var icon_center := CenterContainer.new()
	icon_center.custom_minimum_size = Vector2(0, 190)
	var chest_img := TextureRect.new()
	if ResourceLoader.exists(chest_icon_path):
		chest_img.texture = load(chest_icon_path)
	chest_img.custom_minimum_size = Vector2(168, 168)
	chest_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chest_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chest_img.pivot_offset = Vector2(84, 84)
	icon_center.add_child(chest_img)
	vbox.add_child(icon_center)

	var detail_lbl := Label.new()
	detail_lbl.text = "Get ready!"
	detail_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_lbl.add_theme_font_override("font", UiThemeBuilder.get_body_font())
	detail_lbl.add_theme_font_size_override("font_size", 22)
	detail_lbl.add_theme_color_override("font_color", Color(0.22, 0.30, 0.38))
	vbox.add_child(detail_lbl)

	var collect_btn := Button.new()
	collect_btn.text = "AWESOME!"
	collect_btn.custom_minimum_size = Vector2(240, 66)
	collect_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	collect_btn.visible = false
	UiThemeBuilder.style_button(collect_btn, Color(0.16, 0.78, 0.36), Color(0.08, 0.50, 0.20), 26, 18, 22, 12)
	UiThemeBuilder.attach_juicy_button(collect_btn)
	collect_btn.pressed.connect(func() -> void:
		AudioManager.play_button()
		is_opening_box = false
		if on_rebuild.is_valid():
			on_rebuild.call()
	)
	vbox.add_child(collect_btn)

	# Shaking chest buildup animation -> big pop reveal!
	if AudioManager != null:
		AudioManager.play_button()
	var tw := chest_img.create_tween()
	for i in range(6):
		var deg := 12.0 if i % 2 == 0 else -12.0
		var grow := 1.0 + float(i) * 0.05
		tw.tween_property(chest_img, "rotation_degrees", deg, 0.08)
		tw.parallel().tween_property(chest_img, "scale", Vector2(grow * 1.08, grow * 0.92), 0.08)
	tw.tween_property(chest_img, "rotation_degrees", 0.0, 0.07)
	tw.parallel().tween_property(chest_img, "scale", Vector2(1.42, 0.72), 0.10)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(chest_img):
			return
		var res_icon := str(result.get("icon_path", ""))
		if not res_icon.is_empty() and ResourceLoader.exists(res_icon):
			chest_img.texture = load(res_icon)
		var res_accent: Color = result.get("accent", accent)
		status_lbl.text = str(result.get("title", "REWARD!"))
		UiThemeBuilder.style_label_outlined(status_lbl, 28, true, res_accent, Color.WHITE, 4)
		detail_lbl.text = str(result.get("detail", ""))
		collect_btn.visible = true
		if AudioManager != null:
			AudioManager.play_new_best()
		if on_changed.is_valid():
			on_changed.call(true)
	)
	tw.tween_property(chest_img, "scale", Vector2(1.16, 1.16), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(chest_img, "scale", Vector2(1.0, 1.0), 0.16).set_ease(Tween.EASE_OUT)


static func _make_scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(margin)
	return scroll


static func _make_grid(cols: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	return grid
