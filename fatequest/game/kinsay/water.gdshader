shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float dusk = 0.;
uniform vec3 sun_dir;
uniform sampler2D reflection : filter_linear, repeat_disable;
varying vec3 w;
void vertex(){
	w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float hash(vec2 p){
	vec3 p3=fract(vec3(p.xyx)*.1031);
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float n(vec2 p){
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	vec2 i=floor(p);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
void fragment(){
	vec2 p=w.xz * vec2(1.7,6.);
	float v = n(p+vec2(TIME*.4,TIME*.52)) + n(p*2.3-vec2(TIME*.5,TIME*.97))*.52;
	vec2 uv = vec2(SCREEN_UV.x, 1.-SCREEN_UV.y) + vec2(.007,.025)*(v-.79);
	vec3 mirror=texture(reflection,uv).rgb;
	float fresnel=pow(clamp(1.-abs(dot(VIEW,NORMAL)),0.,1.),2.);
	vec3 base=mix(vec3(.112,.301,.281),vec3(.091,.21,.31),dusk);
	vec3 col=mix(base,mirror,.39+.49*fresnel);
	col+=vec3(.035,.07,.07)*(v-.4);
	col+=vec3(.7,.7,.49)*smoothstep(1.17,1.3,v)*(.16+.45*fresnel);
	float edge = min(4.5-abs(w.z), 20.)+max(0.,-w.x-26.);
	if(w.x < -26.) edge=length(vec2(min(0.,-edge),max(0.,-w.x-26.)));
	col+=vec3(.35,.39,.33)*(1.-smoothstep(.02,.16,edge+v*.12));
	vec2 sight=normalize(w.xz-CAMERA_POSITION_WORLD.xz);
	float alignment=max(0.,dot(sight,normalize(sun_dir.xz)));
	float lane=pow(alignment,48.) * smoothstep(0.,.72,fresnel);
	col+=vec3(1.,.58,.19)*dusk*lane*(.21+smoothstep(.85,1.16,v)*1.35);
	ALBEDO=col;
}
