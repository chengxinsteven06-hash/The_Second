shader_type canvas_item;

// 低开销黑暗奇幻调色 shader：轻微去饱和、压暗并向冷灰蓝偏移。
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float strength : hint_range(0.0, 1.0) = 0.35;
uniform float desaturation : hint_range(0.0, 1.0) = 0.25;
uniform vec3 shadow_tint : source_color = vec3(0.76, 0.80, 0.90);

void fragment() {
	vec4 col = texture(screen_texture, SCREEN_UV);
	float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	vec3 desaturated = mix(col.rgb, vec3(luma), desaturation);
	vec3 tinted = desaturated * mix(vec3(1.0), shadow_tint, 0.65);
	COLOR = vec4(mix(col.rgb, tinted, strength), col.a);
}
