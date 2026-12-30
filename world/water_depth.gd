extends RefCounted

const Shoreline := preload("res://world/canonical_shoreline.gd")
const Field := preload("res://world/shoreline_wave_field.gd")
const Cages := preload("res://world/coastline_cages.gd")
const DRY := -1.0
const DEEP := 1.0
const OVERRIDE_SHALLOW_DEPTH := 0.45
const WADING_SPEED_SCALE := 0.5

var shoreline: Shoreline
var _cages: Cages
var _depth_overrides: Array[Dictionary] = []
var _has_shallow_boundary := false
var _shallow_extent: float
var _segments_by_cell: Dictionary

func _init(source: Shoreline, shallow_extent: float, cages: Cages, records: Variant = null) -> void:
	shoreline = source
	_cages = cages
	_shallow_extent = maxf(0.0, shallow_extent)
	var reach := _shallow_extent
	if cages != null:
		for entry in cages.entries:
			reach = maxf(reach, entry.profile.shallow_water_extent)
	_segments_by_cell = Field.segments_by_cell(shoreline.segments, reach)
	if records is Array:
		for record: Variant in records:
			var mode := Cages.water_depth_mode(record)
			if mode.is_empty():
				continue
			var bounds := Cages.bounds(record)
			var polygon := Cages.polygon(record)
			if not polygon.is_empty():
				bounds = Rect2(polygon[0], Vector2.ZERO)
				for point in polygon:
					bounds = bounds.expand(point)
				if mode == "shallow":
					_has_shallow_boundary = true
			if bounds.has_area():
				_depth_overrides.append({"bounds": bounds, "polygon": polygon, "depth": DEEP if mode == "deep" else OVERRIDE_SHALLOW_DEPTH})

## Map-local X/Z. Surface elevation and the animated waterline do not affect depth.
func depth_at(point: Vector2) -> float:
	if shoreline.side_at(point) != -1:
		return DRY
	# The last cage wins on overlap.
	for index in range(_depth_overrides.size() - 1, -1, -1):
		var entry := _depth_overrides[index]
		var polygon: PackedVector2Array = entry.polygon
		if entry.bounds.has_point(point) and (polygon.is_empty() or Geometry2D.is_point_in_polygon(point, polygon)):
			return entry.depth
	# Shallow polygons author the walkable boundary. The visual shoreline can
	# extend beyond it, but the distance-based depth must not reopen that water.
	if _has_shallow_boundary or shoreline.segments.is_empty():
		return DEEP

	var extent := _shallow_extent
	if _cages != null:
		for entry in _cages.entries:
			var bounds: Rect2 = entry.bounds
			if not bounds.has_point(point):
				continue
			var inward := (point - bounds.position).min(bounds.end - point)
			var feather: float = entry.feather
			var weight := smoothstep(0.0, feather, minf(inward.x, inward.y)) if feather > 0.0 else 1.0
			extent = lerpf(extent, entry.profile.shallow_water_extent, weight)

	if extent <= 0.0:
		return DEEP
	var cell := Vector2i((point + Vector2.ONE * 0.5).floor())
	var distance_squared := extent * extent
	for segment: PackedVector2Array in _segments_by_cell.get(cell, []):
		var closest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		distance_squared = minf(distance_squared, point.distance_squared_to(closest))
	return sqrt(distance_squared) / extent

static func is_shallow(depth: float) -> bool:
	return depth >= 0.0 and depth < DEEP

static func walking_speed_scale(depth: float) -> float:
	return WADING_SPEED_SCALE if is_shallow(depth) else 1.0
