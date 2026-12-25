shader_type sky;
// The photographed panorama contains a very bright solar disk. It should
// appear in the sky but not be applied a second time as diffuse illumination:
// the matched DirectionalLight3D provides direct sunlight and shadows.
uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform float diffuse_ceiling = 2.8;
void sky() {
    vec3 c = texture(panorama, SKY_COORDS).rgb;
    if (AT_CUBEMAP_PASS) {
        float m = max(max(c.r,c.g),c.b);
        c *= min(1.0, diffuse_ceiling / max(m,0.001));
    }
    COLOR = min(c,vec3(40.0));
}
