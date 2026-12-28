extends Resource

const MAP_KEY := "shoreline_waves"
const SEABED_FIELDS := ["submerged_sand_texture", "submerged_sand_texture_scale", "submerged_sand_tint",
	"submerged_sand_contrast", "caustics_enabled", "caustic_intensity", "caustic_scale", "caustic_animation_speed",
	"caustics_use_texture", "caustic_texture", "caustic_secondary_enabled", "caustic_secondary_scale", "caustic_secondary_speed",
	"caustic_depth_attenuation", "caustic_daylight_attenuation", "caustic_tint", "legacy_water_glisten_enabled",
	"offshore_glisten_intensity", "submerged_ripple_strength", "shoreline_blend_width", "shoreline_transition_falloff"]
# Labels and numeric bounds are shared by JSON loading and editor controls.
const FIELDS := {
	"waves_enabled": ["Procedural waves"],
	"wave_amplitude": ["Wave amplitude", 0.0, 4.0, 0.01, true],
	"wave_seaward_extent": ["Wave seaward extent", 0.01, 4.0, 0.01, true],
	"wave_body_opacity": ["Wave body opacity", 0.0, 1.0, 0.01],
	"foam_opacity": ["Foam opacity", 0.0, 1.0, 0.01],
	"wave_period": ["Wave period", 0.1, 20.0, 0.1, true],
	"wave_irregularity": ["Wave irregularity", 0.0, 1.0, 0.01],
	"wave_body_tint": ["Wave body tint"],
	"wave_crest_tint": ["Wave crest tint"],
	"wave_crest_width": ["Wave crest width", 0.01, 0.5, 0.01, true],
	"wet_sand_enabled": ["Wet sand"],
	"shoreline_blend_width": ["Shoreline Blend Width", 0.0, 1.0, 0.01],
	"shoreline_transition_falloff": ["Shoreline Transition Falloff", 0.5, 3.0, 0.05],
	"wet_sand_tint": ["Wet sand tint"],
	"wet_sand_opacity": ["Wet Sand Strength", 0.0, 1.0, 0.01],
	"wet_sand_extent": ["Wet sand extent", 0.0, 4.0, 0.01, true],
	"wet_sand_falloff": ["Wet Sand Falloff", 0.05, 1.0, 0.01],
	"wet_sand_irregularity": ["Wet Sand Irregularity", 0.0, 1.0, 0.01],
	"shallow_water_enabled": ["Enable Shallow Water"],
	"shallow_water_extent": ["Shallow Water Extent", 0.0, 8.0, 0.05, true],
	"shallow_water_tint": ["Shallow Water Tint"],
	"water_clarity": ["Water Clarity", 0.0, 1.0, 0.01],
	"depth_falloff": ["Depth Falloff", 0.2, 4.0, 0.05],
	"nearshore_glisten_intensity": ["Nearshore Glisten Intensity", 0.0, 1.0, 0.01],
	"offshore_glisten_intensity": ["Offshore Glisten Intensity", 0.0, 1.0, 0.01],
	"submerged_sand_texture": ["Submerged Sand Texture"],
	"submerged_sand_texture_scale": ["Submerged Sand Texture Scale", 0.1, 8.0, 0.05, true],
	"submerged_sand_tint": ["Submerged Sand Tint"],
	"submerged_sand_contrast": ["Submerged Sand Contrast", 0.0, 2.0, 0.05],
	"submerged_ripple_strength": ["Submerged Ripple Strength", 0.0, 0.3, 0.01],
	"caustics_enabled": ["Caustics Enabled"],
	"caustic_intensity": ["Caustic Intensity", 0.0, 1.0, 0.01],
	"caustic_scale": ["Caustic Scale", 0.15, 6.0, 0.05],
	"caustic_animation_speed": ["Caustic Animation Speed", 0.0, 3.0, 0.05],
	"caustics_use_texture": ["Use Caustic Texture Sequence"],
	"caustic_texture": ["Caustic Texture"],
	"caustic_secondary_enabled": ["Secondary Caustic Sample"],
	"caustic_secondary_scale": ["Secondary Sample Scale", 0.15, 6.0, 0.05],
	"caustic_secondary_speed": ["Secondary Sample Speed", 0.0, 3.0, 0.05],
	"caustic_depth_attenuation": ["Caustic Depth Attenuation"],
	"caustic_daylight_attenuation": ["Caustic Daylight Attenuation"],
	"caustic_tint": ["Caustic Tint"],
	"legacy_water_glisten_enabled": ["Legacy Animated Water Glisten"],
}

@export var waves_enabled := true
@export_range(0.0, 4.0, 0.01, "or_greater") var wave_amplitude := 0.32
@export_range(0.01, 4.0, 0.01, "or_greater") var wave_seaward_extent := 0.70
@export_range(0.0, 1.0, 0.01) var wave_body_opacity := 0.34
@export_range(0.0, 1.0, 0.01) var foam_opacity := 0.65
@export_range(0.1, 20.0, 0.1, "or_greater") var wave_period := 3.6
@export_range(0.0, 1.0, 0.01) var wave_irregularity := 0.55
@export var wave_body_tint := Color("#a6eddf")
@export var wave_crest_tint := Color("#dbffff")
@export_range(0.01, 0.5, 0.01, "or_greater") var wave_crest_width := 0.09
@export var wet_sand_enabled := false
@export_range(0.0, 1.0, 0.01) var shoreline_blend_width := 0.0
@export_range(0.5, 3.0, 0.05) var shoreline_transition_falloff := 1.0
@export var wet_sand_tint := Color("#78573b")
@export_range(0.0, 1.0, 0.01) var wet_sand_opacity := 0.30
@export_range(0.0, 4.0, 0.01, "or_greater") var wet_sand_extent := 0.32
@export_range(0.05, 1.0, 0.01) var wet_sand_falloff := 1.0
@export_range(0.0, 1.0, 0.01) var wet_sand_irregularity := 0.35
@export var shallow_water_enabled := false
@export_range(0.0, 8.0, 0.05, "or_greater") var shallow_water_extent := 2.5
@export var shallow_water_tint := Color("#39bdb0")
@export_range(0.0, 1.0, 0.01) var water_clarity := 0.72
@export_range(0.2, 4.0, 0.05) var depth_falloff := 1.45
@export_range(0.0, 1.0, 0.01) var nearshore_glisten_intensity := 0.15
@export_range(0.0, 1.0, 0.01) var offshore_glisten_intensity := 1.0
@export_file("*.png", "*.webp", "*.jpg", "*.jpeg") var submerged_sand_texture := ""
@export_range(0.1, 8.0, 0.05, "or_greater") var submerged_sand_texture_scale := 1.0
@export var submerged_sand_tint := Color("#e5eddf")
@export_range(0.0, 2.0, 0.05) var submerged_sand_contrast := 1.05
@export_range(0.0, 0.3, 0.01) var submerged_ripple_strength := 0.04
@export var caustics_enabled := false
@export_range(0.0, 1.0, 0.01) var caustic_intensity := 0.22
@export_range(0.15, 6.0, 0.05) var caustic_scale := 1.2
@export_range(0.0, 3.0, 0.05) var caustic_animation_speed := 0.55
@export var caustics_use_texture := false
@export_file("*.png", "*.webp", "*.jpg", "*.jpeg") var caustic_texture := "res://assets/caustics/caust00.png"
@export var caustic_secondary_enabled := true
@export_range(0.15, 6.0, 0.05) var caustic_secondary_scale := 1.3
@export_range(0.0, 3.0, 0.05) var caustic_secondary_speed := 0.2
@export var caustic_depth_attenuation := true
@export var caustic_daylight_attenuation := true
@export var caustic_tint := Color("#e9fbff")
@export var legacy_water_glisten_enabled := true

static func sand_texture_path(value: String) -> String:
	var path := value.simplify_path()
	if path.begins_with("res://assets/") and path.get_extension().to_lower() in ["png", "webp", "jpg", "jpeg"]:
		return path
	return ""

func with_settings(settings: Variant) -> Resource:
	var profile := duplicate()
	if not settings is Dictionary:
		return profile
	for key: String in FIELDS:
		var value: Variant = settings.get(key)
		match typeof(get(key)):
			TYPE_STRING:
				if value is String:
					profile.set(key, sand_texture_path(value))
			TYPE_BOOL:
				if value is bool:
					profile.set(key, value)
			TYPE_COLOR:
				if value is String and Color.html_is_valid(value):
					profile.set(key, Color.html(value))
			TYPE_FLOAT:
				if (value is float or value is int) and is_finite(value):
					var bounds: Array = FIELDS[key]
					profile.set(key, maxf(value, bounds[1]) if bounds.size() > 4 else clampf(value, bounds[1], bounds[2]))
	return profile

func wet_extent() -> float:
	if not wet_sand_enabled:
		return 0.0
	return minf(wet_sand_extent, wave_amplitude) if waves_enabled else wet_sand_extent

func coverage() -> Vector2:
	var reach := Vector2(maxf(wave_amplitude if waves_enabled else 0.0, wet_extent()),
		maxf(wave_seaward_extent if waves_enabled else 0.0, shallow_extent()))
	if shallow_extent() > 0.0 and shoreline_blend_width > 0.0:
		reach.x += 2.0 * shoreline_blend_width
		reach.y = maxf(reach.y, 2.0 * shoreline_blend_width)
	return reach

func shallow_extent() -> float:
	return shallow_water_extent if shallow_water_enabled else 0.0

func apply_to(material: ShaderMaterial) -> void:
	for key: String in FIELDS:
		if key not in ["submerged_sand_texture", "caustic_texture", "legacy_water_glisten_enabled", "offshore_glisten_intensity"]:
			material.set_shader_parameter(key, wet_extent() if key == "wet_sand_extent" else get(key))
