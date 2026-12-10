class_name LuckySpinWheel
extends Control
## Custom-drawn glossy 8-slice carnival Lucky Spin Wheel with blinking rim lights,
## smooth ease-out deceleration, ticking top pointer needle, and crisp slice labels.

signal slice_tick
signal spin_finished(slice_index: int)

const POINTER_ANGLE := -PI * 0.5  # Top 12 o'clock

var _wheel_angle: float = 0.0
var _is_spinning: bool = false
var _spin_elapsed: float = 0.0
var _spin_duration: float = 4.2
var _spin_start_angle: float = 0.0
var _spin_target_angle: float = 0.0
var _target_slice_index: int = 0
var _last_slice_under_pointer: int = -1
var _pointer_kick: float = 0.0
var _light_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func get_wheel_angle() -> float:
	return _wheel_angle


func set_wheel_angle(angle: float) -> void:
	_wheel_angle = fposmod(angle, TAU)
	queue_redraw()


func is_spinning() -> bool:
	return _is_spinning


func spin_to_slice(target_index: int) -> void:
	if _is_spinning:
		return
	var slices: Array = SaveManager.WHEEL_SLICES
	var count := maxi(1, slices.size())
	_target_slice_index = clampi(target_index, 0, count - 1)

	var slice_arc := TAU / float(count)
	# Slice i spans [i * slice_arc + _wheel_angle, (i + 1) * slice_arc + _wheel_angle].
	# We want center of target slice to land at POINTER_ANGLE (-PI/2) plus subtle natural jitter.
	var jitter := randf_range(-slice_arc * 0.28, slice_arc * 0.28)
	var desired_mod := fposmod(POINTER_ANGLE - (float(_target_slice_index) + 0.5) * slice_arc + jitter, TAU)
	var current_mod := fposmod(_wheel_angle, TAU)
	var delta_mod := fposmod(desired_mod - current_mod, TAU)
	if delta_mod < 0.25:
		delta_mod += TAU

	var full_turns := float(randi_range(5, 7)) * TAU
	_spin_start_angle = _wheel_angle
	_spin_target_angle = _wheel_angle + full_turns + delta_mod
	_spin_elapsed = 0.0
	_spin_duration = 4.1
	_is_spinning = true
	_last_slice_under_pointer = _get_slice_under_pointer(_wheel_angle)
	queue_redraw()


func _process(delta: float) -> void:
	_light_time += delta * (6.5 if _is_spinning else 2.2)
	if _pointer_kick > 0.0:
		_pointer_kick = maxf(0.0, _pointer_kick - delta * 8.5)

	if _is_spinning:
		_spin_elapsed += delta
		var t := clampf(_spin_elapsed / _spin_duration, 0.0, 1.0)
		# Smooth quintic ease-out for thrilling slow-down at the end
		var eased := 1.0 - pow(1.0 - t, 4.0)
		_wheel_angle = lerpf(_spin_start_angle, _spin_target_angle, eased)

		var cur_slice := _get_slice_under_pointer(_wheel_angle)
		if cur_slice != _last_slice_under_pointer:
			_last_slice_under_pointer = cur_slice
			_pointer_kick = 1.0
			slice_tick.emit()

		if t >= 1.0:
			_is_spinning = false
			_wheel_angle = fposmod(_spin_target_angle, TAU)
			spin_finished.emit(_target_slice_index)

	queue_redraw()


func _get_slice_under_pointer(angle: float) -> int:
	var count := maxi(1, SaveManager.WHEEL_SLICES.size())
	var slice_arc := TAU / float(count)
	var rel := fposmod(POINTER_ANGLE - angle, TAU)
	return int(floor(rel / slice_arc)) % count


func _draw() -> void:
	var center := size * 0.5
	var max_r := minf(size.x, size.y) * 0.46
	if max_r < 24.0:
		return

	var slices: Array = SaveManager.WHEEL_SLICES
	var count := slices.size()
	if count <= 0:
		return
	var slice_arc := TAU / float(count)

	# 1. Soft drop shadow beneath wheel
	draw_circle(center + Vector2(0.0, 8.0), max_r + 10.0, Color(0.06, 0.14, 0.24, 0.28))

	# 2. Outer golden carnival rim
	draw_circle(center, max_r + 10.0, Color(0.76, 0.44, 0.06))
	draw_circle(center, max_r + 6.0, Color(0.98, 0.78, 0.20))

	# 3. Blinking carnival lights around rim
	var bulb_count := 16
	var bulb_r := max_r + 3.0
	for b in range(bulb_count):
		var ba := (float(b) / float(bulb_count)) * TAU
		var bp := center + Vector2(cos(ba), sin(ba)) * bulb_r
		var is_lit := int(floor(_light_time)) % 2 == (b % 2)
		var b_col := Color(1.0, 0.98, 0.78) if is_lit else Color(0.86, 0.56, 0.12)
		draw_circle(bp, 4.2 if is_lit else 3.2, b_col)

	# 4. Draw each colorful wheel wedge
	var wheel_r := max_r - 5.0
	var font := UiThemeBuilder.get_display_font()
	var sub_font := UiThemeBuilder.get_body_font()
	var main_font_size := maxi(16, int(wheel_r * 0.175))
	var sub_font_size := maxi(11, int(wheel_r * 0.105))

	for i in range(count):
		var s: Dictionary = slices[i]
		var a0 := _wheel_angle + float(i) * slice_arc
		var a1 := a0 + slice_arc
		var col: Color = s.get("color", Color(0.2, 0.7, 0.95))

		var pts := PackedVector2Array()
		pts.append(center)
		var segs := 14
		for step in range(segs + 1):
			var ang := lerpf(a0, a1, float(step) / float(segs))
			pts.append(center + Vector2(cos(ang), sin(ang)) * wheel_r)
		draw_colored_polygon(pts, col)

		# Inner glossy wedge tint toward center
		var inner_pts := PackedVector2Array()
		inner_pts.append(center)
		for step in range(segs + 1):
			var ang := lerpf(a0, a1, float(step) / float(segs))
			inner_pts.append(center + Vector2(cos(ang), sin(ang)) * (wheel_r * 0.48))
		draw_colored_polygon(inner_pts, Color(1.0, 1.0, 1.0, 0.12))

	# 5. Crisp white dividers & peg pins
	for i in range(count):
		var a := _wheel_angle + float(i) * slice_arc
		var edge_pt := center + Vector2(cos(a), sin(a)) * wheel_r
		draw_line(center, edge_pt, Color(1.0, 1.0, 1.0, 0.92), 3.0, true)
		draw_circle(edge_pt, 5.0, Color(0.68, 0.36, 0.04))
		draw_circle(edge_pt, 3.2, Color(1.0, 0.95, 0.65))

	# 6. Draw slice labels oriented cleanly and auto-fitted inside each wedge
	for i in range(count):
		var s: Dictionary = slices[i]
		var mid_a := _wheel_angle + (float(i) + 0.5) * slice_arc
		var main_txt := str(s.get("label", ""))
		var sub_txt := str(s.get("sublabel", ""))

		var dir := Vector2(cos(mid_a), sin(mid_a))
		var main_r := wheel_r * 0.69
		var sub_r := wheel_r * 0.47
		var main_pos := center + dir * main_r
		var sub_pos := center + dir * sub_r

		# Compute max safe chord width at main_r & sub_r
		var max_main_w := 2.0 * main_r * sin(slice_arc * 0.42)
		var m_fs := main_font_size
		var m_size := font.get_string_size(main_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, m_fs)
		while m_size.x > max_main_w and m_fs > 11:
			m_fs -= 1
			m_size = font.get_string_size(main_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, m_fs)

		draw_set_transform(main_pos, mid_a + PI * 0.5, Vector2.ONE)
		var m_origin := Vector2(-m_size.x * 0.5, m_size.y * 0.25)
		draw_string_outline(font, m_origin, main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, m_fs, 4, Color(0.08, 0.12, 0.20, 0.92))
		draw_string(font, m_origin, main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, m_fs, Color.WHITE)

		var max_sub_w := 2.0 * sub_r * sin(slice_arc * 0.42)
		var s_fs := sub_font_size
		var s_size := sub_font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, s_fs)
		while s_size.x > max_sub_w and s_fs > 9:
			s_fs -= 1
			s_size = sub_font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, s_fs)

		draw_set_transform(sub_pos, mid_a + PI * 0.5, Vector2.ONE)
		var s_origin := Vector2(-s_size.x * 0.5, s_size.y * 0.25)
		draw_string_outline(sub_font, s_origin, sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs, 3, Color(0.08, 0.12, 0.20, 0.88))
		draw_string(sub_font, s_origin, sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs, Color(1.0, 0.98, 0.85))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 7. Inner border circle
	draw_arc(center, wheel_r, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.85), 3.0, true)

	# 8. Center glossy medallion hub
	var hub_r := wheel_r * 0.22
	draw_circle(center + Vector2(0.0, 3.0), hub_r + 3.0, Color(0.06, 0.12, 0.20, 0.35))
	draw_circle(center, hub_r + 3.0, Color(0.76, 0.42, 0.04))
	draw_circle(center, hub_r, Color(1.0, 0.82, 0.18))
	draw_circle(center, hub_r * 0.72, Color(0.96, 0.46, 0.12))
	var hub_txt := "SPIN"
	var hub_fs := maxi(14, int(hub_r * 0.62))
	var h_size := font.get_string_size(hub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, hub_fs)
	draw_string_outline(font, center + Vector2(-h_size.x * 0.5, h_size.y * 0.28), hub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hub_fs, 4, Color(0.32, 0.12, 0.02, 0.92))
	draw_string(font, center + Vector2(-h_size.x * 0.5, h_size.y * 0.28), hub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hub_fs, Color.WHITE)

	# 9. Top red-and-gold pointer needle (bounces gently on each tick!)
	var ptr_base := center + Vector2(0.0, -(max_r + 14.0))
	var kick_rot := -_pointer_kick * 0.24
	draw_set_transform(ptr_base, kick_rot, Vector2.ONE)
	var shadow_tri := PackedVector2Array([Vector2(-15.0, 2.0), Vector2(15.0, 2.0), Vector2(0.0, 36.0)])
	draw_colored_polygon(shadow_tri, Color(0.06, 0.10, 0.18, 0.35))
	var outer_tri := PackedVector2Array([Vector2(-16.0, -2.0), Vector2(16.0, -2.0), Vector2(0.0, 34.0)])
	draw_colored_polygon(outer_tri, Color(0.68, 0.12, 0.10))
	var inner_tri := PackedVector2Array([Vector2(-11.0, 1.0), Vector2(11.0, 1.0), Vector2(0.0, 27.0)])
	draw_colored_polygon(inner_tri, Color(0.98, 0.26, 0.22))
	draw_circle(Vector2(0.0, 2.0), 8.5, Color(1.0, 0.84, 0.20))
	draw_circle(Vector2(0.0, 2.0), 4.5, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
