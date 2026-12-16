shader_type sky;
uniform float dusk : hint_range(0.0,1.0);
uniform vec3 sun_dir;
uniform sampler2D spring : repeat_enable, filter_linear;
uniform sampler2D evening : repeat_enable, filter_linear;
void sky(){
	vec3 d=normalize(EYEDIR);
	float bearing=atan(d.z,d.x)-atan(sun_dir.z,sun_dir.x);
	float h=asin(clamp(d.y,-1.,1.))/PI;
	// Align the two panorama suns with the light casting the long street shadows.
	vec3 day=texture(spring,vec2(.5947+bearing/TAU,clamp(.5-h,.002,.49))).rgb;
	vec3 late=texture(evening,vec2(.5996+bearing/TAU,clamp(.544-h,.002,.49))).rgb;
	vec3 e=mix(day*3.25,late*vec3(1.01,.68,.60),dusk);
	vec3 mapped=pow(e/(e+vec3(1.)),vec3(.47));
	float sun=max(0.,dot(d,normalize(sun_dir)));
	vec3 haze=mix(vec3(.86,.865,.84),vec3(.97,.632,.418),dusk);
	vec3 col=mix(haze,mapped,smoothstep(-.07,.29,d.y));
	col+=vec3(.31,.198,.09)*pow(sun,64.)+vec3(.66,.6,.52)*smoothstep(.99973,.99984,sun);
	COLOR=col;
}
