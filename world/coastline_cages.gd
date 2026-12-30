extends RefCounted

const MAP_KEY := "coastline_cages"
const DEFAULT_FEATHER := 0.6
const WATER_DEPTH_KEY := "water_depth"
const POLYGON_KEY := "points"

var entries: Array[Dictionary] = []
var reach: Vector2
var has_shallow_water: bool
var _layout: ImageTexture
var _colors: ImageTexture

func _init(records: Variant, base_profile: Resource) -> void:
	reach = base_profile.coverage()
	has_shallow_water = base_profile.shallow_extent() > 0.0
	if not records is Array:
		return
	for record: Variant in records:
		var rect := bounds(record)
		if not rect.has_area() or not record.get("overrides") is Dictionary or record.overrides.is_empty():
			continue
		var profile: Resource = base_profile.with_settings(record.overrides)
		var limit := minf(rect.size.x, rect.size.y) * 0.5
		var feather: Variant = record.get("feather", DEFAULT_FEATHER)
		if not (feather is float or feather is int) or not is_finite(feather):
			feather = DEFAULT_FEATHER
		entries.append({"bounds": rect, "feather": clampf(feather, 0.0, limit), "profile": profile})
		reach = reach.max(profile.coverage())
		has_shallow_water = has_shallow_water or profile.shallow_extent() > 0.0
	if not entries.is_empty():
		_pack()

static func bounds(record: Variant) -> Rect2:
	if not record is Dictionary or record.has(POLYGON_KEY):
		return Rect2()
	var values: Variant = record.get("bounds")
	if not values is Array or values.size() != 4:
		return Rect2()
	for value: Variant in values:
		if not (value is float or value is int) or not is_finite(value):
			return Rect2()
	if values[2] <= 0.0 or values[3] <= 0.0:
		return Rect2()
	return Rect2(values[0], values[1], values[2], values[3])

static func polygon(record: Variant) -> PackedVector2Array:
	var points := PackedVector2Array()
	if not record is Dictionary or not record.get(POLYGON_KEY) is Array:
		return points
	for value: Variant in record[POLYGON_KEY]:
		if not value is Array or value.size() != 2:
			return PackedVector2Array()
		for coordinate: Variant in value:
			if not (coordinate is float or coordinate is int) or not is_finite(coordinate):
				return PackedVector2Array()
		points.append(Vector2(value[0], value[1]))
	return points if valid_polygon(points) else PackedVector2Array()

static func valid_polygon(points: PackedVector2Array) -> bool:
	if points.size() < 3:
		return false
	for first in points.size():
		var first_end := (first + 1) % points.size()
		for second in range(first + 1, points.size()):
			if points[first].is_equal_approx(points[second]):
				return false
			var second_end := (second + 1) % points.size()
			if first_end == second or second_end == first:
				continue
			if Geometry2D.segment_intersects_segment(points[first], points[first_end], points[second], points[second_end]) != null:
				return false
	return not Geometry2D.triangulate_polygon(points).is_empty()

static func water_depth_mode(record: Variant) -> String:
	if not record is Dictionary:
		return ""
	var value: Variant = record.get(WATER_DEPTH_KEY)
	return String(value) if value in ["shallow", "deep"] else ""

func _pack() -> void:
	var layout := Image.create_empty(6, entries.size(), false, Image.FORMAT_RGBAF)
	var colors := Image.create_empty(4, entries.size(), false, Image.FORMAT_RGBA8)
	for index in entries.size():
		var entry := entries[index]
		var rect: Rect2 = entry.bounds
		var p: Resource = entry.profile
		layout.set_pixel(0, index, Color(rect.position.x, rect.position.y, rect.end.x, rect.end.y))
		layout.set_pixel(1, index, Color(entry.feather, float(p.waves_enabled), float(p.wet_sand_enabled), p.wet_extent()))
		layout.set_pixel(2, index, Color(p.wave_amplitude, p.wave_seaward_extent, p.wave_body_opacity, p.foam_opacity))
		layout.set_pixel(3, index, Color(p.wave_period, p.wave_irregularity, p.wave_crest_width, p.wet_sand_opacity))
		layout.set_pixel(4, index, Color(p.wet_sand_falloff, p.wet_sand_irregularity, p.shallow_extent(), p.water_clarity))
		layout.set_pixel(5, index, Color(p.depth_falloff, p.nearshore_glisten_intensity, 0.0, 0.0))
		colors.set_pixel(0, index, p.wave_body_tint)
		colors.set_pixel(1, index, p.wave_crest_tint)
		colors.set_pixel(2, index, p.wet_sand_tint)
		colors.set_pixel(3, index, p.shallow_water_tint)
	_layout = ImageTexture.create_from_image(layout)
	_colors = ImageTexture.create_from_image(colors)

func apply_to(material: ShaderMaterial, origin: Vector2) -> void:
	material.set_shader_parameter("cage_count", entries.size())
	material.set_shader_parameter("shoreline_origin", origin)
	if not entries.is_empty():
		material.set_shader_parameter("cage_layout", _layout)
		material.set_shader_parameter("cage_colors", _colors)
