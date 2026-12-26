shader_type sky;
render_mode use_half_res_pass;
// Original bounded single-scattering-inspired clear sky and cloud volume.
// This is an experiment, not a validated Bruneton/Hillaire multi-scatter LUT.
// Half-resolution cloud colour; cubemap updates are quantized by the director.
uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform bool neutral_lower_photo=false;
uniform bool analytic_sky = false;
uniform float observer_altitude = 300.0;
uniform float sky_molecular = 1.0;
uniform float sky_aerosol = 0.7;
uniform vec3 sun_direction = vec3(-0.43,0.68,0.59);
uniform vec3 sun_tint = vec3(1.0);
uniform float cloud_cover = 0.0;
uniform float cloud_phase = 0.0;

float hash31(vec3 p) {
    p = fract(p * vec3(0.1031,0.11369,0.13787));
    p += dot(p,p.yzx+19.19);
    return fract((p.x+p.y)*p.z);
}
float noise3(vec3 p) {
    vec3 i=floor(p), f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(mix(mix(hash31(i),hash31(i+vec3(1,0,0)),f.x),mix(hash31(i+vec3(0,1,0)),hash31(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash31(i+vec3(0,0,1)),hash31(i+vec3(1,0,1)),f.x),mix(hash31(i+vec3(0,1,1)),hash31(i+vec3(1,1,1)),f.x),f.y),f.z);
}
float density_cloud(vec3 p) {
    float h=(p.y-1400.0)/1500.0;
    float edge=smoothstep(0.0,0.16,h)*(1.0-smoothstep(0.67,1.0,h));
    vec3 q=(p+vec3(cloud_phase*9.0,0.0,cloud_phase*3.0))*0.00070;
    float n=noise3(q)*0.63+noise3(q*2.31+vec3(14.2,2.1,4.6))*0.25+noise3(q*5.17)*0.12;
    float threshold=mix(0.76,0.33,cloud_cover);
    return smoothstep(threshold,threshold+0.20,n)*edge;
}
vec3 clear_sky(vec3 d) {
    // Normalized broadband optical approximation; linear HDR scene values.
    float h=max(d.y,0.015);
    float column=1.0/(h+0.085);
    float mu=dot(d,sun_direction);
    float ray_phase=0.75*(1.0+mu*mu);
    float mie_phase=(1.0-0.72*0.72)/pow(max(1.0+0.72*0.72-1.44*mu,0.03),1.5);
    vec3 r=vec3(0.24,0.46,0.92)*(1.0-exp(-column*0.16*sky_molecular))*ray_phase;
    vec3 m=vec3(0.74,0.76,0.80)*(1.0-exp(-column*0.11*sky_aerosol))*min(mie_phase,6.0)*0.36;
    vec3 horizon=vec3(0.46,0.55,0.68)*exp(-h*7.0)*0.28;
    vec3 base=(r+m+horizon+vec3(0.025,0.045,0.09))*1.65;
    vec3 ground=vec3(0.18,0.20,0.21);
    base=mix(ground,base,smoothstep(-0.12,0.045,d.y));
    // Visible solar disk about 0.53 degrees, deliberately excluded below
    // in the IBL pass because the same direct light provides sun shadows.
    return base*mix(vec3(1.0),sun_tint,0.44);
}
vec4 ray_cloud(vec3 d) {
    if (cloud_cover<0.001 || abs(d.y)<0.012) { return vec4(0.0); }
    float a=(1400.0-observer_altitude)/d.y;
    float b=(2900.0-observer_altitude)/d.y;
    float start=max(min(a,b),0.0);
    float end=min(max(a,b),45000.0);
    if (end<=start) { return vec4(0.0); }
    // 14 bounded density samples; Beer-Lambert front-to-back compositing.
    // One forward sun-density probe for broad internal edge lighting, not
    // a fully shadowed multiple-scattering or cloud-shadow-on-terrain solver.
    float step_len=(end-start)/14.0;
    float trans=1.0;
    vec3 accum=vec3(0.0);
    for (int i=0;i<14;i++) {
        vec3 p=vec3(0.0,observer_altitude,0.0)+d*(start+(float(i)+0.5)*step_len);
        float den=density_cloud(p);
        if (den>0.005) {
            float lit=exp(-density_cloud(p+sun_direction*270.0)*1.65);
            float phase=0.82+0.18*max(dot(d,sun_direction),0.0);
            vec3 c=mix(vec3(0.24,0.31,0.40),vec3(1.18,1.14,1.05)*sun_tint,lit)*phase;
            float opacity=1.0-exp(-den*step_len*0.0032);
            accum+=c*opacity*trans;
            trans*=1.0-opacity;
            if (trans<0.015) { break; }
        }
    }
    float opacity=1.0-trans;
    return vec4(accum/max(opacity,0.0001),opacity);
}
void sky() {
    if (AT_HALF_RES_PASS) {
        vec4 c=vec4(0.0);
        if (analytic_sky && cloud_cover>0.001 && !AT_CUBEMAP_PASS) { c=ray_cloud(EYEDIR); }
        COLOR=c.rgb;
        ALPHA=c.a;
    } else {
        vec3 c=texture(panorama,SKY_COORDS).rgb;
        if(neutral_lower_photo&&!analytic_sky){
            vec3 aerial=mix(vec3(.407,.442,.535),vec3(.145,.160,.215),smoothstep(.03,.70,-EYEDIR.y));
            c=mix(aerial,c,1.0-smoothstep(.460,.486,SKY_COORDS.y));
        }
        if (analytic_sky) {
            c=clear_sky(EYEDIR);
            if (AT_CUBEMAP_PASS) {
                // Broad consistent overcast contribution without rerunning
                // the expensive visible volume on every cubemap face.
                float cover=cloud_cover*smoothstep(-0.03,0.22,EYEDIR.y)*0.48;
                if (observer_altitude>2900.0) { cover=cloud_cover*smoothstep(0.03,0.3,-EYEDIR.y)*0.48; }
                c=mix(c,vec3(0.62,0.67,0.73)*sun_tint,cover);
            } else {
                float disk=smoothstep(cos(0.0050),cos(0.0040),dot(EYEDIR,sun_direction));
                c+=disk*vec3(28.0)*sun_tint;
                c=mix(c,HALF_RES_COLOR.rgb,HALF_RES_COLOR.a);
            }
        }
        if (AT_CUBEMAP_PASS) {
            float peak=max(max(c.r,c.g),c.b);
            c*=min(1.0,2.8/max(peak,0.001));
        }
        COLOR=min(c,vec3(40.0));
    }
}
