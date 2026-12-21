shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform vec4 overworld_night_tint : source_color;
global uniform sampler2D overworld_light_data : filter_nearest, repeat_disable;
global uniform int overworld_light_count;
float illumination(vec2 pixel) {
 float amount = 0.0;
 for (int i = 0; i < overworld_light_count; i++) {
  vec4 light = texelFetch(overworld_light_data, ivec2(i, 0), 0);
  float distance_to_light = length((pixel - light.xy) / max(light.zw, vec2(0.001)));
  amount = max(amount, 1.0 - smoothstep(0.15, 1.0, distance_to_light));
 }
 return amount;
}
uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
global uniform vec2 overworld_viewport_size;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform vec4 base_color : source_color = vec4(1.0);
uniform bool billboard_enabled = false;
uniform bool clip_to_border = false;
uniform vec4 border_rect;
varying vec2 border_position;
void vertex() {
 border_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
 if (billboard_enabled) {
  MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
   INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
   INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
   INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz),
   MODEL_MATRIX[3]);
 }
}
void fragment() {
 if (clip_to_border && (any(lessThan(border_position, border_rect.xy)) || any(greaterThanEqual(border_position, border_rect.zw)))) {
  discard;
 }
 vec4 tex = texture(albedo_texture, UV * uv_scale + uv_offset) * base_color;
 ALBEDO = tex.rgb * mix(overworld_night_tint.rgb, vec3(1.0), illumination(SCREEN_UV * overworld_viewport_size));
 ALPHA = tex.a;
 ALPHA_SCISSOR_THRESHOLD = 0.01;
}
