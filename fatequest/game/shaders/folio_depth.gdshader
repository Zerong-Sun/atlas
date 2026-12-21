shader_type canvas_item;
render_mode unshaded;

uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float depth : hint_range(0.0,1.0) = 1.0;

void fragment() {
	// The copy is made before the paper and type are drawn.
	vec3 soft = textureLod(behind, SCREEN_UV, 2.25 * depth).rgb;
	float vignette = smoothstep(0.20, 0.72, length(UV - 0.5));
	COLOR = vec4(mix(soft, COLOR.rgb, COLOR.a + 0.09 * vignette), depth);
}
