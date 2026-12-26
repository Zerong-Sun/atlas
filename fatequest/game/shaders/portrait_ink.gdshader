shader_type spatial;
render_mode unshaded, cull_back;

// The reference already includes painted highlights. Use the actual deformed
// normal for a weak grazing shadow without bleaching the ink or gilding.
uniform sampler2D pigment : source_color, filter_linear, repeat_disable;
void fragment() {
	vec2 dx = .24 * dFdx(UV);
	vec2 dy = .24 * dFdy(UV);
	vec3 wash = (texture(pigment,UV-dx-dy).rgb + texture(pigment,UV+dx-dy).rgb
			+ texture(pigment,UV-dx+dy).rgb + texture(pigment,UV+dx+dy).rgb)*.25;
	// Newly exposed cloth has its own colour, baked into the model.
	vec3 lining = COLOR.rgb;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	lining = 1.055*pow(lining,vec3(1./2.4))-.055;
	#endif
	lining = mix(lining,texture(pigment,UV2).rgb,.68);
	float tooth = fract(sin(dot(floor(UV*1100.),vec2(73.11,43.47)))*1177.4);
	wash = mix(lining*(.9+.2*tooth),wash,COLOR.a);
	float light = dot(normalize(NORMAL),normalize(vec3(-.42,.51,.83)));
	ALBEDO = wash * (.915 + .108 * light);
}
