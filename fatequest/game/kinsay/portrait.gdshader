shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;
// The Compatibility renderer supplies OpenGL NDC depth. Keep only the
// conversation distance sharp. Near pillars cannot bleed into the face.
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float focus = 1.4;
void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment(){
	float z=texture(depth_tex,SCREEN_UV).r;
	// Invert the reversed depth curve using the camera near/far ratio.
	float d=.055/max(.00001,z+(1.-z)*(.055/165.));
	float blur=smoothstep(focus+.35,focus+4.35,d);
	vec3 sum=texture(scene,SCREEN_UV).rgb*2.;
	for(int i=0;i<16;i++){
		float a=2.39996*float(i);
		vec2 offset=vec2(cos(a),sin(a))*sqrt(float(i)+.5)*blur*1.02/VIEWPORT_SIZE;
		sum+=texture(scene,SCREEN_UV+offset).rgb;
	}
	ALBEDO=sum/18.;
}
