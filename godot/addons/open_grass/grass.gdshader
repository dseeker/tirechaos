shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

uniform vec3 root_color : source_color;
uniform vec3 tip_color : source_color;
uniform vec3 dry_color : source_color;
uniform float dryness = 0.3;
uniform float blade_height = 0.55;
uniform float blade_width = 0.035;
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform float wind_strength = 0.45;
uniform float clumping = 0.5;
uniform float seed_heads = 0.12;
uniform vec3 head_color : source_color = vec3(0.9, 0.8, 0.55);
uniform float backlight = 1.0;
uniform float arch = 0.4;
uniform float flexibility = 1.0;
uniform int head_shape = 0;
uniform vec3 head_color_2 : source_color = vec3(0.8, 0.66, 0.4);
uniform float radius = 70.0;
uniform float near_distance = 14.0;
uniform vec2 edge_center; // with edge_radius > 0 the field ends round this point (a strategy camera), not round the camera
uniform float edge_radius = 0.0;
uniform float dim = 1.0; // for a game that darkens its night itself
uniform vec3 focus;
uniform bool use_heightmap = false;
uniform sampler2D heightmap : filter_linear, repeat_disable;
uniform vec4 terrain_rect;
uniform float height_scale = 1.0;
uniform bool exact_triangle_surface = false;
uniform bool strict_mask_bounds = false;
// Optional project-specific short pasture calibration; upstream/default unchanged.
uniform bool calibrated_short_turf = false;
// Exact actual source leaf atlas interior; optional art-only material correction.
uniform bool photoleaf_review = false;
// Optional near botanical geometry: extra independent real leaf roots.
uniform bool rich_near_canopy = false;
// Genuine CC0 original blade island mesh and exact source alpha/PBR maps.
uniform bool actual_source_leaf_review = false;
uniform bool base_source_turf_review = false;
uniform bool short_pasture_species_review = false;
uniform sampler2D short_species_color:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D short_species_normal:hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D short_species_orm:filter_linear_mipmap_anisotropic;
uniform sampler2D actual_leaf_normal : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D actual_leaf_orm : filter_linear_mipmap, repeat_disable;
uniform sampler2D photoleaf_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float base_height = 0.0;
uniform vec4 bodies[16]; // xyz position, w radius
uniform int body_count = 0;
uniform bool use_mask = false;
uniform sampler2D density_mask : filter_linear, repeat_disable;
uniform vec4 mask_rect;
uniform bool use_trails = false;
uniform sampler2D trail_any : filter_linear, repeat_enable; // the same texture: one read says whether anything is here
uniform sampler2D trail_map : filter_nearest, repeat_enable; // xy lie direction, z flatness, w time pressed
uniform float trail_size = 128.0;
uniform float trail_now = 0.0;
uniform float trail_recovery = 40.0;
uniform vec2 trail_center;
// horizon culling: x = distance bin, y = direction; the steepest slope of the ground up to that distance, seen from horizon_origin
uniform bool use_horizon = false;
uniform sampler2D horizon : filter_nearest, repeat_disable;
uniform vec3 horizon_origin;
uniform float horizon_step = 2.0;
uniform float horizon_slack = 3.0; // metres the camera may be from horizon_origin
uniform float horizon_margin = 0.03;

varying float t;
varying float dry;
varying float cover;
varying float head;
varying float shade;
varying float hue;
varying float actual_source_leaf_v;
varying float base_source_turf_v;
varying float base_source_mix_v;
varying float short_source_species_v;
varying float photo_understorey_v;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

// direction (xy) and flatness (z) of trodden grass, blended between the four nearest cells
vec3 trodden(vec2 at) {
	ivec2 cells = textureSize(trail_map, 0);
	vec2 p = at / trail_size * vec2(cells) - 0.5;
	ivec2 i = ivec2(floor(p));
	vec2 f = p - floor(p);
	vec3 sum = vec3(0.0);
	for (int n = 0; n < 4; n++) {
		ivec2 o = ivec2(n % 2, n / 2);
		ivec2 c = i + o;
		vec4 v = texelFetch(trail_map, ivec2(((c.x % cells.x) + cells.x) % cells.x, ((c.y % cells.y) + cells.y) % cells.y), 0);
		float k = v.z;
		if (trail_recovery > 0.0) {
			k *= 1.0 - smoothstep(trail_recovery * 0.4, trail_recovery, trail_now - v.w);
		}
		vec2 w = mix(1.0 - f, f, vec2(o));
		sum += vec3(v.xy * k, k) * w.x * w.y;
	}
	return vec3(sum.xy / max(sum.z, 0.001), sum.z);
}

// TireChaos exact collision grid: terrain_rect describes the first/last posts.
float terrain_height_exact(vec2 at) {
	ivec2 sz = textureSize(heightmap, 0);
	vec2 p = clamp((at-terrain_rect.xy)/terrain_rect.zw,vec2(0.0),vec2(1.0))*vec2(sz-ivec2(1));
	ivec2 i = ivec2(floor(p));
	ivec2 j = min(i+ivec2(1),sz-ivec2(1));
	vec2 f = p-vec2(i);
	float a=texelFetch(heightmap,i,0).r,b=texelFetch(heightmap,ivec2(j.x,i.y),0).r;
	float c=texelFetch(heightmap,ivec2(i.x,j.y),0).r,d=texelFetch(heightmap,j,0).r;
	return f.x+f.y<=1.0 ? a+(b-a)*f.x+(c-a)*f.y : d+(c-d)*(1.0-f.x)+(b-d)*(1.0-f.y);
}

void vertex() {
	bool base_source = base_source_turf_review && INSTANCE_CUSTOM.b > 0.5;
	bool source_leaf = actual_source_leaf_review && INSTANCE_CUSTOM.g > 0.5 && INSTANCE_CUSTOM.g < 0.9;
	base_source_turf_v = base_source ? 1.0 : 0.0;
	base_source_mix_v = base_source ? 1.0 : 0.0;
	actual_source_leaf_v = source_leaf ? 1.0 : 0.0;
	bool photo_under = short_pasture_species_review && source_leaf && INSTANCE_CUSTOM.g < 0.60;
	bool narrow_species02 = short_pasture_species_review && source_leaf && INSTANCE_CUSTOM.g >= 0.60 && INSTANCE_CUSTOM.g < 0.70;
	short_source_species_v=narrow_species02 ? 1.0 : 0.0;
	photo_understorey_v=photo_under ? 1.0 : 0.0;
	t = source_leaf ? UV2.y : UV.y;
	vec3 root = MODEL_MATRIX[3].xyz;
	// world_vertex_coords with identity instance basis: retain actual original
	// source leaf mesh shape, rooted by the same sampled physical terrain.
	vec3 original_local = VERTEX - root;
	vec3 original_normal = NORMAL;
	vec3 original_tangent = TANGENT;
	vec3 original_binormal = BINORMAL;
	// Most of the cost on integrated GPUs is this function, so a blade that is thinned away leaves before the noise.
	// The test is on the safe side: the root moves less than 1.5 m below, so it can only be farther than this.
	float nearest_d = max(distance(root.xz, focus.xz) - 1.5, 0.0);
	float keep_most = nearest_d <= near_distance ? 1.0 : pow(near_distance / nearest_d, 1.5);
	bool extra_leaf = rich_near_canopy && INSTANCE_CUSTOM.g > 0.5 && !base_source;
	if (extra_leaf) keep_most = photo_under ? 1.0-smoothstep(1.9,5.0,nearest_d) : 1.0 - smoothstep(3.2, 8.5, nearest_d);
	if (INSTANCE_CUSTOM.x >= keep_most || (edge_radius <= 0.0 && nearest_d >= radius)) {
		VERTEX = root; // all its corners in one point: nothing to draw
	} else {
		// every tile shares one pattern: world-space hashes break the repeat
		root.xz += (vec2(hash(root.xz), hash(root.zx + 19.7)) - 0.5) * (extra_leaf ? 0.035 : 0.35);
		// tussocks: pull blades toward one point per 0.55 m cell, and splay them out from it
		// the cells are warped by noise, or the tussocks stand in rows
		vec2 warp = (vec2(noise(root.xz * 0.9), noise(root.xz * 0.9 + 31.0)) - 0.5) * 0.9;
		vec2 cell = floor((root.xz + warp) / 0.55);
		vec2 heart = (cell + vec2(hash(cell), hash(cell + 41.0))) * 0.55 - warp;
		vec2 splay = clamp(root.xz - heart, vec2(-0.45), vec2(0.45));
		root.xz = mix(root.xz, heart, extra_leaf ? 0.0 : clumping * 0.8);
		root.y = base_height;
		if (use_heightmap) {
			root.y += (exact_triangle_surface ? terrain_height_exact(root.xz) : textureLod(heightmap, (root.xz - terrain_rect.xy) / terrain_rect.zw, 0.0).r) * height_scale;
		}

		float d = distance(root, focus);
		// Near source keeps every actual original leaf. At the existing
		// base LOD1->2 boundary thin/morph to the stock ribbon silhouette
		// over real world distance; no duplicated active root geometry.
		if (base_source) base_source_mix_v = 1.0 - smoothstep(7.5, 11.0, d);
		float keep = d <= near_distance ? 1.0 : pow(near_distance / d, 1.5);
		if (extra_leaf) keep = photo_under ? 1.0-smoothstep(1.9,5.0,d) : 1.0 - smoothstep(3.2, 8.5, d);
		float alive = smoothstep(0.0, 0.2, 1.0 - INSTANCE_CUSTOM.x / (extra_leaf?max(keep,0.00001):keep)); // thin out without popping
		if (edge_radius > 0.0) {
			alive *= 1.0 - smoothstep(edge_radius * 0.75, edge_radius, distance(root.xz, edge_center));
		} else {
			alive *= 1.0 - smoothstep(radius * 0.8, radius, d);
		}
		// a tall stalk right against the lens would fill the screen
		float close_start = calibrated_short_turf ? max(0.08, blade_height * 0.8) : 0.5;
		float close_end = calibrated_short_turf ? max(0.24, blade_height * 2.6) : 1.8;
		alive *= smoothstep(close_start, close_end, distance(root + vec3(0.0, blade_height * 0.8, 0.0), focus));

		if (use_mask) {
			vec2 muv = (root.xz - mask_rect.xy) / mask_rect.zw;
			if (muv == clamp(muv, vec2(0.0), vec2(1.0))) {
				float m = textureLod(density_mask, muv, 0.0).r;
				if (strict_mask_bounds) { ivec2 sz = textureSize(density_mask,0); m=texelFetch(density_mask,ivec2(round(muv*vec2(sz-ivec2(1)))),0).r; }
				// fewer blades toward a bare edge, and shorter ones
				alive *= step(hash(root.xz + 71.0), m * 1.02 - 0.01) * mix(0.55, 1.0, m);
			} else if (strict_mask_bounds) { alive = 0.0; }
		}

		float tuft = noise(root.xz * 0.8);
		float h = blade_height * (0.55 + 0.7 * hash(root.xz + 3.1)) * (0.6 + 0.8 * tuft) * (1.0 + clumping * (hash(cell + 9.0) - 0.5)) * alive;
		if (extra_leaf) h *= mix(0.74,1.08,hash(root.xz+66.0));
		if (photo_under) h*=mix(.53,.79,hash(root.xz+88.1));
		float yaw = hash(root.xz + 7.9) * TAU;
		vec3 side = vec3(cos(yaw), 0.0, sin(yaw));
		vec3 front = vec3(-side.z, 0.0, side.x);
		float lean = 0.15 + 0.45 * hash(root.xz + 11.3);

		float gust = noise(root.xz * 0.09 - wind_dir * TIME * 0.9);
		float flutter = sin(TIME * (2.2 + wind_strength * 3.0) + hash(root.xz) * TAU);
		vec2 bend = front.xz * lean * (1.0 - 0.6 * wind_strength) + splay * clumping * 1.6 + wind_dir * wind_strength * flexibility * (0.55 + 1.1 * gust * gust + 0.08 * flutter);
		// Slim curved blade geometry, not taller solid spikes. All original
		// solver bodies/trail sampling below remain exactly shared.
		float botanical = rich_near_canopy ? (1.0-smoothstep(3.8,8.5,d)) : 0.0;
		if (extra_leaf) bend += front.xz * (photo_under ? (0.16+0.24*hash(root.xz+31.0)) : (0.48 + 0.55 * hash(root.xz+31.0)));
		else bend += front.xz * botanical * (0.18 + 0.26 * hash(root.xz+31.0));

		float flat_ = 0.0;
		for (int i = 0; i < body_count; i++) {
			vec3 away = root - bodies[i].xyz;
			float len = length(away.xz);
			float k = (1.0 - smoothstep(bodies[i].w * 0.4, bodies[i].w * 1.4, len)) * (1.0 - smoothstep(bodies[i].w, bodies[i].w * 2.0, abs(away.y)));
			if (k > 0.0) {
				bend = mix(bend, away.xz / max(len, 0.001) * 1.2, k);
				flat_ = max(flat_, k);
			}
		}
		float pressed = 0.0;
		if (use_trails && all(lessThan(abs(root.xz - trail_center), vec2(trail_size * 0.5 - 1.0)))
				&& textureLod(trail_any, root.xz / trail_size, 0.0).z > 0.0) {
			vec3 tr = trodden(root.xz);
			pressed = tr.z;
			if (pressed > 0.0) {
				bend = mix(bend, tr.xy * (1.15 + 0.3 * hash(root.xz + 5.0)), pressed);
				flat_ = max(flat_, pressed);
			}
		}
		// the blade keeps its length: what goes sideways comes off its height
		float b = min(length(bend), 1.3);
		vec2 off = b > 0.001 ? normalize(bend) * b : vec2(0.0);
		float curve = t * t;

		// some blades are seed stalks: taller, stiffer, ending in a plume
		head = (extra_leaf || base_source) ? 0.0 : step(hash(root.xz + 51.0), seed_heads);
		h *= 1.0 + (head_shape == 3 ? 0.1 : 0.4) * head;
		if (use_horizon && h > 0.0) {
			// a blade whose highest possible tip is under the horizon of the ground nearer than it is behind a hill: collapse it
			vec2 rel = root.xz - horizon_origin.xz;
			float dist = length(rel);
			float reach = horizon_slack + 1.2 * h; // the camera's drift and the blade's lean
			float nearest = dist - reach;
			ivec2 cells = textureSize(horizon, 0);
			int k = min(int(floor(nearest / horizon_step)) - 1, cells.x - 1);
			if (k >= 0) {
				float rise_ = root.y + h - horizon_origin.y;
				float slope = max(rise_ / max(nearest, 1.0), rise_ / (dist + reach)) + horizon_margin;
				int a0 = int(floor(fract(atan(rel.y, rel.x) / TAU) * float(cells.y)));
				int pad = int(ceil(atan(horizon_slack, max(nearest, 1.0)) / TAU * float(cells.y))) + 1;
				bool hidden = true;
				// the nearest direction first: a blade that can be seen usually says so at once
				for (int i = 0; i <= min(pad, 16) && hidden; i++) {
					hidden = slope < texelFetch(horizon, ivec2(k, (a0 + i) % cells.y), 0).r
							&& slope < texelFetch(horizon, ivec2(k, (a0 - i + cells.y * 2) % cells.y), 0).r;
				}
				if (hidden) {
					h = 0.0;
					alive = 0.0;
				}
			}
		}
		hue = hash(root.xz + 61.0);
		// a flower is a flat disc at the very top of its stalk
		float rise = (head > 0.5 && head_shape == 3 && t >= 0.69) ? mix(0.9, 1.0, (t - 0.7) / 0.3) : t;
		vec3 v = root;
		v.xz += off * h * curve * 0.85;
		// long blades arch over: the tip comes back down
		float leaf_arch = extra_leaf ? 0.74 : mix(arch,0.66,botanical*(1.0-head));
		v.y += h * (rise * (1.0 - 0.35 * b * t) - leaf_arch * (1.0 - 0.7 * head) * b * t * t * t) * (1.0 - 0.78 * flat_);
		vec3 base_ribbon_v = v;
		if (source_leaf) {
			// Actual original curved leaf island, uniform metre scale. The
			// same live wind and real solver trail deform this existing shape.
			v = root + h * (side * original_local.x + front * original_local.z);
			v.xz += off * h * curve * 0.60;
			v.y += h * original_local.y * (1.0 - 0.28*b*t) * (1.0-0.78*flat_);
		}

		// no blade thinner than a pixel (Open Ground's anti-shimmer trick): widen it, and fade its colour by what it really covers
		float shape = 1.0 - t * 0.92;
		// Narrow seated root, wider soft leaf middle, tapered tip. Segmented
		// near ribbon follows this shape; original far source retained.
		float leaf_shape=(0.30+0.70*sin(PI*clamp(t,0.0,1.0)))*(1.0-smoothstep(0.77,1.0,t)*0.90);
		shape=mix(shape,leaf_shape,extra_leaf?1.0:botanical*(1.0-head));
		if (head > 0.5) {
			// width up the stalk: rings sit at t = 0, 0.38, 0.7, 0.86 and the tip
			float neck = t < 0.65 ? 0.35 : 0.0;
			if (head_shape == 1) { // feather: a long fine awn, soft all the way
				shape = neck > 0.0 ? neck : (t < 0.8 ? 1.8 : (t < 0.99 ? 1.3 : 0.3));
			} else if (head_shape == 2) { // ear of grain
				shape = neck > 0.0 ? neck : (t < 0.8 ? 1.4 : (t < 0.99 ? 2.6 : 0.4));
			} else if (head_shape == 3) { // flower
				shape = t < 0.65 ? 0.3 : (t < 0.8 ? 0.5 : (t < 0.99 ? 3.2 : 0.8));
			} else if (head_shape == 4) { // cattail
				shape = t < 0.65 ? 0.2 : (t < 0.99 ? 2.1 : 0.1);
			} else {
				shape = neck > 0.0 ? neck : (t < 0.8 ? 1.2 : (t < 0.99 ? 1.6 : 0.2));
			}
		}
		float width_scale = extra_leaf ? 0.58 : min(inversesqrt(max(keep, 0.001)), 3.0);
		float hw = 0.5 * blade_width * shape * width_scale * step(0.001, alive);
		float depth = length((VIEW_MATRIX * vec4(v, 1.0)).xyz);
		float px = (PROJECTION_MATRIX[3][3] > 0.5 ? 2.0 : 2.0 * depth) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float wide = max(hw, 0.4 * px * step(0.001, alive));
		cover = hw / max(wide, 0.0001);
		if (!source_leaf) v += side * (UV.x * 2.0 - 1.0) * wide;
		else if (base_source) {
			vec3 thin = base_ribbon_v + side * clamp(original_local.x / 0.085, -1.0, 1.0) * wide;
			v = mix(thin, v, base_source_mix_v);
		}
		VERTEX = v;
		NORMAL = normalize(vec3(0.0, 1.0, 0.0) + side * (UV.x - 0.5) * 0.8 + front * 0.35);
		if (source_leaf) {
			vec3 up = vec3(0.0,1.0,0.0);
			vec3 original_world_normal = normalize(side*original_normal.x+up*original_normal.y+front*original_normal.z);
			NORMAL = base_source ? normalize(mix(NORMAL,original_world_normal,base_source_mix_v)) : original_world_normal;
			TANGENT = normalize(side*original_tangent.x+up*original_tangent.y+front*original_tangent.z);
			BINORMAL = normalize(side*original_binormal.x+up*original_binormal.y+front*original_binormal.z);
		}
		// light and shade in patches that travel with the wind: what makes a field read as one moving surface
		float roll = noise(root.xz * 0.16 - wind_dir * TIME * 0.7);
		shade = mix(0.55, 1.25, smoothstep(0.25, 0.75, roll * 0.65 + noise(root.xz * 0.045 + 13.0) * 0.35));
		if (photoleaf_review) {
			// Soft light variation across a coherent real pasture canopy; no
			// hard isolated dark brush marks at every upright leaf root.
			shade = mix(0.82, 1.12, smoothstep(0.25, 0.75, roll * 0.65 + noise(root.xz * 0.045 + 13.0) * 0.35));
		}
		shade *= 1.0 + 0.2 * pressed; // laid grass shows its paler side
		dry = smoothstep(1.0 - dryness - 0.15, 1.0 - dryness + 0.15, noise(root.xz * 0.12) * 0.75 + hash(root.xz + 23.0) * 0.25);
	}
}

void fragment() {
	if (photoleaf_review) {
		// Our vertex shader already deliberately produces an up-biased
		// leaf normal on both sides. A blind face flip reverses half of
		// them onto the dark underside; orient to the same up hemisphere.
		vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz);
		if (world_normal.y < 0.0) world_normal = -world_normal;
		world_normal = normalize(mix(world_normal,vec3(0.0,1.0,0.0),0.23));
		NORMAL = normalize((VIEW_MATRIX * vec4(world_normal,0.0)).xyz);
	} else if (!FRONT_FACING) {
		NORMAL = -NORMAL; // original upstream shading retained when disabled
	}
	vec3 tip = mix(tip_color, dry_color, dry);
	vec3 c = mix(root_color, tip, smoothstep(0.0, 0.85, t));
	if (calibrated_short_turf) {
		// Stable subtle real-root variation, not bright cell stripes.
		c *= mix(vec3(1.02,0.98,0.95),vec3(0.94,1.04,1.02),hue) * mix(0.90,1.10,hue);
	}
	float plume = head * smoothstep(head_shape == 3 ? 0.75 : 0.68, head_shape == 3 ? 0.8 : 0.76, UV.y);
	c = mix(c, mix(head_color, head_color_2, step(0.6, hue)), plume);
	if (photoleaf_review && head < 0.5 && actual_source_leaf_v < 0.5) {
		// Actual all-opaque source leaf-interior Atlas rectangles, not
		// synthetic veins or sampling neighboring cutout transparency.
		float variant = step(0.5,hue);
		vec2 origin = mix(vec2(208.0,596.0),vec2(44.0,640.0),variant);
		vec2 suv = (origin + vec2(1.0,1.0) + vec2(UV.x,1.0-UV.y)*vec2(9.0,85.0))/1024.0;
		vec3 photo = texture(photoleaf_atlas,suv).rgb;
		float luma = dot(photo,vec3(0.2126,0.7152,0.0722));
		float baseline = mix(0.05262253,0.06561020,variant);
		float detail = clamp(luma/baseline,0.55,1.60);
		float detail_weight = (1.0-smoothstep(3.0,12.0,length(VERTEX)))*0.45;
		c *= mix(1.0,detail,detail_weight);
	}
	// feathery edge on the plumes, only where they are big enough on screen to show it
	if (head_shape < 2 && plume > 0.5 && cover > 0.7 && abs(UV.x - 0.5) > 0.16 && fract(UV.y * 38.0 + abs(UV.x - 0.5) * 9.0) > 0.55) {
		discard;
	}
	ALBEDO = mix(mix(root_color, tip, 0.45), c, clamp(cover * 1.5, 0.0, 1.0)) * shade * dim;
	AO = mix(0.35, 1.0, smoothstep(0.0, 0.75, t));
	AO_LIGHT_AFFECT = 0.8;
	if (photoleaf_review) {
		AO = mix(0.68,1.0,smoothstep(0.0,0.75,t));
		AO_LIGHT_AFFECT = 0.48;
		ROUGHNESS = 0.82;
	}
	if (actual_source_leaf_v > 0.5) {
		vec3 base_fallback_albedo = ALBEDO;
		float base_fallback_ao=AO;
		float base_fallback_roughness=ROUGHNESS;
		// Original full atlas UV0 and exact existing source texture policy.
		// Cutout rather than transparent rectangle; retain actual leaf edge.
		vec4 tex = short_source_species_v>0.5 ? texture(short_species_color, UV) : texture(photoleaf_atlas, UV);
		if (tex.a < 0.42) discard;
		ALBEDO = tex.rgb * mix(0.86,1.07,hue) * mix(0.82,1.0,t) * shade * dim;
		vec2 orm = short_source_species_v>0.5 ? texture(short_species_orm,UV).rg : texture(actual_leaf_orm,UV).rg;
		AO = mix(1.0,orm.r,0.48);
		ROUGHNESS = clamp(orm.g,0.67,0.99);
		SPECULAR = 0.24;
		NORMAL_MAP = short_source_species_v>0.5 ? texture(short_species_normal,UV).rgb : texture(actual_leaf_normal,UV).rgb;
		NORMAL_MAP_DEPTH = 0.63;
		if (short_pasture_species_review) {
			// Real photo source colours, no artificial hue or painted grass.
			// Lift duplicate root occlusion on the low dense source layer;
			// preserve actual normal/roughness texture and alpha coverage.
			ALBEDO = tex.rgb * mix(.92,1.08,hue) * mix(.91,1.0,t) * shade * dim;
			AO = mix(1.0,orm.r,photo_understorey_v>0.5 ? .24 : .40);
			AO_LIGHT_AFFECT = photo_understorey_v>0.5 ? .32 : .45;
			NORMAL_MAP_DEPTH = photo_understorey_v>0.5 ? .52 : .63;
		}
		if (base_source_turf_v>0.5) {
			ALBEDO=mix(base_fallback_albedo,ALBEDO,base_source_mix_v);
			AO=mix(base_fallback_ao,AO,base_source_mix_v);
			ROUGHNESS=mix(base_fallback_roughness,ROUGHNESS,base_source_mix_v);
			NORMAL_MAP_DEPTH*=base_source_mix_v;
		}
	}
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	// the sun behind a thin blade shines through it, mostly near the tip
	float through = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 3.0) * backlight * (actual_source_leaf_v>0.5?t:UV.y) * (actual_source_leaf_v>0.5?t:UV.y) * (1.0 + head);
	DIFFUSE_LIGHT += (wrap * 0.65 + through * 1.1) * ATTENUATION * LIGHT_COLOR / PI;
}

