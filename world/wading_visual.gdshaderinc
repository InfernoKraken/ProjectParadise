instance uniform vec2 wading : instance_index(0) = vec2(-1.0, 1.0);
uniform bool wading_enabled = false;
const vec3 WADING_TINT = vec3(0.12, 0.52, 0.72);

vec4 apply_wading(vec4 pixel, float local_y) {
	if (!wading_enabled || wading.x < 0.0 || wading.y <= 0.0) {
		return pixel;
	}
	float depth = wading.x;
	float sprite_y = local_y / wading.y + 0.5;
	float waterline = mix(0.82, 0.57, smoothstep(0.0, 1.0, depth));
	float submerged = smoothstep(waterline, waterline + 0.035, sprite_y);
	pixel.rgb = mix(pixel.rgb, WADING_TINT, submerged * mix(0.26, 0.50, depth));
	pixel.a *= 1.0 - submerged * 0.22 * smoothstep(0.65, 1.0, depth);
	return pixel;
}
