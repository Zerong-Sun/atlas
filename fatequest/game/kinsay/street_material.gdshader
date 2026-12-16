shader_type spatial;
render_mode cull_disabled;
uniform float dusk = 0.;
uniform sampler2D paper : repeat_enable, filter_linear_mipmap;
uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arm : repeat_enable, filter_linear_mipmap;
// 0 timber and trim, 1 paving, 2 masonry, 3 limewash, 4 tile
uniform int surface_type = 0;
varying vec3 p;
varying vec3 axis;
varying flat float upright;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	upright=step(max(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz)),length(MODEL_MATRIX[1].xyz));
}
void fragment(){
	vec3 tint=COLOR.rgb;
	vec3 a=abs(axis);
	bool top=a.y>.66;
	vec3 u=top||a.z>a.x?vec3(1.,0.,0.):vec3(0.,0.,1.);
	vec3 v=top?vec3(0.,0.,1.):vec3(0.,1.,0.);
	if(surface_type==0 && upright>.5 && !top){vec3 tmp=u;u=v;v=tmp;}
	vec2 q=vec2(dot(p,u),dot(p,v));
	float variegation=texture(paper,q*.12).r-.5;
	vec2 uv=q;
	if(surface_type==0){uv*=vec2(.62,1.52);}
	else if(surface_type==1){uv/=3.2;}
	else if(surface_type==2){uv/=2.6;}
	else if(surface_type==3){uv/=2.45;}
	else {uv/=3.7;}
	vec3 scan=texture(albedo_tex,uv).rgb;
	vec3 detail=texture(relief,uv).xyz*2.-1.;
	float ao=1.;
	float rough=.86;
	vec3 c;
	float panes=1.-smoothstep(.01,.045,distance(tint,vec3(.918,.69,.424)));
	if(surface_type==1 || surface_type==2){
		vec2 ar=texture(arm,uv).rg;
		ao=mix(.34,1.,ar.r);
		rough=clamp(ar.g,.32,.96);
		c=scan*(surface_type==1?vec3(.91,.98,1.03):vec3(.76,.78,.77))*tint;
		float wet=1.-smoothstep(-.57,.21,p.y+variegation*.4);
		float bank=1.-smoothstep(4.46,5.47,abs(p.z)+variegation*.65);
		if(abs(p.z)>4.4 || surface_type==2){
			ao*=1.-.31*wet-.12*bank;
			rough*=1.-.41*wet-.24*bank;
		}
		if(surface_type==1){
			float eaves=smoothstep(11.4,14.,abs(p.z));
			ao*=1.-.28*eaves;
		}
	}else if(surface_type==3){
		c=scan*vec3(1.07,1.1,1.19)*tint;
		ao=.77+.23*smoothstep(.0,.89,p.y+variegation*.46);
		ao*=.78+.22*smoothstep(.0,.92,3.1-mod(p.y,3.1));
	}else if(surface_type==4){
		c=scan*vec3(.44,.52,.61);
		rough=.59;
	}else{
		c=tint*mix(vec3(1.),scan*vec3(1.48,1.52,1.56),.8);
		c=mix(c,vec3(.47,.388,.285),panes);
		ao=mix(.71,1.,smoothstep(.0,.72,p.y+variegation*.22));
		rough=.78;
	}
	vec3 bump=u*detail.x+v*detail.y;
	vec3 n=normalize(axis+(bump-axis*dot(axis,bump))*(surface_type==0?.46:.8));
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz)*(FRONT_FACING?1.:-1.);
	ALBEDO=c*ao*(.97+variegation*.29);
	EMISSION=panes*vec3(.76,.379,.105)*dusk;
	ROUGHNESS=rough;
	SPECULAR=.28;
}
