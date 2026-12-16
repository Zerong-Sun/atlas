shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	float r=length(2.*(UV-.5));
	ALBEDO = vec3(.095,.05,.026);
	ALPHA = .46*pow(1.-smoothstep(.05,1.,r),1.75);
}
