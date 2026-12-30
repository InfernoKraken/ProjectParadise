shader_type canvas_item;
render_mode unshaded;
#include "res://world/wading_visual.gdshaderinc"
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
global uniform vec2 overworld_viewport_size;
uniform bool light_source = false;
uniform vec4 water_tint : source_color = vec4(0.0);
varying vec4 vertex_color;
varying float local_y;
void vertex() {
 vertex_color = COLOR;
 local_y = VERTEX.y;
}
void fragment() {
 COLOR = vertex_color * texture(TEXTURE, UV);
 COLOR.rgb = mix(COLOR.rgb, water_tint.rgb, water_tint.a);
 COLOR = apply_wading(COLOR, local_y);
 COLOR.rgb *= mix(overworld_night_tint.rgb, vec3(1.0), light_source ? 1.0 : illumination(SCREEN_UV * overworld_viewport_size));
}
