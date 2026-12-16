shader_type spatial;
render_mode unshaded;
varying vec3 local;
void vertex(){
	local = VERTEX;
}
void fragment(){
	float light = clamp(dot(NORMAL,VIEW),0.,1.)*(1.-smoothstep(.03,.26,abs(local.y)));
	float rib = .93+.07*sin(local.y*183.);
	ALBEDO = mix(vec3(.67,.068,.015),vec3(1.,.63,.14),pow(light,1.54))*rib;
}
