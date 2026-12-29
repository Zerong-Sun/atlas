shader_type spatial;
render_mode cull_disabled;
uniform sampler2DArray pigment : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap,repeat_enable;
uniform sampler2D palette : filter_nearest,repeat_disable;
uniform sampler2D irradiance : filter_linear,repeat_disable;
uniform sampler2DArray upper : filter_linear,repeat_disable;
uniform sampler2D road : filter_linear,repeat_disable;
uniform sampler2D pools_mask : filter_linear_mipmap,repeat_disable;
uniform sampler2D market_floor : filter_linear_mipmap,repeat_disable;
uniform sampler2D market_shops : filter_linear,repeat_disable;
instance uniform vec4 garb : source_color=vec4(0.);
uniform float wet=0.0;
uniform bool baked=true;
uniform bool edges=false;
varying vec3 bary;
varying vec3 world;
varying flat int id;
void vertex(){
 bary=vec3(0.);bary[VERTEX_ID%3]=1.;
 id=int(UV2.x+.5);
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;

 if(id>=20 && id<=24 && world.y<2.7){
  float mask=textureLod(road,(world.xz*vec2(1.,-1.)+vec2(224.,352.))/1024.,0.).r;
  VERTEX.y-=3.*max(smoothstep(.08,.28,mask),1.-smoothstep(4.,6.,distance(CAMERA_POSITION_WORLD,world)));
 }
 if(id>=20 && id<=24)VERTEX.x+=smoothstep(2.,12.,world.y)*.13*sin(TIME*1.5+world.z*.63+world.x*.45);
}
float noise2(vec2 p){
 vec2 i=floor(p),f=fract(p);
 f=f*f*(3.-2.*f);
 vec4 a=fract(sin(vec4(0.,1.,57.,58.)+i.x+i.y*57.)*4375.54);
 return mix(mix(a.x,a.y,f.x),mix(a.z,a.w,f.x),f.y);
}
void fragment(){
 if(CAMERA_POSITION_WORLD.y< -1.0 && world.y<.04)discard;

 vec2 mapuv=(world.xz*vec2(1.,-1.)+vec2(224.,352.))/1024.;
 float path=0.;
 if(id==6 || id==7 || id==31)path=texture(road,mapuv).r;
 vec4 table=texelFetch(palette,ivec2(id,0),0);
 vec3 c=table.rgb;
 vec3 n=normalize(NORMAL);
 if(dot(n,VIEW)<0.)n=-n;
 vec3 a=dFdx(VERTEX),b=dFdy(VERTEX);
 vec2 s=dFdx(UV),t=dFdy(UV);
 float rough=.78;
 vec2 lane=(vec2(world.x,-world.z)-vec2(-160.,155.))/vec2(192.,18.);
 bool bazaar=all(greaterThan(lane,vec2(0.))) && all(lessThan(lane,vec2(1.))) && world.y<3.;
 if(bazaar && id==39)discard;
 if(garb.a>.5){
  if(id==33)c=garb.rgb;
  if(id==34)c=mix(garb.bgr,vec3(.34,.22,.11),.62);
  if(id==40)c*=.7+garb.r;
 }
 if(id>=46){
  vec2 v=vec2(world.x+.6*world.z,world.y+.3*world.z);
  float grain=noise2(v*130.);
  if(id==53){
   c*=.72+.14*grain+.095*sin(v.x*520.)+.085*cos(v.y*610.);
   rough=.94;
  }else if(id==54){
   METALLIC=.78;
   rough=.28+grain*.19;
  }else{
   c*=.61+grain*.72;
  }
 }
 if(bazaar && world.y>1.02 && world.y<1.22 && (id==30 || id==28 || id==25 || id==23)){
  float grains=noise2((world.xz+world.y*.47)*135.);
  c*=.48+grains;
  rough=.92;
 }
 if(id>=42 && id<=45){
  float wear=noise2(world.xy*12.+world.z*9.)*.36+noise2(world.zy*49.)*.19;
  c*=.54+wear;
  rough=.32+wear*.32;
 }
 if(id>=25 && id<=29 || id==33 || id==34 || id==40){
  c*=.76+.32*noise2((world.xy+world.z*.3)*180.);
  rough=.66;
 }
 if(table.w>=0.){
  vec3 q=vec3(UV,table.w);
  c*=texture(pigment,q).rgb*1.85;
  vec3 r=texture(relief,q).rgb;
  rough=clamp(r.b,.46,.95);
  vec3 u=cross(b,n),v=cross(n,a);
  vec3 tx=u*s.x+v*t.x,ty=u*s.y+v*t.y;
  vec2 bump=r.xy*2.-1.;
  n=normalize(n+.65*(tx*bump.x+ty*bump.y)*inversesqrt(max(1e-12,max(dot(tx,tx),dot(ty,ty)))));
  rough=mix(rough,.28,wet*.66);
  c*=1.-wet*.18;
  if(id==31)c=mix(c,texture(pigment,vec3(world.xz*.38,0.)).rgb*.95,smoothstep(.02,.76,path));
  if(id==6 || id==7 || id==31){
   float m=noise2(world.xz*.85);
   float trail=smoothstep(.08,.93,path+.31*(m-.5));
   c*=mix(vec3(.66,.76,.63),vec3(1.18,1.09,.97),trail)*(.68+.5*m);
   rough=mix(rough,.34,trail*(.34+wet*.46));
  }
  if(id<=5 || id==9 || id==10){
   c*=.75+.29*noise2(world.xz*1.3+world.y);
   c*=mix(vec3(.41,.48,.32),vec3(1.),smoothstep(0.,.8,world.y));
  }
 }
 if(table.w< -1.5){
  vec2 p=world.xz;
  float w=sin(p.y*5.+sin(p.x*2.+TIME)+TIME*1.8)+.45*sin(p.x*8.+TIME*2.);
  n=normalize(n+(VIEW_MATRIX*vec4(.034*w,0.,.06*cos(p.y*4.+w+TIME),0.)).xyz);
  rough=.23;
  SPECULAR=.27;
  c+=vec3(.025,.05,.054);
 }
 vec2 st=(vec2(world.x,-world.z)+vec2(224.,352.))/1024.;
 vec3 light=vec3(1.);
 if(baked && all(greaterThan(st,vec2(0.))) && all(lessThan(st,vec2(1.)))){
  float h=world.y;
  light=mix(texture(irradiance,st).rgb,texture(upper,vec3(st,0.)).rgb,smoothstep(.1,1.8,h));
  if(h>1.8)light=mix(light,texture(upper,vec3(st,1.)).rgb,smoothstep(1.8,5.,h));
  if(h>5.)light=mix(light,texture(upper,vec3(st,2.)).rgb,smoothstep(5.,10.,h));
  if(h>10.)light=mix(light,texture(upper,vec3(st,3.)).rgb,smoothstep(10.,16.,h));
  light=mix(light,vec3(1.),smoothstep(16.,22.,h));
 }
 if(bazaar && baked){
  float z=world.y;
  float f=clamp((z-.26)*2.86,0.,7.);
  vec2 bounded=clamp(lane,vec2(.006),vec2(.994));
  float sky=mix(texture(market_shops,vec2(bounded.x,(bounded.y+floor(f))*.125)).r,texture(market_shops,vec2(bounded.x,(bounded.y+ceil(f))*.125)).r,fract(f));
  sky=mix(texture(market_floor,lane).r,sky,smoothstep(.0,.26,z));
  float edge=smoothstep(0.,.07,min(lane.y,1.-lane.y))*(1.-smoothstep(2.55,3.,z));
  light=mix(light,vec3(.075)+sky*vec3(.95,.9,.83),edge);
  c*=mix(1.,.49+.57*sky,edge);
  if(id==6){
   vec2 p=world.xz;
   float mottled=noise2(p*4.)*.35+noise2(p*33.)*.17;
   c*=.57+mottled;
   rough=mix(.47,.91,mottled)*(1.-wet*.23);
  }
  if(id==6){
   float pool=smoothstep(.22,.84,texture(pools_mask,lane).r+.23*(noise2(world.xz*7.)-.5));
   vec2 q=fract(world.xz*1.8)-.5;
   float wave=sin(length(q)*48.-TIME*7.)*(1.-smoothstep(.1,.48,length(q)));
   vec3 up=(VIEW_MATRIX*vec4(.003*sin(world.z*21.),1.,wave*.03*wet,0.)).xyz;
   n=normalize(mix(n,up,pool*.96));
   c=mix(c,vec3(.046,.036,.029),pool);
   rough=mix(rough,.19+.12*noise2(world.xz*4.),pool);
   SPECULAR=mix(.48,.31,pool);
  }
 }
 NORMAL=n;
 AO=mix(.1,1.,light.g);
 AO_LIGHT_AFFECT=.08;
 // Compatibility lights in sRGB. Palette and baked lighting are linear.
 if(OUTPUT_IS_SRGB){
  c=pow(max(vec3(0.),c),vec3(.53));
 }
 ALBEDO=c;
 EMISSION=c*light*vec3(.072,.065,.052);
 if(OUTPUT_IS_SRGB)EMISSION+=c*(.19+.18*light);
 ROUGHNESS=rough;
 if(edges){
  vec3 edge=smoothstep(vec3(0.),fwidth(bary)*1.1,bary);
  ALBEDO=mix(vec3(.012,.055,.05),ALBEDO,min(min(edge.x,edge.y),edge.z));
 }
 if(id==35)EMISSION+=vec3(3.,1.,.21);
}
