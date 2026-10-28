shader_type canvas_item;

uniform float edge_fade_uv : hint_range(0.0, 0.25) = 0.08;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float fade = 1.0;
	if (edge_fade_uv > 0.001) {
		float left_f = smoothstep(0.0, edge_fade_uv, UV.x);
		float right_f = smoothstep(1.0, 1.0 - edge_fade_uv, UV.x);
		fade = min(left_f, right_f);
	}
	tex.a *= fade;
	COLOR = tex * COLOR;
}
