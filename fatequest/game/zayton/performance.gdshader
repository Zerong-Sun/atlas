shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic;
uniform float beat = 0.0;
uniform bool singing = false;
varying float fabric;

mat2 pivot(float a) {
	return mat2(vec2(cos(a), sin(a)),vec2(-sin(a),cos(a)));
}

void vertex() {
	vec3 p = VERTEX;
	float side = sign(p.x);
	// The long hanging silk is joined to the skirt at the inner seam.
	// Move each hanging fold with its wrist, without rotating it above the hand.
	float edge = .145 + .30*max(0.,.22-p.y);
	float shoulder = smoothstep(edge,edge+.126,abs(p.x)) * smoothstep(-.51,-.32,p.y);
	float elbow = smoothstep(.245,.475,abs(p.x)) * shoulder;
	float phase = beat * 1.04719755;
	float breath = sin(phase*2.);
	float lag = clamp(.21-p.y,0.,.7);
	float lift = singing ? .04+.12*sin(phase*2.+side) : .40+.53*sin(phase+side*1.3-.85*lag);
	float reach = singing ? .80+.12*cos(phase+side) : .35+.34*cos(phase+side*1.7);
	vec2 joint=vec2(side*.158,.49);
	vec2 rest=vec2(p.x,max(p.y,.2));
	vec2 moved=joint+pivot(side*lift)*(rest-joint);
	p.xy+=(moved-rest)*shoulder;
	p.y+=elbow*(singing ? .095 : .052*breath);
	p.xz=vec2(joint.x,0.)+pivot(side*reach*shoulder)*(p.xz-vec2(joint.x,0.));
	p.x-=side*elbow*(singing ? .113 : .022);
	p.z+=lag*shoulder*.14*sin(phase*2.-lag*4.);
	float waist=smoothstep(-.41,.32,VERTEX.y);
	float tilt=waist*(singing ? .034 : .105)*sin(phase);
	p.xy=pivot(tilt)*p.xy;
	p.y+=.017*breath*waist;
	float twist=(singing ? .12 : .33)*cos(phase)*waist;
	twist+=smoothstep(.55,.75,VERTEX.y)*.2*sin(phase*2.);
	p.xz=pivot(twist)*p.xz;
	float hem=1.-smoothstep(-.89,-.18,VERTEX.y);
	p.xz*=1.+hem*(singing ? .02 : .14)*sin(phase*2.+p.y*4.+p.x*9.);
	if(singing) {
		float jaw=(1.-smoothstep(.014,.058,abs(VERTEX.y-.695)))*smoothstep(.04,.115,VERTEX.z);
		p.y-=jaw*.008*(.5+.5*sin(beat*8.37758));
	}
	NORMAL.xy=pivot(tilt+side*lift*shoulder)*NORMAL.xy;
	NORMAL.xz=pivot(twist+side*reach*shoulder)*NORMAL.xz;
	fabric=1.-smoothstep(.56,.69,VERTEX.y);
	VERTEX=p;
}
void fragment() {
	vec3 c=texture(pigment,UV).rgb;
	vec3 silk=singing ? vec3(.15,.39,.42) : vec3(.53,.145,.093);
	ALBEDO=c*mix(vec3(.97,.84,.74),silk,fabric);
	ROUGHNESS=.73;
	SPECULAR=.19;
}
