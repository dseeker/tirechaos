shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Original art, applied in the pin's own metre-space. No displaced geometry,
// transparent decals, world-fixed stripes, or gameplay-dependent uniforms.
uniform vec4 coating : source_color = vec4(0.94, 0.94, 0.91, 1.0);
uniform vec4 neck_ink : source_color = vec4(0.66, 0.025, 0.055, 1.0);
uniform vec4 foot_ring : source_color = vec4(0.26, 0.27, 0.27, 1.0);
varying vec3 pin_local;

void vertex() { pin_local = VERTEX; }

float band(float y, float lower, float upper, float aa) {
    return smoothstep(lower-aa,lower+aa,y) *
        (1.0-smoothstep(upper-aa,upper+aa,y));
}

void fragment() {
    float y = pin_local.y;
    float aa = max(fwidth(y),0.0007);
    float stripe = max(band(y,0.171,0.193,aa),band(y,0.213,0.235,aa));
    float foot = 1.0-smoothstep(-0.385-aa,-0.385+aa,y);
    vec3 coated = mix(coating.rgb, neck_ink.rgb,stripe);
    // Faint original local printed diamond centered on +X and -X. Its
    // tangent-space mask follows the actual physical pin through impacts.
    float mark = 1.0-smoothstep(0.92,1.08,abs(pin_local.z)/0.023 + abs(y-0.045)/0.030);
    mark *= smoothstep(0.050,0.075,abs(pin_local.x));
    coated = mix(coated, neck_ink.rgb,mark*0.68);
    // Low-frequency local handling wear: no glints, sparks, fake damages
    // or post-impact dirt. Most of the white coated shell stays clean.
    float belly = band(y,-0.30,-0.06,0.060);
    float variation = sin(pin_local.x*61.0+pin_local.z*17.0)*sin(y*42.0+pin_local.z*29.0);
    float wear = belly*smoothstep(0.38,0.88,variation)*0.065;
    ALBEDO = mix(coated*(1.0-wear),foot_ring.rgb,foot);
    METALLIC = 0.0;
    ROUGHNESS = mix(0.24+wear*1.6,0.46,foot);
    SPECULAR = 0.45;
    CLEARCOAT = (1.0-foot)*0.38;
    CLEARCOAT_ROUGHNESS = 0.21+wear;
}
