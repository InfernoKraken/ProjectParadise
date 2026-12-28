shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://world/shoreline_wave_common.gdshaderinc"

global uniform float coastal_effect_time;
global uniform vec4 overworld_night_tint : source_color;
global uniform sampler2D overworld_light_data : filter_nearest, repeat_disable;
global uniform int overworld_light_count;
global uniform vec2 overworld_viewport_size;
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// Only ambient daylight drives caustics. Nearby lights still light the result.
	float sunlight = smoothstep(0.29, 0.82, min(overworld_night_tint.r, overworld_night_tint.g));
	vec4 surf = shoreline_color(UV, world_xz, coastal_effect_time, sunlight);
	if (surf.a < 0.003) {
		discard;
	}
	vec2 screen_pixel = SCREEN_UV * overworld_viewport_size;
	float illumination = 0.0;
	for (int i = 0; i < overworld_light_count; i++) {
		vec4 light = texelFetch(overworld_light_data, ivec2(i, 0), 0);
		float light_distance = length((screen_pixel - light.xy) / max(light.zw, vec2(0.001)));
		illumination = max(illumination, 1.0 - smoothstep(0.15, 1.0, light_distance));
	}
	ALBEDO = surf.rgb * mix(overworld_night_tint.rgb, vec3(1.0), illumination);
	ALPHA = surf.a;
}
