// Artist-calibrated shallow inland water, not an actual Wicklow water sample.
// Visible substrate survives through measured physical water-column depth.
// Beer-Lambert extinction includes suspended sediment/organic scattering;
// no painted substrate or opacity floor at the physical shoreline.
uniform bool meadow_turbidity_review=false;
const vec3 MEADOW_POND_EXTINCTION=vec3(5.2,3.8,5.6);
const vec3 MEADOW_BROOK_EXTINCTION=vec3(4.5,3.15,4.7);
const vec3 MEADOW_POND_SCATTER=vec3(.023,.055,.046);
const vec3 MEADOW_BROOK_SCATTER=vec3(.024,.050,.043);
// Actual staged GL lighting exposes much brighter diffuse sediment than
// Forward+ at the same physical depth. Artist calibration of the same
// positive turbid water only; native constants remain byte-identical.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const vec3 MEADOW_COMPAT_POND_EXTINCTION=vec3(7.9,6.1,8.7);
const vec3 MEADOW_COMPAT_BROOK_EXTINCTION=MEADOW_COMPAT_POND_EXTINCTION;
const vec3 MEADOW_COMPAT_POND_SCATTER=vec3(.008,.018,.016);
const vec3 MEADOW_COMPAT_BROOK_SCATTER=MEADOW_COMPAT_POND_SCATTER;
#endif

float meadow_wave_hash(vec2 p){
 return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
// Analytic derivative of smoothly interpolated, nonperiodic metric cells.
// A rotated second octave and downstream drift break repeated diagonal waves.
vec2 meadow_wave_gradient(vec2 p){
 vec2 i=floor(p),f=fract(p);
 float a=meadow_wave_hash(i),b=meadow_wave_hash(i+vec2(1.,0.));
 float c=meadow_wave_hash(i+vec2(0.,1.)),d=meadow_wave_hash(i+vec2(1.));
 vec2 u=f*f*f*(f*(f*6.-15.)+10.);
 vec2 du=30.*f*f*(f-1.)*(f-1.);
 return vec2(du.x*mix(b-a,d-c,u.y),du.y*mix(c-a,d-b,u.x));
}
vec2 meadow_wave_slope(vec2 p,float t,bool flowing){
 // Derivative footprint suppression mitigates distant sparkling/aliasing.
 float footprint=max(length(dFdx(p)),length(dFdy(p)));
 vec2 q=p+vec2(flowing?-t*.65:-t*.08,t*.05);
 vec2 slope=meadow_wave_gradient(q*.78+vec2(5.2,-4.7))*.025;
 vec2 r=vec2(dot(q,vec2(.73,.68)),dot(q,vec2(-.68,.73)));
 vec2 mids=meadow_wave_gradient(r*2.6+vec2(t*.17,-t*.29))*.020;
 vec2 fine=meadow_wave_gradient(r*7.4+vec2(t*.53,t*.18))*.010;
 slope+=vec2(mids.x*.73-mids.y*.68,mids.x*.68+mids.y*.73)*(1.-smoothstep(.10,.36,footprint));
 slope+=vec2(fine.x*.73-fine.y*.68,fine.x*.68+fine.y*.73)*(1.-smoothstep(.035,.12,footprint));
 return slope;
}
