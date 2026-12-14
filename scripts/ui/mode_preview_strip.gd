class_name ModePreviewStrip
extends HBoxContainer
## Sleek commercial-mobile-style horizontal game mode preview carousel for the home screen.
## Displays rich visual thumbnail cards for all 5 game modes with tags, Best Scores,
## active glow/pulse highlights, touch/drag + arrow navigation, and responsive centering.

signal mode_selected(mode_id: String)

const CARD_WIDTH := 188.0
const CARD_HEIGHT := 196.0
const CARD_SEP := 12.0
const THUMB_HEIGHT := 98.0

var _left_btn: Button
var _right_btn: Button
var _scroll: ScrollContainer
var _cards_row: HBoxContainer
var _cards_by_id: Dictionary = {}
var _card_order: Array[String] = []
var _selected_id: String = "classic"
var _hovered_id: String = ""
var _pressed_id: String = ""
var _anim_time: float = 0.0
var _scroll_tween: Tween
var _is_dragging: bool = false
var _drag_start_x: float = 0.0
var _drag_start_scroll: float = 0.0
var _drag_moved: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 6)
	_build_structure()
	_rebuild_cards()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_responsive_layout):
		vp.size_changed.connect(_update_responsive_layout)
	call_deferred("_update_responsive_layout")
	call_deferred("scroll_to_selected", false)


func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_update_responsive_layout):
		vp.size_changed.disconnect(_update_responsive_layout)


func _build_structure() -> void:
	_left_btn = Button.new()
	_left_btn.name = "ModePrevBtn"
	_left_btn.text = "<"
	_left_btn.custom_minimum_size = Vector2(40, 92)
	_left_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_left_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(_left_btn, Color(0.10, 0.24, 0.38, 0.90), Color(0.75, 0.92, 1.0, 0.72), 26, 16, 6, 6)
	UiThemeBuilder.attach_juicy_button(_left_btn)
	_left_btn.pressed.connect(func() -> void: _step_mode(-1))
	add_child(_left_btn)

	_scroll = ScrollContainer.new()
	_scroll.name = "ModeScroll"
	_scroll.custom_minimum_size = Vector2(580, CARD_HEIGHT + 18.0)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = false
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.gui_input.connect(_on_scroll_gui_input)
	add_child(_scroll)

	var center_pad := MarginContainer.new()
	center_pad.name = "CardsMargin"
	center_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	center_pad.add_theme_constant_override("margin_left", 8)
	center_pad.add_theme_constant_override("margin_right", 8)
	center_pad.add_theme_constant_override("margin_top", 8)
	center_pad.add_theme_constant_override("margin_bottom", 10)
	_scroll.add_child(center_pad)

	_cards_row = HBoxContainer.new()
	_cards_row.name = "CardsRow"
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cards_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_cards_row.add_theme_constant_override("separation", int(CARD_SEP))
	center_pad.add_child(_cards_row)

	_right_btn = Button.new()
	_right_btn.name = "ModeNextBtn"
	_right_btn.text = ">"
	_right_btn.custom_minimum_size = Vector2(40, 92)
	_right_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_right_btn.focus_mode = Control.FOCUS_NONE
	UiThemeBuilder.style_button(_right_btn, Color(0.10, 0.24, 0.38, 0.90), Color(0.75, 0.92, 1.0, 0.72), 26, 16, 6, 6)
	UiThemeBuilder.attach_juicy_button(_right_btn)
	_right_btn.pressed.connect(func() -> void: _step_mode(1))
	add_child(_right_btn)


func _rebuild_cards() -> void:
	for c in _cards_row.get_children():
		c.queue_free()
	_cards_by_id.clear()
	_card_order.clear()

	if SaveManager == null:
		return

	_selected_id = SaveManager.get_selected_mode_id()
	for mode_data in SaveManager.GAME_MODES:
		var mid := str(mode_data.get("id", "classic"))
		_card_order.append(mid)
		var card_info := _create_mode_card(mode_data)
		_cards_by_id[mid] = card_info
		_cards_row.add_child(card_info["root"])

	refresh_cards()


func _create_mode_card(mode_data: Dictionary) -> Dictionary:
	var mid := str(mode_data.get("id", "classic"))
	var accent: Color = mode_data.get("accent", Color(0.14, 0.72, 0.38))
	var border: Color = mode_data.get("border", Color(0.08, 0.44, 0.22))
	var card_name := str(mode_data.get("card_name", mode_data.get("name", "Classic")))
	var tag_text := str(mode_data.get("tag", "Arcade"))
	var preview_path := str(mode_data.get("preview_path", ""))

	var card := PanelContainer.new()
	card.name = "ModeCard_" + mid
	card.custom_minimum_size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(ev: InputEvent) -> void: _on_card_gui_input(mid, ev))
	card.mouse_entered.connect(func() -> void:
		_hovered_id = mid
		refresh_cards()
	)
	card.mouse_exited.connect(func() -> void:
		if _hovered_id == mid:
			_hovered_id = ""
		if _pressed_id == mid:
			_pressed_id = ""
		refresh_cards()
	)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	# Rounded thumbnail frame using CLIP_CHILDREN_AND_DRAW (no custom shader needed)
	var thumb_frame := PanelContainer.new()
	thumb_frame.name = "ThumbFrame"
	thumb_frame.custom_minimum_size = Vector2(CARD_WIDTH - 14.0, THUMB_HEIGHT)
	thumb_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var thumb_sb := StyleBoxFlat.new()
	thumb_sb.bg_color = border.darkened(0.35)
	thumb_sb.set_corner_radius_all(13)
	thumb_frame.add_theme_stylebox_override("panel", thumb_sb)
	vbox.add_child(thumb_frame)

	var thumb_tex := TextureRect.new()
	thumb_tex.name = "ThumbArt"
	thumb_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thumb_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumb_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not preview_path.is_empty() and ResourceLoader.exists(preview_path):
		thumb_tex.texture = load(preview_path)
	thumb_frame.add_child(thumb_tex)

	# Overlay container inside the thumbnail for top-left Tag pill and top-right Active/Done badge
	var overlay_margin := MarginContainer.new()
	overlay_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_margin.add_theme_constant_override("margin_left", 6)
	overlay_margin.add_theme_constant_override("margin_right", 6)
	overlay_margin.add_theme_constant_override("margin_top", 5)
	overlay_margin.add_theme_constant_override("margin_bottom", 5)
	thumb_frame.add_child(overlay_margin)

	var overlay_top := HBoxContainer.new()
	overlay_top.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	overlay_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_top.add_theme_constant_override("separation", 4)
	overlay_margin.add_child(overlay_top)

	var tag_pill := PanelContainer.new()
	tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_sb := StyleBoxFlat.new()
	tag_sb.bg_color = Color(accent.r * 0.88, accent.g * 0.88, accent.b * 0.88, 0.94)
	tag_sb.border_color = Color(1.0, 1.0, 1.0, 0.72)
	tag_sb.set_border_width_all(1)
	tag_sb.set_corner_radius_all(9)
	tag_sb.content_margin_left = 7
	tag_sb.content_margin_right = 7
	tag_sb.content_margin_top = 2
	tag_sb.content_margin_bottom = 2
	tag_pill.add_theme_stylebox_override("panel", tag_sb)
	overlay_top.add_child(tag_pill)

	var tag_lbl := Label.new()
	tag_lbl.text = tag_text
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeBuilder.style_label_outlined(tag_lbl, 12, true, Color.WHITE, border.darkened(0.55), 2)
	tag_pill.add_child(tag_lbl)

	var tag_spacer := Control.new()
	tag_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_top.add_child(tag_spacer)

	var active_pill := PanelContainer.new()
	active_pill.name = "ActivePill"
	active_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var active_sb := StyleBoxFlat.new()
	active_sb.bg_color = Color(1.0, 0.86, 0.16, 0.98)
	active_sb.border_color = Color(1.0, 1.0, 1.0, 0.95)
	active_sb.set_border_width_all(2)
	active_sb.set_corner_radius_all(10)
	active_sb.content_margin_left = 6
	active_sb.content_margin_right = 6
	active_sb.content_margin_top = 1
	active_sb.content_margin_bottom = 1
	active_pill.add_theme_stylebox_override("panel", active_sb)
	overlay_top.add_child(active_pill)

	var active_lbl := Label.new()
	active_lbl.text = "ON"
	active_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeBuilder.style_label_outlined(active_lbl, 11, true, Color(0.24, 0.12, 0.02), Color.WHITE, 2)
	active_pill.add_child(active_lbl)

	# Title label
	var title_lbl := Label.new()
	title_lbl.name = "TitleLabel"
	title_lbl.text = card_name
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeBuilder.style_label_outlined(title_lbl, 21, true, Color.WHITE, border.darkened(0.55), 4)
	vbox.add_child(title_lbl)

	# Best Score readout row
	var best_pill := PanelContainer.new()
	best_pill.name = "BestPill"
	best_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	best_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var best_sb := StyleBoxFlat.new()
	best_sb.bg_color = Color(0.05, 0.12, 0.20, 0.62)
	best_sb.set_corner_radius_all(10)
	best_sb.content_margin_left = 10
	best_sb.content_margin_right = 10
	best_sb.content_margin_top = 2
	best_sb.content_margin_bottom = 2
	best_pill.add_theme_stylebox_override("panel", best_sb)
	vbox.add_child(best_pill)

	var best_lbl := Label.new()
	best_lbl.name = "BestLabel"
	best_lbl.text = "Best: 0"
	best_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	best_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeBuilder.style_label_outlined(best_lbl, 15, false, Color(1.0, 0.92, 0.44), Color(0.05, 0.12, 0.20, 0.90), 2)
	best_pill.add_child(best_lbl)

	return {
		"id": mid,
		"root": card,
		"thumb_tex": thumb_tex,
		"active_pill": active_pill,
		"active_lbl": active_lbl,
		"title_lbl": title_lbl,
		"best_lbl": best_lbl,
		"accent": accent,
		"border": border,
		"bounce": 0.0,
	}


func refresh_cards() -> void:
	if SaveManager == null:
		return
	_selected_id = SaveManager.get_selected_mode_id()
	for mid in _card_order:
		if not _cards_by_id.has(mid):
			continue
		var info: Dictionary = _cards_by_id[mid]
		var card: PanelContainer = info["root"]
		var active_pill: PanelContainer = info["active_pill"]
		var active_lbl: Label = info["active_lbl"]
		var best_lbl: Label = info["best_lbl"]
		var thumb_tex: TextureRect = info["thumb_tex"]
		var accent: Color = info["accent"]
		var border: Color = info["border"]
		var is_sel := (mid == _selected_id)
		var is_hov := (mid == _hovered_id)

		var best := SaveManager.get_mode_best(mid)
		if mid == "daily_challenge" and SaveManager.is_daily_challenge_completed_today():
			best_lbl.text = "Best: %d • DONE" % best
		else:
			best_lbl.text = "Best: %d" % best

		active_pill.visible = is_sel
		if is_sel:
			active_lbl.text = "ACTIVE"

		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(18)
		sb.content_margin_left = 7
		sb.content_margin_right = 7
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
		if is_sel:
			sb.bg_color = Color(accent.r * 0.46 + 0.06, accent.g * 0.46 + 0.06, accent.b * 0.46 + 0.08, 0.96)
			sb.border_color = Color(1.0, 0.98, 0.62, 1.0) if is_hov else Color(1.0, 0.94, 0.42, 1.0)
			sb.border_width_left = 4
			sb.border_width_right = 4
			sb.border_width_top = 4
			sb.border_width_bottom = 6
			sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.78 if is_hov else 0.65)
			sb.shadow_size = 15 if is_hov else 12
			sb.shadow_offset = Vector2(0, 4)
			thumb_tex.modulate = Color(1.10, 1.10, 1.10, 1.0) if is_hov else Color(1.06, 1.06, 1.06, 1.0)
		elif is_hov:
			sb.bg_color = Color(accent.r * 0.24 + 0.06, accent.g * 0.24 + 0.12, accent.b * 0.24 + 0.20, 0.92)
			sb.border_color = accent.lerp(Color.WHITE, 0.42)
			sb.border_width_left = 3
			sb.border_width_right = 3
			sb.border_width_top = 3
			sb.border_width_bottom = 5
			sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.48)
			sb.shadow_size = 10
			sb.shadow_offset = Vector2(0, 4)
			thumb_tex.modulate = Color(1.02, 1.04, 1.06, 1.0)
		else:
			sb.bg_color = Color(0.06, 0.14, 0.24, 0.84)
			sb.border_color = Color(accent.r, accent.g, accent.b, 0.68)
			sb.border_width_left = 2
			sb.border_width_right = 2
			sb.border_width_top = 2
			sb.border_width_bottom = 4
			sb.shadow_color = Color(0.03, 0.08, 0.14, 0.36)
			sb.shadow_size = 6
			sb.shadow_offset = Vector2(0, 3)
			thumb_tex.modulate = Color(0.84, 0.88, 0.94, 0.94)
		card.add_theme_stylebox_override("panel", sb)


func _update_responsive_layout() -> void:
	var vp_w := get_viewport_rect().size.x
	var total_cards_w := float(_card_order.size()) * CARD_WIDTH + maxf(0.0, float(_card_order.size() - 1)) * CARD_SEP + 24.0
	var avail_w := vp_w - 32.0
	var needs_scroll := total_cards_w > avail_w
	if _left_btn != null:
		_left_btn.visible = needs_scroll
	if _right_btn != null:
		_right_btn.visible = needs_scroll
	if _scroll != null:
		if needs_scroll:
			_scroll.custom_minimum_size = Vector2(maxf(320.0, avail_w - 92.0), CARD_HEIGHT + 18.0)
			_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			_scroll.custom_minimum_size = Vector2(total_cards_w, CARD_HEIGHT + 18.0)
			_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _step_mode(delta_idx: int) -> void:
	if _card_order.is_empty():
		return
	var idx := _card_order.find(_selected_id)
	if idx < 0:
		idx = 0
	var next_idx := wrapi(idx + delta_idx, 0, _card_order.size())
	_select_mode(_card_order[next_idx])


func _select_mode(mid: String) -> void:
	if AudioManager != null:
		AudioManager.play_button()
	var changed := (mid != _selected_id)
	_selected_id = mid
	if SaveManager != null and SaveManager.get_selected_mode_id() != mid:
		SaveManager.set_selected_mode_id(mid)
	refresh_cards()
	_play_card_bounce(mid)
	scroll_to_selected(true)
	if changed:
		mode_selected.emit(mid)
	else:
		# Still emit so main menu can give tactile feedback even on re-tap
		mode_selected.emit(mid)


func _play_card_bounce(mid: String) -> void:
	if not _cards_by_id.has(mid):
		return
	var card: PanelContainer = _cards_by_id[mid]["root"]
	if not is_instance_valid(card):
		return
	card.pivot_offset = card.size * 0.5
	var tw := create_tween()
	tw.tween_property(card, "scale", Vector2(0.92, 0.90), 0.06).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2(1.09, 1.09), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2(1.04, 1.04), 0.12).set_ease(Tween.EASE_OUT)


func scroll_to_selected(animate: bool = true) -> void:
	if _scroll == null or not _cards_by_id.has(_selected_id):
		return
	var idx := _card_order.find(_selected_id)
	if idx < 0:
		return
	var card_center_x := 8.0 + float(idx) * (CARD_WIDTH + CARD_SEP) + CARD_WIDTH * 0.5
	var view_w := _scroll.size.x
	if view_w <= 10.0:
		view_w = _scroll.custom_minimum_size.x
	var content_w := 16.0 + float(_card_order.size()) * CARD_WIDTH + maxf(0.0, float(_card_order.size() - 1)) * CARD_SEP
	var max_scroll := maxf(0.0, content_w - view_w)
	var target_x := clampf(card_center_x - view_w * 0.5, 0.0, max_scroll)
	if not animate:
		_scroll.scroll_horizontal = int(round(target_x))
		return
	if _scroll_tween != null and _scroll_tween.is_valid():
		_scroll_tween.kill()
	_scroll_tween = create_tween()
	_scroll_tween.tween_property(_scroll, "scroll_horizontal", int(round(target_x)), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_scroll_gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_dragging = true
				_drag_moved = false
				_drag_start_x = mb.global_position.x
				_drag_start_scroll = float(_scroll.scroll_horizontal)
			else:
				_is_dragging = false
	elif ev is InputEventMouseMotion and _is_dragging:
		var mm := ev as InputEventMouseMotion
		var dx := _drag_start_x - mm.global_position.x
		if absf(dx) > 10.0:
			_drag_moved = true
		if _drag_moved:
			_scroll.scroll_horizontal = int(round(maxf(0.0, _drag_start_scroll + dx)))


func _on_card_gui_input(mid: String, ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_dragging = true
				_drag_moved = false
				_pressed_id = mid
				_drag_start_x = mb.global_position.x
				_drag_start_scroll = float(_scroll.scroll_horizontal)
			else:
				var was_drag := _drag_moved
				_is_dragging = false
				_drag_moved = false
				_pressed_id = ""
				if not was_drag:
					_select_mode(mid)
					get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and _is_dragging:
		var mm := ev as InputEventMouseMotion
		var dx := _drag_start_x - mm.global_position.x
		if absf(dx) > 12.0:
			_drag_moved = true
			_pressed_id = ""
		if _drag_moved:
			_scroll.scroll_horizontal = int(round(maxf(0.0, _drag_start_scroll + dx)))
	elif ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed:
			_pressed_id = mid
			_select_mode(mid)
			get_viewport().set_input_as_handled()
		elif _pressed_id == mid:
			_pressed_id = ""


func _process(delta: float) -> void:
	_anim_time += delta
	for mid in _card_order:
		if not _cards_by_id.has(mid):
			continue
		var card: PanelContainer = _cards_by_id[mid]["root"]
		if not is_instance_valid(card):
			continue
		card.pivot_offset = card.size * 0.5
		var target_scale := Vector2(0.96, 0.96)
		if mid == _pressed_id:
			target_scale = Vector2(0.94, 0.92)
		elif mid == _selected_id:
			var base_pulse := 1.055 if mid == _hovered_id else 1.035
			var pulse := base_pulse + sin(_anim_time * 3.0) * 0.014
			target_scale = Vector2(pulse, pulse)
		elif mid == _hovered_id:
			target_scale = Vector2(1.025, 1.025)
		var speed := 16.0 if mid == _pressed_id else 11.0
		card.scale = card.scale.lerp(target_scale, minf(1.0, delta * speed))
