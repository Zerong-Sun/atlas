shader_type canvas_item;

// Let the cut edge of the half-length portrait trail off into the scene wash.
void fragment() {
	float y = UV.y + .005*sin(156.*UV.x) + .003*sin(91.*UV.x);
	COLOR.a *= 1.-smoothstep(.865,.98,y);
}
