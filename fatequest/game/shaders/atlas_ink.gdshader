shader_type canvas_item;

// Keep the engraving and let the sea show through its unprinted paper.
void fragment() {
	vec2 edge = min(UV, vec2(1.0) - UV);
	float margin = smoothstep(.04, .14, min(edge.x, edge.y));
	margin *= 1.0 - smoothstep(.43,.62,length(UV-vec2(.5)));
	float pigment = 1.0 - smoothstep(.50, .81, dot(COLOR.rgb, vec3(.30,.59,.11)));
	COLOR = vec4(mix(COLOR.rgb,vec3(.12,.25,.27),.20), COLOR.a*margin*pigment);
}
