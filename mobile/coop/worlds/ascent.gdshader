shader_type canvas_item;
render_mode unshaded;
uniform sampler2D deep : source_color, filter_linear, repeat_disable;
uniform sampler2D surface : source_color, filter_linear, repeat_disable;
uniform sampler2D canyon : source_color, filter_linear, repeat_disable;
uniform sampler2D sky : source_color, filter_linear, repeat_disable;
uniform sampler2D space : source_color, filter_linear, repeat_disable;
uniform vec2 band;
uniform float margin;
uniform vec3 section; // segment, local height, length
uniform float elapsed;
uniform float drift;
uniform bool polished;
uniform vec3 offsets; // previous, current, next
uniform float blend_rows;
uniform vec4 fever_tint;
uniform vec4 touch_left;
uniform vec4 touch_right;

// Four triptychs followed by a single void illustration.
vec3 sample_zone(float id,vec2 uv) {
 vec2 at=vec2((mod(id,3.)+.004+.992*uv.x)/3.,uv.y);
 if(id<3.) return texture(deep,at).rgb;
 if(id<6.) return texture(surface,at).rgb;
 if(id<9.) return texture(canyon,at).rgb;
 if(id<12.) return texture(sky,at).rgb;
 return texture(space,uv).rgb;
}
vec3 landscape(float segment,vec2 p,float edge,float kick){
 float z=mod(segment,13.);
 float ofs=segment<section.x?offsets.x:(segment>section.x?offsets.z:offsets.y);
 float narrow=1.-smoothstep(.02,.13,margin);
 float signX=p.x<.5?1.:-1.;
 float x=p.x+signX*edge*(.23+.39*narrow)*(1.-smoothstep(0.,.42,edge));
 vec2 v=vec2(x,.5+(p.y-.5)*.735-ofs);
 v.y+=drift*mix(1.,.18,smoothstep(.08,.40,edge));
 if(z>=6.&&z<=9.) v.x+=.010*sin(elapsed*.56+z)*sin(v.x*3.14159);
 float rim=(1.-smoothstep(.11,.30,edge))*smoothstep(0.,.05,edge);
 if(z==4.||z==5.)v.x+=.004*sin(elapsed*1.9+v.y*27.+p.x*9.)*rim;
 v.x+=signX*kick*(polished && z==4.?.013:.017);
 vec3 c=sample_zone(z,clamp(v,vec2(.001),vec2(.999)));
 if(z==0.){
  float heat=smoothstep(.55,.85,c.r)*smoothstep(.28,.64,c.r-c.b);
  float flow=.5+.5*sin(v.y*57.-elapsed*4.4+v.x*14.);
  c+=heat*vec3(.09,.21,.07)*flow*flow;
 }else if(z==1.||z==3.){
  c+=vec3(.07,.14,.17)*smoothstep(.20,.46,c.g-c.r)*(.5+.5*sin(elapsed*2.+v.y*17.));
 }else if(z==2.){
  float glint=max(0.,1.-abs(fract(elapsed*.24+v.y*.85+v.x*.26)-.5)*35.);
  c+=vec3(.28,.22,.34)*glint*smoothstep(.55,.84,c.r);
 }else if(z==4.){
  c+=vec3(.14,.09,.02)*smoothstep(.21,.55,c.r-c.b)*(.5+.5*sin(elapsed*2.3+v.y*30.));
 }else if(z==6.){
  float falls=smoothstep(.06,.2,c.g-c.r)*smoothstep(.64,.92,c.b)*rim;
  c+=vec3(.17)*falls*(.5+.5*sin(v.y*93.-elapsed*8.));
 }else if(z>=9.)c+=vec3(.1,.08,.11)*smoothstep(.50,.85,c.r)*(.5+.5*sin(elapsed*1.7+v.y*37.+v.x*9.));
  float shade=smoothstep(margin-.032,margin+.133+.043*narrow,edge);
  float weight=(z>=5.&&z<9.)?.36:(z>=10.?.57:.59);
  vec3 back=mix(vec3(.052,.086,.19),c,weight);
  vec3 col=mix(c*.94,back,shade);
  col=mix(col,vec3(.04,.064,.18),smoothstep(.71,.98,p.y)*.24*smoothstep(margin-.01,margin+.08,edge));
  col-=max(col-.68,vec3(0.))*.25;

 return col;
}
void fragment(){
 vec2 p=vec2(SCREEN_UV.x,(SCREEN_UV.y-band.x)/(band.y-band.x));
 if(p.y<0.||p.y>1.) discard;
 // The half viewport plus half the blend fits within the shortest section.
 float edge=min(p.x,1.-p.x);
 vec4 hit=p.x<.5?touch_left:touch_right;
 float age=elapsed-hit.y;
 float kick=0.;
 if(hit.z>0. && age>=0. && age<.59){
  vec2 d=vec2(edge-margin,(p.y-hit.x)*1.5);
  kick=hit.z*exp(-dot(d,d)*55.)*max(0.,1.-age*1.7)*sin(age*19.);
 }
 float row=section.y+(.5-p.y)*18.+.7*sin(p.x*7.);
 float upper=step(section.z*.5,row);
 float n=section.x+upper;
 float distance_to_seam=row-upper*section.z;
 float t=smoothstep(-blend_rows*.5,blend_rows*.5,distance_to_seam);
 float mist=0.;
 if(polished && n>0.){
  float next_zone=mod(n,13.);
  if(next_zone==6.){
   // Let the two wall silhouettes overlap less than the distant sky.
   float wall=1.-smoothstep(.08,.39,edge);
   float wave=sin(p.x*10.+p.y*4.)+.4*sin(p.x*18.-p.y*5.);
   float width=mix(4.9,2.55,wall);
   t=smoothstep(-width,width,distance_to_seam+.74*wave*wall);
   mist=.12*4.*t*(1.-t)*(1.-smoothstep(.10,.36,edge));
  }else if(next_zone==0.){
   t=smoothstep(-3.75,3.75,distance_to_seam);
  }
 }
 vec3 col=landscape(n<=0.||t>=1.?n:n-1.,p,edge,kick);
 if(n>0.&&t>0.&&t<1.) col=mix(col,landscape(n,p,edge,kick),t);
 if(n>0. && mod(n,13.)==0. && t>0. && t<1.){
  float rim=4.*t*(1.-t)*smoothstep(.29,.50,abs(p.x-.5));
  col+=mix(vec3(.13,.09,.27),vec3(.36,.09,.025),t)*rim;
 }
 col=mix(col,vec3(.88,.94,1.),mist);
 col+=vec3(.18,.16,.12)*max(0.,kick);
 col*=1.-.18*smoothstep(.72,1.,p.y);
 col=mix(col,fever_tint.rgb,fever_tint.a);
 // Board B. Evaluate the blended art once, in cell units on any viewport.
 float cell=(1.-2.*margin)*.1;
 float inset=(edge-margin)/cell;
 float luma=dot(col,vec3(.213,.715,.072));
 if(inset>=1.5/64.){
  float falloff=1.-smoothstep(.16,1.58,inset-1.5/64.);
  float dim=falloff*(.055+.45*smoothstep(65./255.,177./255.,luma));
  col=mix(col,vec3(13.,23.,48.)/255.,dim);
 }else if(inset>=-5.5/64.){
  // Match the old seven-unit rim footprint. Keep thin lines on small screens.
  float dark=1.-smoothstep(43./255.,155./255.,luma);
  float u=(1.5/64.-inset)*cell/SCREEN_PIXEL_SIZE.x;
  float outer=(inset+5.5/64.)*cell/SCREEN_PIXEL_SIZE.x;
  float ink=u<1.?.11+.42*dark:(u<2.?.045+.13*dark:(outer<1.?.095:0.));
  col=(vec3(35.,26.,52.)+ink*vec3(147.,153.,191.))/255.;
 }
 COLOR=vec4(col,1.);
}
