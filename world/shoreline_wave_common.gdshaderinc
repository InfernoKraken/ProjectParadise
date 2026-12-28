uniform sampler2D shore_distance : filter_linear, repeat_disable;
uniform bool waves_enabled;
uniform float wave_amplitude;
uniform float wave_seaward_extent;
uniform float wave_body_opacity;
uniform float foam_opacity;
uniform float wave_period;
uniform float wave_irregularity;
uniform vec4 wave_body_tint : source_color;
uniform vec4 wave_crest_tint : source_color;
uniform float wave_crest_width;
uniform float shoreline_blend_width;
uniform float shoreline_transition_falloff = 1.0;
uniform bool wet_sand_enabled;
uniform vec4 wet_sand_tint : source_color;
uniform float wet_sand_opacity;
uniform float wet_sand_extent;
uniform float wet_sand_falloff;
uniform float wet_sand_irregularity;
uniform bool shallow_water_enabled;
uniform float shallow_water_extent;
uniform vec4 shallow_water_tint : source_color;
uniform float water_clarity;
uniform float depth_falloff;
uniform float nearshore_glisten_intensity;
uniform sampler2D shore_sand : source_color, filter_nearest, repeat_enable;
uniform sampler2D shore_water : source_color, filter_nearest, repeat_enable;
uniform sampler2D shore_still_water : source_color, filter_nearest, repeat_enable;
uniform sampler2D shore_submerged_sand : source_color, filter_nearest, repeat_enable;
uniform bool shore_has_barriers;
uniform float submerged_sand_texture_scale = 1.0;
uniform vec4 submerged_sand_tint : source_color = vec4(1.0);
uniform float submerged_sand_contrast = 1.0;
uniform float submerged_ripple_strength = 0.04;
uniform bool caustics_enabled;
uniform float caustic_intensity;
uniform float caustic_scale = 1.0;
uniform float caustic_animation_speed;
uniform bool caustics_use_texture;
uniform sampler2DArray caustic_frames : filter_linear_mipmap, repeat_enable;
uniform int caustic_frame_count;
uniform bool caustic_secondary_enabled = true;
uniform float caustic_secondary_scale = 1.3;
uniform float caustic_secondary_speed = 0.2;
uniform bool caustic_depth_attenuation = true;
uniform bool caustic_daylight_attenuation = true;
uniform vec4 caustic_tint : source_color = vec4(1.0);

uniform int cage_count = 0;
uniform vec2 shoreline_origin;
uniform sampler2D cage_layout : filter_nearest, repeat_disable;
uniform sampler2D cage_colors : source_color, filter_nearest, repeat_disable;

struct ShoreProfile {
	bool waves_enabled;
	float wave_amplitude;
	float wave_seaward_extent;
	float wave_body_opacity;
	float foam_opacity;
	float wave_period;
	float wave_irregularity;
	vec4 wave_body_tint;
	vec4 wave_crest_tint;
	float wave_crest_width;
	bool wet_sand_enabled;
	vec4 wet_sand_tint;
	float wet_sand_opacity;
	float wet_sand_extent;
	float wet_sand_falloff;
	float wet_sand_irregularity;
	float shallow_water_extent;
	vec4 shallow_water_tint;
	float water_clarity;
	float depth_falloff;
	float nearshore_glisten_intensity;
};

float hash_point(ivec2 point) {
	// Adjacent noise cells must get identical values for their shared corners.
	// Integer mixing avoids float reassociation changing the hash at those joins.
	uint seed = uint(point.x) * 0x9e3779b9u ^ uint(point.y) * 0x85ebca6bu;
	seed = (seed ^ (seed >> 16u)) * 0x7feb352du;
	seed = (seed ^ (seed >> 15u)) * 0x846ca68bu;
	seed ^= seed >> 16u;
	return float(seed & 0x00ffffffu) / 16777216.0;
}

float shore_noise(vec2 point) {
	ivec2 cell = ivec2(floor(point));
	vec2 f = fract(point);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_point(cell), hash_point(cell + ivec2(1, 0)), f.x),
		mix(hash_point(cell + ivec2(0, 1)), hash_point(cell + ivec2(1, 1)), f.x), f.y);
}

float caustic_frame(vec2 world_uv, float phase) {
	float count = float(caustic_frame_count);
	float frame = fract(phase) * count;
	float first = floor(frame);
	float next = mod(first + 1.0, count);
	return mix(texture(caustic_frames, vec3(world_uv, first)).r,
		texture(caustic_frames, vec3(world_uv, next)).r, fract(frame));
}

float caustic_light(vec2 world_xz, float seconds) {
	if (caustics_use_texture && caustic_frame_count > 0) {
		// Fixed world UVs and interpolated frames deform the projected light in place.
		float primary = smoothstep(0.55, 0.97, caustic_frame(world_xz / caustic_scale, seconds * caustic_animation_speed));
		if (!caustic_secondary_enabled) {
			return primary;
		}
		vec2 cross_uv = vec2(-world_xz.y, world_xz.x) / caustic_secondary_scale + vec2(0.23, 0.61);
		float secondary = caustic_frame(cross_uv, seconds * caustic_secondary_speed + 0.37);
		return 0.72 * primary + 0.28 * smoothstep(0.55, 0.97, secondary);
	}
	vec2 q = world_xz * (6.0 / caustic_scale);
	float time = seconds * caustic_animation_speed;
	float a = sin(q.x + sin(q.y * 1.2 - time) * 1.8 + time);
	float b = sin(q.y * 1.1 + sin(q.x * 0.9 + time * 0.83) * 1.7 - time * 0.7);
	return pow(1.0 - min(abs(a), abs(b)), 7.0) * (0.5 + 0.5 * max(abs(a), abs(b)));
}

float shore_wet_amount(ShoreProfile p, float distance, vec2 world_xz, float wall_fade) {
	if (!p.wet_sand_enabled || p.wet_sand_extent <= 0.0) {
		return 0.0;
	}
	float variation = shore_noise(world_xz * 1.28);
	float edge = p.wet_sand_extent * mix(1.0, mix(0.45, 1.0, variation), p.wet_sand_irregularity);
	return (1.0 - smoothstep(edge * (1.0 - p.wet_sand_falloff), edge, distance))
		* p.wet_sand_opacity * p.wet_sand_tint.a * wall_fade;
}

float shore_depth(float water_depth, float extent, float variation) {
	float depth = clamp(water_depth / extent, 0.0, 1.0);
	return depth + variation * depth * (1.0 - depth);
}

vec3 shore_water_color(ShoreProfile p, float depth, vec2 world_xz, vec2 tile_uv,
		vec3 near_sand, float seconds, float sunlight) {
	float ocean_mix = smoothstep(0.0, 1.0, depth);
	float glisten = mix(p.nearshore_glisten_intensity, 1.0, ocean_mix);
	vec3 ocean = texture(shore_water, tile_uv).rgb;
	vec3 still_water = texture(shore_still_water, tile_uv).rgb;
	// Suppress animated glints against textured water. Color the result
	// once as a filter so muting glisten does not introduce a flat veil.
	vec3 tint = p.shallow_water_tint.rgb;
	vec3 filter_tint = tint / max(max(tint.r, max(tint.g, tint.b)), 0.0001);
	vec3 water = mix(still_water, ocean, glisten)
		* mix(vec3(1.0), filter_tint, (1.0 - ocean_mix) * p.shallow_water_tint.a);
	vec3 submerged = texture(shore_submerged_sand, tile_uv / submerged_sand_texture_scale).rgb;
	submerged = clamp((submerged - 0.5) * submerged_sand_contrast + 0.5, 0.0, 1.0);
	submerged *= mix(vec3(1.0), submerged_sand_tint.rgb, submerged_sand_tint.a);
	float ripples = sin(dot(world_xz, vec2(8.3, 18.5)) + 2.5 * sin(world_xz.x * 2.1));
	submerged *= 1.0 + submerged_ripple_strength * (ripples - 1.0);
	vec3 bed = mix(near_sand * 0.91, submerged, smoothstep(0.025, 0.55, depth));
	float caustic_sun = caustic_daylight_attenuation ? sunlight : 1.0;
	if (caustics_enabled && caustic_sun > 0.0 && caustic_intensity > 0.0) {
		float depth_light = caustic_depth_attenuation ? 1.0 - ocean_mix : 1.0;
		float light = caustic_light(world_xz, seconds) * caustic_sun * depth_light * caustic_intensity;
		// Add incident light to the textured bed before attenuation through water.
		bed *= vec3(1.0) + light * caustic_tint.rgb * caustic_tint.a;
	}
	float visibility = p.water_clarity * pow(max(0.0, 1.0 - depth), p.depth_falloff);
	return mix(water, bed, visibility);
}

vec4 shore_ground(ShoreProfile p, float distance, vec2 world_xz, vec2 tile_uv,
		vec2 wall_fade, float seconds, float sunlight, float front, float width) {
	if (width > 0.0) {
		// The shared distance field supplies one visual surface across the
		// canonical boundary while the waterline moves over it.
		float land_end = max(p.wet_sand_extent, max(front, 0.0) + width);
		float handoff = 1.0 - smoothstep(land_end, land_end + width, distance);
		float variation = (shore_noise(world_xz * 0.74) - 0.5) * 0.65;
		float base_depth = shore_depth(-distance, max(p.shallow_water_extent, 2.0 * width), variation);
		float alpha = (1.0 - smoothstep(0.0, 1.0, base_depth)) * handoff * wall_fade.y;
		if (alpha <= 0.0) {
			return vec4(0.0);
		}
		vec3 sand = texture(shore_sand, tile_uv).rgb;
		float coverage = pow(smoothstep(-width, width, front - distance), shoreline_transition_falloff);
		// The changing water depth is limited to the swash, keeping the
		// calibrated sediment, glisten and caustic falloff offshore.
		float influence = 1.0 - smoothstep(0.0, 2.0 * width + max(p.wave_amplitude, 0.15), max(0.0, -distance));
		float depth = shore_depth(front * influence - distance, p.shallow_water_extent, variation);
		if (coverage >= 1.0) {
			return vec4(shore_water_color(p, depth, world_xz, tile_uv, sand, seconds, sunlight) * alpha, alpha);
		}
		float wet = shore_wet_amount(p, max(distance, 0.0), world_xz, wall_fade.x);
		vec3 beach = mix(sand, sand * mix(vec3(0.62), p.wet_sand_tint.rgb, 0.42), wet);
		if (coverage <= 0.0) {
			return vec4(beach * alpha, alpha);
		}
		vec3 water = shore_water_color(p, depth, world_xz, tile_uv, sand, seconds, sunlight);
		return vec4(mix(beach, water, coverage) * alpha, alpha);
	}
	if (distance >= 0.0 && p.wet_sand_enabled && distance < p.wet_sand_extent) {
		float wet = shore_wet_amount(p, distance, world_xz, wall_fade.x);
		vec3 shaded = texture(shore_sand, tile_uv).rgb * mix(vec3(0.62), p.wet_sand_tint.rgb, 0.42);
		return vec4(shaded * wet, wet);
	}
	if (distance < 0.0 && -distance < p.shallow_water_extent) {
		float variation = (shore_noise(world_xz * 0.74) - 0.5) * 0.65;
		float depth = shore_depth(-distance, p.shallow_water_extent, variation);
		float alpha = (1.0 - smoothstep(0.0, 1.0, depth)) * wall_fade.y;
		vec3 sand = texture(shore_sand, tile_uv).rgb;
		return vec4(shore_water_color(p, depth, world_xz, tile_uv, sand, seconds, sunlight) * alpha, alpha);
	}
	return vec4(0.0);
}

vec4 shore_layers(ShoreProfile p, float distance, vec2 world_xz, vec2 tile_uv,
		vec2 wall_fade, float seconds, float sunlight) {
	float width = p.shallow_water_extent > 0.0 ? shoreline_blend_width : 0.0;
	bool has_wave = p.waves_enabled && wall_fade.x > 0.0;
	float front = 0.0;
	float phase = 0.0;
	float seaward = max(p.wave_seaward_extent, width * 0.55);
	if (has_wave) {
		float time = seconds / p.wave_period;
		float timing = shore_noise(world_xz * 0.62 + vec2(time * 0.11, -time * 0.14));
		float shape = shore_noise(world_xz * 1.35 + vec2(-time * 0.15, time * 0.19));
		phase = fract(time + (timing - 0.5) * 0.56 * p.wave_irregularity);
		float run_up = p.wave_amplitude * mix(1.0, mix(0.32, 1.0, shape), p.wave_irregularity);
		float arrival = smoothstep(0.0, 0.52, phase);
		float retreat = smoothstep(0.52, 0.98, phase);
		front = mix(-seaward, run_up, arrival) - retreat * (run_up + seaward);
		if (width > 0.0) {
			front *= wall_fade.x;
		}
	}
	vec4 layers = shore_ground(p, distance, world_xz, tile_uv, wall_fade, seconds, sunlight, front, width);
	if (has_wave) {
		float wake = front - distance;
		float body_width = 0.62 * (seaward + p.wave_amplitude);
		float fade = smoothstep(0.0, 0.14, phase) * (1.0 - smoothstep(0.57, 0.96, phase));
		float offshore_fade = smoothstep(0.0, seaward * 0.22, distance + seaward);
		float inland_fade = 1.0 - smoothstep(p.wave_amplitude - min(0.06, p.wave_amplitude * 0.25 + 0.015),
			p.wave_amplitude, distance);
		float envelope = fade * offshore_fade * inland_fade * wall_fade.x;
		float body = smoothstep(-0.025, 0.035, wake) * (1.0 - smoothstep(body_width * 0.18, body_width, wake));
		float crest = 1.0 - smoothstep(p.wave_crest_width * 0.22, p.wave_crest_width * 0.65, abs(wake));
		float breaking = smoothstep(-seaward * 0.7, -seaward * 0.12, front)
			* (1.0 - smoothstep(0.52, 0.75, phase));
		float body_alpha = body * envelope * p.wave_body_opacity * p.wave_body_tint.a;
		float crest_alpha = crest * envelope * breaking * p.foam_opacity * p.wave_crest_tint.a;
		layers = vec4(p.wave_body_tint.rgb * body_alpha, body_alpha) + layers * (1.0 - body_alpha);
		layers = vec4(p.wave_crest_tint.rgb * crest_alpha, crest_alpha) + layers * (1.0 - crest_alpha);
	}
	return layers;
}

vec4 shoreline_color(vec2 uv, vec2 world_xz, float seconds, float sunlight) {
	vec3 field = texture(shore_distance, uv).rgb;
	if (field.g < 0.001) {
		return vec4(0.0);
	}
	float distance = field.r / field.g;
	float clearance = field.b / field.g;
	vec2 wall_fade = shore_has_barriers
		? vec2(smoothstep(0.03, 1.15, clearance), smoothstep(0.02, 0.72, clearance))
		: vec2(1.0);
	vec2 local = world_xz - shoreline_origin;
	// Canonical terrain draws one repeat per tile, centered on integer cells.
	vec2 tile_uv = local + vec2(0.5);
	ShoreProfile base = ShoreProfile(waves_enabled, wave_amplitude, wave_seaward_extent,
		wave_body_opacity, foam_opacity, wave_period, wave_irregularity, wave_body_tint,
		wave_crest_tint, wave_crest_width, wet_sand_enabled, wet_sand_tint, wet_sand_opacity,
		wet_sand_extent, wet_sand_falloff, wet_sand_irregularity,
		shallow_water_enabled ? shallow_water_extent : 0.0, shallow_water_tint,
		water_clarity, depth_falloff, nearshore_glisten_intensity);
	vec4 layers = shore_layers(base, distance, world_xz, tile_uv, wall_fade, seconds, sunlight);
	for (int i = 0; i < cage_count; i++) {
		vec4 bounds = texelFetch(cage_layout, ivec2(0, i), 0);
		vec2 inward = min(local - bounds.xy, bounds.zw - local);
		float edge = min(inward.x, inward.y);
		if (edge < 0.0) {
			continue;
		}
		vec4 options = texelFetch(cage_layout, ivec2(1, i), 0);
		vec4 surf = texelFetch(cage_layout, ivec2(2, i), 0);
		vec4 timing = texelFetch(cage_layout, ivec2(3, i), 0);
		vec4 shore = texelFetch(cage_layout, ivec2(4, i), 0);
		vec4 depth = texelFetch(cage_layout, ivec2(5, i), 0);
		ShoreProfile cage = ShoreProfile(options.y > 0.5, surf.x, surf.y, surf.z, surf.w,
			timing.x, timing.y, texelFetch(cage_colors, ivec2(0, i), 0),
			texelFetch(cage_colors, ivec2(1, i), 0), timing.z, options.z > 0.5,
			texelFetch(cage_colors, ivec2(2, i), 0), timing.w, options.w,
			shore.x, shore.y, shore.z, texelFetch(cage_colors, ivec2(3, i), 0),
			shore.w, depth.x, depth.y);
		float weight = options.x > 0.0 ? smoothstep(0.0, options.x, edge) : 1.0;
		// Blend the two rendered profiles so period overrides keep their own
		// stable phase instead of changing frequency across the feather.
		layers = mix(layers, shore_layers(cage, distance, world_xz, tile_uv, wall_fade, seconds, sunlight), weight);
	}
	return vec4(layers.rgb / max(layers.a, 0.0001), layers.a * field.g);
}
