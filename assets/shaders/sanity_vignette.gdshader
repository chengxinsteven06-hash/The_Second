shader_type canvas_item;

// 理智暗角与轻微色偏 shader；理智 >= 70 或开启省电模式时关闭节点即可零开销。
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float sanity_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float time_sec = 0.0;

void fragment() {
	float madness = clamp((0.7 - sanity_ratio) / 0.7, 0.0, 1.0);
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered) * 1.4142;

	float shift = madness * 0.004 * (0.6 + 0.4 * sin(time_sec * 3.0));
	float r = texture(screen_texture, uv + vec2(shift, 0.0)).r;
	float g = texture(screen_texture, uv).g;
	float b = texture(screen_texture, uv - vec2(shift, 0.0)).b;
	vec3 col = vec3(r, g, b);

	float vignette = smoothstep(0.45, 1.15, dist) * madness * 0.75;
	vec3 abyss_tint = vec3(0.08, 0.02, 0.12);
	col = mix(col, abyss_tint, vignette);
	COLOR = vec4(col, 1.0);
}
