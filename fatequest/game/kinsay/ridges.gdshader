shader_type spatial;
render_mode unshaded, cull_disabled;
// Across the lake, haze dominates individual twigs. Keep both sides of
// the ridgeline on one exposure even as the setting sun moves behind it.
uniform float dusk = 0.;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 base=COLOR.rgb;
	float distance_grade=smoothstep(54.,112.,length(world.xz));
	float valley=1.-smoothstep(-1.,9.,world.y);
	vec3 day=mix(base*vec3(.72,.77,.78),vec3(.65,.71,.72),.26*valley);
	vec3 twilight=mix(vec3(.195,.149,.177),vec3(.49,.366,.407),distance_grade);
	twilight+=.098*valley+.15*(base-vec3(.255,.356,.36));
	ALBEDO=mix(day,twilight,dusk);
}
