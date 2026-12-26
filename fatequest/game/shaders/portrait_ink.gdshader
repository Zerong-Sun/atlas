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
	float light = dot(normalize(NORMAL),normalize(vec3(-.42,.51,.83)));
	ALBEDO = wash * (.915 + .108 * light);
}
