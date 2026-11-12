class_name AbilityHudButton
extends Control
## Shared circular mobile-friendly HUD ability button with radial active/cooldown rings,
## state styling (READY, ACTIVE, COOLDOWN, USED), pulsing glow, and touch/click handling.

signal activated

const BUTTON_RADIUS := 64.0
const BUTTON_CENTER := Vector2(82.0, 78.0)

var _state: int = Bird.AbilityState.UNAVAILABLE
var _ability_type: String = "PASSIVE"
var _ability_name: String = ""
var _status_label: String = ""
var _accent_color: Color = Color(0.22, 0.78, 0.76)
var _progress: float = 1.0
var _is_clickable: bool = false
var _icon_tex: Texture2D
var _pulse_time: float = 0.0
var _pressed_scale: float = 1.0
var _hovered: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(164.0, 184.0)
	size = custom_minimum_size
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func() -> void:
		_hovered = true
		queue_redraw()
	)
	mouse_exited.connect(func() -> void:
		_hovered = false
		queue_redraw()
	)


func update_state(info: Dictionary) -> void:
	_state = int(info.get("state", Bird.AbilityState.UNAVAILABLE))
	_ability_type = str(info.get("ability_type", "PASSIVE"))
	_ability_name = str(info.get("ability_name", ""))
	_status_label = str(info.get("status_label", ""))
	_accent_color = info.get("accent_color", Color(0.22, 0.78, 0.76))
	_progress = clampf(float(info.get("progress", 1.0)), 0.0, 1.0)
	_is_clickable = bool(info.get("is_clickable", false))

	var icon_path := str(info.get("icon_path", ""))
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var loaded := load(icon_path)
		if loaded is Texture2D:
			_icon_tex = loaded

	visible = (_ability_type != "PASSIVE" and _state != Bird.AbilityState.UNAVAILABLE)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _is_clickable else Control.CURSOR_ARROW
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_time += delta
	if _pressed_scale < 1.0:
		_pressed_scale = move_toward(_pressed_scale, 1.0, delta * 3.5)
	if _state == Bird.AbilityState.READY or _state == Bird.AbilityState.ACTIVE or _state == Bird.AbilityState.ACTIVATING or _pressed_scale < 1.0:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not visible or not _is_clickable:
		return
	var triggered := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			triggered = true
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			triggered = true
	if triggered:
		_pressed_scale = 0.88
		accept_event()
		activated.emit()
		queue_redraw()


func _draw() -> void:
	if not visible:
		return

	var center := BUTTON_CENTER
	var pulse := 1.0
	if _state == Bird.AbilityState.READY and _ability_type == "ACTIVE":
		pulse = 1.0 + sin(_pulse_time * 4.5) * 0.045
	elif _state == Bird.AbilityState.ACTIVE or _state == Bird.AbilityState.ACTIVATING:
		pulse = 1.03 + sin(_pulse_time * 9.0) * 0.03
	if _hovered and _is_clickable:
		pulse *= 1.06

	var r := BUTTON_RADIUS * pulse * _pressed_scale

	# Outer glow halo when READY, ACTIVE, or hovered
	if _state == Bird.AbilityState.READY or _state == Bird.AbilityState.ACTIVE or _state == Bird.AbilityState.ACTIVATING:
		var glow_alpha := (0.34 if _hovered else 0.28) + 0.14 * sin(_pulse_time * 5.0)
		draw_circle(center, r + 11.0, Color(_accent_color.r, _accent_color.g, _accent_color.b, glow_alpha))

	# Drop shadow
	draw_circle(center + Vector2(0.0, 6.0), r + 1.5, Color(0.04, 0.10, 0.16, 0.44))

	# Base fill circle
	var bg_col := Color(0.10, 0.24, 0.36, 0.92)
	if _state == Bird.AbilityState.ACTIVE or _state == Bird.AbilityState.ACTIVATING:
		bg_col = _accent_color.darkened(0.28)
	elif _state == Bird.AbilityState.COOLDOWN or _state == Bird.AbilityState.USED:
		bg_col = Color(0.14, 0.18, 0.24, 0.90)
	if _hovered and _is_clickable:
		bg_col = bg_col.lightened(0.12)
	draw_circle(center, r, bg_col)

	# Bird icon centered inside the button (larger, crisper presence)
	if _icon_tex != null:
		var icon_sz := r * 1.56
		var icon_rect := Rect2(center - Vector2(icon_sz * 0.5, icon_sz * 0.5), Vector2(icon_sz, icon_sz))
		var tint := Color.WHITE
		if _state == Bird.AbilityState.COOLDOWN:
			tint = Color(0.45, 0.48, 0.52, 0.65)
		elif _state == Bird.AbilityState.USED:
			tint = Color(0.35, 0.35, 0.38, 0.55)
		draw_texture_rect(_icon_tex, icon_rect, false, tint)

	# Cooldown dark radial wipe overlay
	if _state == Bird.AbilityState.COOLDOWN:
		var rem_ratio := clampf(1.0 - _progress, 0.0, 1.0)
		_draw_radial_pie(center, r - 2.0, -PI * 0.5, -PI * 0.5 + TAU * rem_ratio, Color(0.04, 0.08, 0.14, 0.64))

	# Rim ring + radial timer arc
	var rim_bg := Color(1.0, 1.0, 1.0, 0.28)
	draw_arc(center, r, 0.0, TAU, 48, rim_bg, 5.5, true)

	if _state == Bird.AbilityState.READY:
		var ready_rim := Color.WHITE if _hovered else _accent_color.lightened(0.22)
		draw_arc(center, r, 0.0, TAU, 48, ready_rim, 7.0, true)
	elif _state == Bird.AbilityState.ACTIVE or _state == Bird.AbilityState.ACTIVATING or _state == Bird.AbilityState.ENDING:
		var sweep := TAU * _progress
		draw_arc(center, r, -PI * 0.5, -PI * 0.5 + sweep, 48, _accent_color.lightened(0.28), 8.0, true)
	elif _state == Bird.AbilityState.COOLDOWN:
		var sweep := TAU * _progress
		draw_arc(center, r, -PI * 0.5, -PI * 0.5 + sweep, 48, Color(0.68, 0.78, 0.88, 0.85), 5.5, true)
	elif _state == Bird.AbilityState.USED:
		draw_arc(center, r, 0.0, TAU, 48, Color(0.55, 0.36, 0.36, 0.75), 5.5, true)

	# Status / countdown text inside circle for COOLDOWN, ACTIVE, USED
	var font := UiThemeBuilder.get_display_font()
	if font != null:
		if _state == Bird.AbilityState.COOLDOWN or _state == Bird.AbilityState.ACTIVE or _state == Bird.AbilityState.ACTIVATING or _state == Bird.AbilityState.USED:
			var font_sz := 30 if _state == Bird.AbilityState.COOLDOWN else 25
			var text_pos := Vector2(center.x - 56.0, center.y + 10.0)
			draw_string_outline(font, text_pos, _status_label, HORIZONTAL_ALIGNMENT_CENTER, 112.0, font_sz, 5, Color(0.04, 0.08, 0.14, 0.96))
			var txt_col := Color(1.0, 0.96, 0.72) if _state == Bird.AbilityState.ACTIVE else (Color(0.85, 0.52, 0.52) if _state == Bird.AbilityState.USED else Color.WHITE)
			draw_string(font, text_pos, _status_label, HORIZONTAL_ALIGNMENT_CENTER, 112.0, font_sz, txt_col)

		# Ability label + key/tap hint underneath the circle
		var caption := _ability_name.to_upper()
		if _state == Bird.AbilityState.READY and _ability_type == "ACTIVE":
			var is_touch := DisplayServer.is_touchscreen_available()
			caption = ("TAP " if is_touch else "[E] ") + _ability_name.to_upper()
		elif _ability_type == "AUTO":
			caption = "AUTO" if _state != Bird.AbilityState.USED else "SPENT"
		var cap_y := center.y + BUTTON_RADIUS + 28.0
		draw_string_outline(font, Vector2(0.0, cap_y), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, 4, Color(0.04, 0.12, 0.20, 0.95))
		draw_string(font, Vector2(0.0, cap_y), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color.WHITE)


func _draw_radial_pie(center: Vector2, radius: float, start_ang: float, end_ang: float, color: Color) -> void:
	if absf(end_ang - start_ang) < 0.01:
		return
	var steps := 24
	var pts := PackedVector2Array()
	pts.append(center)
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var ang := lerpf(start_ang, end_ang, t)
		pts.append(center + Vector2(cos(ang) * radius, sin(ang) * radius))
	draw_colored_polygon(pts, color)
