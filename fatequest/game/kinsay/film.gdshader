shader_type canvas_item;
render_mode unshaded;
// A narrow diffusion halo around hot paper lamps and sunlit surfaces.
// This pass only affects the 3D window. Type stays sharp above it.
uniform float dusk = 0.;
void fragment(){
	vec3 c = texture(TEXTURE,UV).rgb;
	vec2 step_uv = TEXTURE_PIXEL_SIZE*5.;
	vec3 sum=vec3(0.);
	for(int i=0; i<8; i++){
		float a = float(i)*.785398;
		vec2 dir = vec2(cos(a),sin(a));
		vec3 b=texture(TEXTURE,UV+dir*step_uv).rgb;
		sum+=b*smoothstep(.76,1.,b.r)*smoothstep(.1,.62,b.g);
	}
	c+=sum*(.005+dusk*.009);
	vec2 d=(UV-.5)*vec2(1.1,1.0);
	float vignette=1.-.29*dot(d,d);
	c=(c-.4)*1.078+.397;
	c=mix(vec3(dot(c,vec3(.22,.71,.07))),c,.87);
	c=mix(c,vec3(.064,.112,.143),.085*(1.-smoothstep(.0,.41,c.g)));
	COLOR=vec4(c*vignette,1.);
}
