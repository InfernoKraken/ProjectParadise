extends RefCounted

const Profile := preload("res://world/shoreline_wave_profile.gd")
const Cages := preload("res://world/coastline_cages.gd")
const Shoreline := preload("res://world/canonical_shoreline.gd")
const Field := preload("res://world/shoreline_wave_field.gd")

var shoreline: Shoreline
var base: Profile
var cages: Cages
var reach: float
var _segments_by_cell: Dictionary

func _init(source: Shoreline, profile: Profile, overrides: Cages) -> void:
	shoreline = source
	base = profile
	cages = overrides
	reach = base.wave_amplitude if base.waves_enabled else 0.0
	for entry in cages.entries:
		var local_profile: Profile = entry.profile
		if local_profile.waves_enabled:
			reach = maxf(reach, local_profile.wave_amplitude)
	if reach > 0.0:
		_segments_by_cell = Field.segments_by_cell(shoreline.segments, reach)

func at(local: Vector2, world_position: Vector2) -> Callable:
	var cell := Vector2i((local + Vector2.ONE * 0.5).floor())
	if not _segments_by_cell.has(cell) or shoreline.side_at(local) != 1:
		return Callable()
	var distance_squared := INF
	for segment: PackedVector2Array in _segments_by_cell[cell]:
		var nearest := Geometry2D.get_closest_point_to_segment(local, segment[0], segment[1])
		distance_squared = minf(distance_squared, local.distance_squared_to(nearest))
	if distance_squared >= reach * reach:
		return Callable()
	var wall_fade := smoothstep(0.03, 1.15, shoreline.clearance_at(local))
	if wall_fade <= 0.0:
		return Callable()

	# Bake cage weights at placement. The expired marks never query terrain.
	var profiles: Array[Profile] = [base]
	var weights := PackedFloat32Array([1.0])
	for entry in cages.entries:
		var rect: Rect2 = entry.bounds
		var inward := (local - rect.position).min(rect.end - local)
		var edge := minf(inward.x, inward.y)
		if edge < 0.0:
			continue
		var feather: float = entry.feather
		var weight := smoothstep(0.0, feather, edge) if feather > 0.0 else 1.0
		for index in weights.size():
			weights[index] *= 1.0 - weight
		profiles.append(entry.profile)
		weights.append(weight)
	return _contact.bind(world_position, sqrt(distance_squared), wall_fade, profiles, weights)

static func _contact(seconds: float, point: Vector2, distance: float, wall_fade: float,
		profiles: Array[Profile], weights: PackedFloat32Array) -> bool:
	var flooded := 0.0
	for index in profiles.size():
		var profile := profiles[index]
		if weights[index] > 0.0 and profile.waves_enabled and distance < profile.wave_amplitude:
			if _front(profile, point, wall_fade, seconds) >= distance:
				flooded += weights[index]
	return flooded >= 0.5

# Same run-up phase and world-space noise as shore_layers in the coastal shader.
static func _front(profile: Profile, point: Vector2, wall_fade: float, seconds: float) -> float:
	var width := profile.shoreline_blend_width if profile.shallow_extent() > 0.0 else 0.0
	var seaward := maxf(profile.wave_seaward_extent, width * 0.55)
	var time := seconds / profile.wave_period
	var timing := _noise(point * 0.62 + Vector2(time * 0.11, -time * 0.14))
	var shape := _noise(point * 1.35 + Vector2(-time * 0.15, time * 0.19))
	var phase := fposmod(time + (timing - 0.5) * 0.56 * profile.wave_irregularity, 1.0)
	var run_up := profile.wave_amplitude * lerpf(1.0, lerpf(0.32, 1.0, shape), profile.wave_irregularity)
	var front := lerpf(-seaward, run_up, smoothstep(0.0, 0.52, phase))
	front -= smoothstep(0.52, 0.98, phase) * (run_up + seaward)
	return front * wall_fade if width > 0.0 else front

static func _noise(point: Vector2) -> float:
	var cell := Vector2i(point.floor())
	var f := point - Vector2(cell)
	f = f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	return lerpf(lerpf(_hash(cell), _hash(cell + Vector2i.RIGHT), f.x),
		lerpf(_hash(cell + Vector2i.DOWN), _hash(cell + Vector2i.ONE), f.x), f.y)

static func _hash(point: Vector2i) -> float:
	var seed := ((point.x * 0x9e3779b9) ^ (point.y * 0x85ebca6b)) & 0xffffffff
	seed = ((seed ^ (seed >> 16)) * 0x7feb352d) & 0xffffffff
	seed = ((seed ^ (seed >> 15)) * 0x846ca68b) & 0xffffffff
	return float((seed ^ (seed >> 16)) & 0x00ffffff) / 16777216.0
