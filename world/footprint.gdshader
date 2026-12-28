shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

global uniform float coastal_effect_time;
global uniform vec4 overworld_night_tint : source_color;
global uniform sampler2D overworld_light_data : filter_nearest, repeat_disable;
global uniform int overworld_light_count;
global uniform vec2 overworld_viewport_size;
varying flat vec4 stamp;

void vertex() {
	stamp = INSTANCE_CUSTOM;
}

void fragment() {
	float age = max(0.0, mod(mod(coastal_effect_time, 64.0) - stamp.x * 64.0 + 64.04, 64.0) - 0.04);
	vec2 p = (floor(UV * vec2(12.0, 18.0)) + 0.5) / vec2(12.0, 18.0) - 0.5;
	p.x *= mix(-1.0, 1.0, stamp.z);
	// A footprint silhouette with separate sole and heel impressions.
	float sole = length((p - vec2(0.035, -0.17)) / vec2(0.41, 0.28));
	float heel = length((p - vec2(-0.06, 0.27)) / vec2(0.29, 0.19));
	float mask = min(sole, heel);
	if (mask >= 1.0 || age >= 5.0) {
		discard;
	}
	float fade = 1.0 - smoothstep(3.5, 5.0, age);
	vec3 soil = mix(vec3(0.45, 0.29, 0.15), vec3(0.26, 0.16, 0.10), stamp.y);
	vec2 pixel = SCREEN_UV * overworld_viewport_size;
	float illumination = 0.0;
	for (int i = 0; i < overworld_light_count; i++) {
		vec4 light = texelFetch(overworld_light_data, ivec2(i, 0), 0);
		float d = length((pixel - light.xy) / max(light.zw, vec2(0.001)));
		illumination = max(illumination, 1.0 - smoothstep(0.15, 1.0, d));
	}
	ALBEDO = soil * mix(overworld_night_tint.rgb, vec3(1.0), illumination);
	ALPHA = fade * mix(0.24, 0.43, 1.0 - smoothstep(0.65, 1.0, mask));
}
