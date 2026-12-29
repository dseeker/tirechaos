// Derived exact projected silhouette: Poly Haven Grass Medium 02 CC0.
// Reproduce tools/derive_open_grass_leaf_form.py; source manifest adjacent to asset.
// Measured alpha widths and lateral center, not measured 3D physiology.
// Last overlapping curled photo segment excluded; actual mesh tip tapers to zero.
const float OPEN_GRASS_LEAF_ASPECT=0.05555556;
const float OPEN_GRASS_LEAF_WIDTH[16]=float[16](0.53571429,0.85714286,0.96428571,1.00000000,1.00000000,0.96428571,0.89285714,0.85714286,0.78571429,0.75000000,0.71428571,0.64285714,0.57142857,0.42857143,0.28571429,0.21428571);
const float OPEN_GRASS_LEAF_CENTER[16]=float[16](0.00000000,-0.00595238,-0.01091270,-0.01388889,-0.01984127,-0.02281746,-0.02876984,-0.03373016,-0.03968254,-0.04265873,-0.04761905,-0.05158730,-0.05753968,-0.06349206,-0.06547619,-0.06349206);
vec2 open_grass_source_leaf_form(float t){
 float sample_t=clamp(t,0.,.9375)*16.;
 int i=min(int(floor(sample_t)),14);
 float s=clamp(sample_t-float(i),0.,1.);
 float width=mix(OPEN_GRASS_LEAF_WIDTH[i],OPEN_GRASS_LEAF_WIDTH[i+1],s);
 float center=mix(OPEN_GRASS_LEAF_CENTER[i],OPEN_GRASS_LEAF_CENTER[i+1],s);
 width*=1.-smoothstep(.9375,1.,t);
 return vec2(width,center);
}
