shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D reflection : source_color,filter_linear,repeat_disable;
varying vec2 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 vec2 w=vec2(sin(p.y*13.+TIME*2.+sin(p.x*3.)),sin(p.y*16.+sin(4.*p.x+TIME)+TIME*1.2));
 w+=.5*vec2(sin(p.y*32.+p.x*6.+TIME),cos(p.y*28.+p.x*4.+TIME));
 vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
 vec3 sky=texture(reflection,uv+w*vec2(.0015,.0025)).rgb;
 float f=pow(1.-abs(dot(NORMAL,VIEW)),4.);
 ALBEDO=mix(vec3(.046,.085,.072),sky,.13+.47*f)+.009*w.y;
}
