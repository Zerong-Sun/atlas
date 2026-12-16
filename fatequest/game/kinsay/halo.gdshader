shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float dusk = 0.;
void vertex(){
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	float r=length(UV-.5)*2.;
	ALBEDO=vec3(1.,.4,.08);
	ALPHA=(.19+.05*sin(TIME*3.))*pow(1.-smoothstep(.05,1.,r),2.)*dusk;
}
