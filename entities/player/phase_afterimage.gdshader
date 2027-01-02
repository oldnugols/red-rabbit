shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.42, 0.36, 0.95, 0.42);
uniform vec4 rim_color : source_color = vec4(0.78, 0.86, 1.0, 1.0);
uniform float rim_power : hint_range(0.5, 8.0) = 2.2;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = tint.rgb;
	EMISSION = rim_color.rgb * rim * 1.35;
	ALPHA = clamp((tint.a + rim * 0.45) * fade, 0.0, 1.0);
}
