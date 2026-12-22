shader_type canvas_item;

// The pigment darkens from the heel of the palm to the fingertips.
// Only the red clay, never the wood, receives the wet highlight.
uniform float contact : hint_range(0,1) = 1.0;
void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float clay = smoothstep(.53,.72,UV.x) * smoothstep(.38,.68,1.0-base.g/max(.01,base.r));
	float press = smoothstep(.0,.21,contact-.71*(1.0-UV.y));
	vec3 clean = texture(TEXTURE,vec2(UV.x-.4,UV.y)).rgb;
	vec3 wet = mix(clean,base.rgb,press);
	wet += vec3(.21,.10,.04)*sin(press*3.14159);
	COLOR = vec4(mix(base.rgb,wet,clay),base.a);
}
