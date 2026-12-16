shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weave : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D threads : repeat_enable, filter_linear_mipmap;
uniform bool fabric = false;
varying vec3 local;
varying vec3 axis;
void vertex(){
	local=VERTEX;
	axis=abs(NORMAL);
}
void fragment(){
	vec3 dye=pow(max(COLOR.rgb,vec3(.001)),vec3(.455));
	vec2 q=axis.y>.7?local.xz:(axis.z>axis.x?local.xy:local.zy);
	vec3 cloth=texture(weave,q*2.3).rgb;
	float grain=dot(cloth,vec3(.32,.48,.2));
	float fold=.024*sin(q.x*178.+sin(q.y*35.)*1.5)+.046*sin(q.x*93.+1.7*cos(q.y*15.));
	vec2 fibre=texture(threads,q*2.3).rg-.5;
	ALBEDO=dye*(fabric?clamp(1.02+(grain-.84)*3.4+fold,.62,1.26):.92);
	if(fabric){NORMAL=normalize(NORMAL+vec3(fibre*.53,0.));}
	float edge=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	EMISSION=dye*(.055+edge*.075);
	ROUGHNESS=fabric?.91:.72;
	SPECULAR=fabric?.13:.24;
}
