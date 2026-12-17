class_name UiThemeBuilder
extends RefCounted
## Builds glossy mobile arcade fonts and StyleBoxFlat components.

const DISPLAY_FONT_PATH := "res://assets/fonts/LilitaOne-Regular.ttf"
const BODY_FONT_PATH := "res://assets/fonts/VarelaRound-Regular.ttf"
const SYMBOLS_FALLBACK_PATH := "res://assets/fonts/NotoSansSymbols2-Regular.ttf"
const EMOJI_FALLBACK_PATH := "res://assets/fonts/NotoEmoji-Regular.ttf"

static var _display_font: FontVariation
static var _body_font: FontVariation


static func get_display_font() -> FontVariation:
	if _display_font == null:
		_display_font = _make_font(DISPLAY_FONT_PATH)
	return _display_font


static func get_body_font() -> FontVariation:
	if _body_font == null:
		_body_font = _make_font(BODY_FONT_PATH)
	return _body_font


static func _make_font(ttf_path: String) -> FontVariation:
	var fv := FontVariation.new()
	if ResourceLoader.exists(ttf_path):
		fv.base_font = load(ttf_path)
	var fallbacks: Array[Font] = []
	if ResourceLoader.exists(SYMBOLS_FALLBACK_PATH):
		fallbacks.append(load(SYMBOLS_FALLBACK_PATH))
	if ResourceLoader.exists(EMOJI_FALLBACK_PATH):
		fallbacks.append(load(EMOJI_FALLBACK_PATH))
	fv.fallbacks = fallbacks
	return fv


static func make_pill_style(
	bg_color: Color,
	border_color: Color,
	corner_radius: int = 22,
	border_width: int = 3,
	pad_x: int = 18,
	pad_y: int = 10,
	shadow_size: int = 6
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.border_width_left = border_width
	sb.border_width_right = border_width
	sb.border_width_top = border_width
	sb.border_width_bottom = border_width + 3
	sb.corner_radius_top_left = corner_radius
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_left = corner_radius
	sb.corner_radius_bottom_right = corner_radius
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.05, 0.12, 0.18, 0.35)
	sb.shadow_size = shadow_size
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func style_button(
	btn: Button,
	base_color: Color,
	border_color: Color,
	font_size: int = 34,
	corner_radius: int = 26,
	pad_x: int = 24,
	pad_y: int = 16
) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", get_display_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.92))
	btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.95, 0.98))
	btn.add_theme_color_override("font_disabled_color", Color(0.92, 0.95, 0.98, 0.92))
	btn.add_theme_constant_override("outline_size", 5)
	btn.add_theme_color_override("font_outline_color", border_color.darkened(0.45))

	var normal := make_pill_style(base_color, border_color, corner_radius, 3, pad_x, pad_y, 8)
	var hover := make_pill_style(base_color.lightened(0.13), border_color.lerp(Color.WHITE, 0.35), corner_radius, 3, pad_x, pad_y, 12)
	hover.shadow_color = Color(base_color.r, base_color.g, base_color.b, 0.44)
	var pressed := make_pill_style(base_color.darkened(0.14), border_color, corner_radius, 2, pad_x, pad_y + 2, 2)
	pressed.border_width_bottom = 2
	pressed.shadow_offset = Vector2(0, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", make_pill_style(Color(0.55, 0.6, 0.65), Color(0.35, 0.4, 0.45), corner_radius, 2, pad_x, pad_y, 2))


static func style_card(panel: PanelContainer, bg_color: Color = Color(0.99, 0.97, 0.91, 0.97), border_color: Color = Color(0.86, 0.63, 0.24)) -> void:
	var sb := make_pill_style(bg_color, border_color, 28, 4, 24, 22, 14)
	panel.add_theme_stylebox_override("panel", sb)


static func style_hud_badge(panel: PanelContainer) -> void:
	var sb := make_pill_style(Color(0.08, 0.2, 0.32, 0.76), Color(1.0, 1.0, 1.0, 0.50), 24, 2, 16, 10, 4)
	sb.border_width_bottom = 3
	panel.add_theme_stylebox_override("panel", sb)


static func style_label_outlined(label: Label, font_size: int, use_display: bool = true, color: Color = Color.WHITE, outline_color: Color = Color(0.07, 0.14, 0.22, 0.9), outline_size: int = 5) -> void:
	label.add_theme_font_override("font", get_display_font() if use_display else get_body_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", outline_size)
	label.add_theme_color_override("font_outline_color", outline_color)


static func attach_juicy_button(btn: BaseButton) -> void:
	if btn == null or btn.has_meta("_juicy_wired"):
		return
	btn.set_meta("_juicy_wired", true)
	btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(btn, "scale", Vector2(1.04, 1.04), 0.09).set_ease(Tween.EASE_OUT)
	)
	btn.mouse_exited.connect(func() -> void:
		if not is_instance_valid(btn):
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.10).set_ease(Tween.EASE_OUT)
	)
	btn.button_down.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(btn, "scale", Vector2(1.06, 0.91), 0.07).set_ease(Tween.EASE_OUT)
	)
	btn.button_up.connect(func() -> void:
		if not is_instance_valid(btn):
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


static func animate_card_pop(ctrl: Control, index: int = 0) -> void:
	if ctrl == null:
		return
	ctrl.modulate.a = 0.0
	ctrl.scale = Vector2(0.90, 0.90)
	var delay := minf(float(index) * 0.03, 0.24)
	ctrl.call_deferred("set", "pivot_offset", ctrl.size * 0.5)
	var tw := ctrl.create_tween()
	tw.set_ignore_time_scale(true)
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ctrl):
			ctrl.pivot_offset = ctrl.size * 0.5
	)
	tw.set_parallel(true)
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func pulse_control(ctrl: Control, peak_scale: float = 1.18, flash_color: Color = Color(1.0, 0.96, 0.68, 1.0)) -> void:
	if ctrl == null:
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := ctrl.create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_parallel(true)
	tw.tween_property(ctrl, "scale", Vector2(peak_scale, peak_scale), 0.10).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "modulate", flash_color, 0.10)
	tw.chain().set_parallel(true)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "modulate", Color.WHITE, 0.18)

