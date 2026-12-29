shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Original narrow-plank layout over authentic CC0 1m-square maple source.
// Uniforms bind exact photographic D/N/R. No vertex displacement or UV stretch.
uniform sampler2D maple_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D maple_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D maple_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float board_width_m : hint_range(0.024,0.030) = 0.0271;
uniform float board_length_m : hint_range(0.8,1.3) = 1.10;
uniform float seam_width_m : hint_range(0.0002,0.001) = 0.00045;
varying vec3 world_p;
varying vec3 world_n;

float board_hash(vec2 x) {
    return fract(sin(dot(x,vec2(127.1,311.7)))*43758.5453);
}

void vertex() {
    world_p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    world_n = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
    vec2 p = world_p.xz;
    float row = floor((p.y+3.0)/board_width_m);
    float stagger = board_hash(vec2(row,7.53))*board_length_m;
    float along = (p.x+stagger)/board_length_m;
    float segment = floor(along);
    vec2 key = vec2(row,segment);
    // Exact 1 m source scale in both axes; sample different actual clear
    // grain region per staggered board, without periodic broad plank art.
    vec2 uv = p + vec2(board_hash(key+vec2(32.1,2.7)),board_hash(key+vec2(7.1,18.3)));
    vec2 du = dFdx(p);
    vec2 dv = dFdy(p);
    vec3 grain = textureGrad(maple_albedo,uv,du,dv).rgb;
    float raw_rough = textureGrad(maple_roughness,uv,du,dv).r;
    vec2 detail_xy = textureGrad(maple_normal,uv,du,dv).rg*2.0-1.0;
    float detail_z = sqrt(max(0.0,1.0-dot(detail_xy,detail_xy)));

    // Sub-millimetre seams are coverage-filtered rather than thick painted
    // black grids. Each row staggers independently; far seams fade to prevent
    // popping/moiré on action cameras.
    vec2 cell = vec2(fract(along)*board_length_m,fract((p.y+3.0)/board_width_m)*board_width_m);
    float dist_end = min(cell.x,board_length_m-cell.x);
    float dist_side = min(cell.y,board_width_m-cell.y);
    float aa_x = max(fwidth(p.x),0.00005);
    float aa_z = max(fwidth(p.y),0.00005);
    float coverage_end = (1.0-smoothstep(0.0,seam_width_m*0.5+aa_x,dist_end))*min(1.0,seam_width_m/aa_x);
    float coverage_side = (1.0-smoothstep(0.0,seam_width_m*0.5+aa_z,dist_side))*min(1.0,seam_width_m/aa_z);
    float seam = max(coverage_end,coverage_side);
    // Small normal/colour variation is actual source; the seam and clearcoat
    // are authored lane finish, not a claim of a scanned regulation lane.
    float board_tone = mix(0.96,1.04,board_hash(key+vec2(19.2,45.3)));
    bool top = world_n.y > 0.8;
    ALBEDO = grain*board_tone*(1.0-0.18*seam);
    ROUGHNESS = clamp(mix(raw_rough,0.21,0.73)+0.04*seam,0.24,0.38);
    METALLIC = 0.0;
    SPECULAR = 0.48;
    CLEARCOAT = top ? 0.44 : 0.15;
    CLEARCOAT_ROUGHNESS = 0.20;
    // Source GL map: U follows world +X, image V follows world +Z,
    // green points towards image-up (-Z); cross(X,-Z)=+Y.
    // Avoid flat-normal/TBN assumptions on BoxMesh sides.
    if (top) {
        vec3 n = normalize(vec3(detail_xy.x*0.42,detail_z,-detail_xy.y*0.42));
        NORMAL = normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
    }
}
