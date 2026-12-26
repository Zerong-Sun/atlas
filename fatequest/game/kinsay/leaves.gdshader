shader_type spatial;
render_mode cull_disabled, specular_disabled;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float swish=sin(TIME*1.19+p.x*.65+p.z*.89);
	VERTEX.x += .03*swish*(1.+.46*cos(p.y*2.7+TIME));
	VERTEX.z += .019*cos(TIME+p.x);
	// Soft canopy normals keep the two faces of each thin leaf softly lit.
	NORMAL = normalize(mix(NORMAL,vec3(.08,1.,.12),.68));
}
void fragment(){
	// The canopy can overhang the quay. Keep near leaves out of the lens.
	if(length(VERTEX) < 2.12) discard;
	vec3 c=pow(max(COLOR.rgb,vec3(.002)),vec3(.455));
	ALBEDO=c;
	EMISSION=.14*c;
}
