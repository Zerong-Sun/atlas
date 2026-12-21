shader_type canvas_item;

// Smooth small pigment variations in the scenery only. Preserve silhouettes.
varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE * 0.85;
	vec4 src = texture(TEXTURE, UV);
	vec3 near_color = (texture(TEXTURE, UV + d).rgb + texture(TEXTURE, UV - d).rgb
		+ texture(TEXTURE, UV + vec2(d.x, -d.y)).rgb
		+ texture(TEXTURE, UV + vec2(-d.x, d.y)).rgb) * 0.25;
	float edge = length(src.rgb - near_color);
	vec3 color = mix(src.rgb, near_color, 0.64 * (1.0 - smoothstep(0.09, 0.31, edge)));
	float value = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(vec3(value), color, 0.85) * vec3(0.97, 0.995, 1.025);
	COLOR = vec4(color, src.a) * tint;
}
