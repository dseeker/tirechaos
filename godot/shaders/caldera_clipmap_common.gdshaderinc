float radial_delta(float a,float b){return atan(sin(a-b),cos(a-b));}
float radial_caldera_distance(vec2 p){
 vec2 v=p-vec2(50.0,0.0);float r=length(v),a=atan(v.y,v.x),d=1000000.0;
 float feeders[3]=float[3](.68,2.25,-1.62);float widths[3]=float[3](3.0,3.8,2.7);
 float fissures[3]=float[3](340.0,850.0,1370.0);float fw[3]=float[3](2.6,2.4,3.1);
 for(int i=0;i<3;i++){
  if(r>65.0&&r<1590.0){
   float angle=feeders[i]+.13*sin(r*.006+float(i)*1.7);
   float delta=radial_delta(a,angle);
   if(abs(delta)<1.57079633){d=min(d,abs(delta)*r-widths[i]);}
  }
  float ridge=fissures[i]+27.0*sin(a*3.0+float(i)*1.2)+12.0*sin(a*7.0+float(i)*.4);
  float arc=max(0.0,.08-cos(a*2.0+float(i)*1.6))*r;
  d=min(d,max(abs(r-ridge)-fw[i],arc-.04));
 }
 d=min(d,(length((p-vec2(50.0,0.0))/vec2(24.0,22.0))-1.0)*22.0);
 d=min(d,(length((p-vec2(-680.0,350.0))/vec2(33.0,43.0))-1.0)*33.0);
 d=min(d,(length((p-vec2(500.0,-700.0))/vec2(42.0,29.0))-1.0)*29.0);
 d=min(d,(length((p-vec2(920.0,520.0))/vec2(45.0,33.0))-1.0)*33.0);
 d=min(d,(length((p-vec2(-1190.0,-620.0))/vec2(38.0,27.0))-1.0)*27.0);
 return d;
}


float clip_hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float clip_noise(vec2 p) {
    vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
    return mix(mix(clip_hash(i),clip_hash(i+vec2(1,0)),f.x),mix(clip_hash(i+vec2(0,1)),clip_hash(i+vec2(1,1)),f.x),f.y);
}
