shader_type canvas_item;
// Pink neon path for Line2D. Needs a texture on the Line2D (any) so UVs are generated:
// with texture_mode = STRETCH, UV.x runs along the whole line (0 -> 1) and UV.y across it.

uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.98, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.33, 0.78, 1.0);
uniform vec4 band_color : source_color = vec4(1.0, 0.2, 0.7, 1.0);
uniform float core_width : hint_range(0.0, 1.0) = 0.3;
uniform float pulse_speed = 4.0;
// Win sweep: a bright wave travelling along the line. Negative = off.
uniform float sweep = -1.0;
uniform vec4 sweep_color : source_color = vec4(1.0, 0.95, 0.55, 1.0);

void fragment() {
	float d = abs(UV.y - 0.5) * 2.0;            // 0 at the centre, 1 at the edge
	float pulse = 0.85 + 0.15 * sin(TIME * pulse_speed - UV.x * 12.0);
	float glow = pow(clamp(1.0 - d, 0.0, 1.0), 0.9) * pulse;
	float core = 1.0 - smoothstep(core_width * 0.55, core_width, d);
	float band = 1.0 - smoothstep(core_width, core_width + 0.25, d);
	vec3 rgb = mix(glow_color.rgb, band_color.rgb, band);
	vec4 col = vec4(rgb, glow_color.a * max(glow, band));
	col = mix(col, core_color, core);
	if (sweep >= 0.0) {
		float wave = exp(-pow((UV.x - sweep) * 9.0, 2.0));
		col.rgb = mix(col.rgb, sweep_color.rgb, wave * 0.85);
		col.a = max(col.a, wave * (1.0 - d * 0.6));
	}
	COLOR = col;
}
