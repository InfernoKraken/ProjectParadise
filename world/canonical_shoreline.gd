extends RefCounted

const CARDINALS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const CLEARANCE := 1.45
const BANK_TOLERANCE := 0.8

var segments: Array[PackedVector2Array] = []
var grid: Dictionary
var walls: Array
var floor_clip: PackedVector2Array
var _wall_clip: Script
var _barriers: Dictionary = {}
var _water_regions: Dictionary = {}

func _init(region: Dictionary, clipper: Script) -> void:
	_wall_clip = clipper
	grid = region.get("_terrain_grid", {})
	walls = region.get("objects", []).filter(func(object: Variant) -> bool:
		return object is Dictionary and object.get("type", "") == "wall.fence")
	floor_clip = region.get("_habitat_floor_clip", PackedVector2Array())
	_build_barriers(region.get("objects", []))
	for cell: Vector2i in grid:
		if grid[cell] != "water":
			continue
		for direction: Vector2i in CARDINALS:
			if grid.get(cell + direction) != "sand":
				continue
			var normal := Vector2(direction)
			var midpoint := Vector2(cell) + normal * 0.5
			var tangent := normal.orthogonal() * 0.5
			if not _is_artificial_edge(cell, midpoint, tangent.normalized()):
				segments.append(PackedVector2Array([midpoint - tangent, midpoint + tangent]))

func _build_barriers(objects: Array) -> void:
	for object: Variant in objects:
		if not object is Dictionary:
			continue
		if object.get("type") == "wall.fence":
			var points: Array = object.get("points", [])
			for index in range(1, points.size()):
				if object.get("disabled_segments", []).has(index - 1):
					continue
				var a := Vector2(points[index - 1][0], points[index - 1][1])
				var b := Vector2(points[index][0], points[index][1])
				_add_barrier(a, b, 0.17)
		elif object.get("type") == "structure.canal_lock":
			var position: Array = object.get("position", [])
			var size: Array = object.get("size", [])
			if position.size() >= 3 and size.size() >= 3:
				var center := Vector2(position[0], position[2])
				var half_run := Vector2(size[0] * 0.5, 0.0).rotated(-deg_to_rad(float(object.get("rotation_degrees", 0.0))))
				_add_barrier(center - half_run, center + half_run, maxf(0.17, size[2] * 0.5))

func _add_barrier(a: Vector2, b: Vector2, radius: float) -> void:
	if a.is_equal_approx(b):
		return
	var bounds := Rect2(a, Vector2.ZERO).expand(b).grow(CLEARANCE + radius)
	var entry := {"a": a, "b": b, "radius": radius}
	var first := Vector2i((bounds.position + Vector2.ONE * 0.5).floor())
	var last := Vector2i((bounds.end + Vector2.ONE * 0.5).floor())
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var cell := Vector2i(x, y)
			if not _barriers.has(cell):
				_barriers[cell] = []
			_barriers[cell].append(entry)

func _is_artificial_edge(cell: Vector2i, midpoint: Vector2, tangent: Vector2) -> bool:
	for barrier: Dictionary in _barriers.get(cell, []):
		var run: Vector2 = barrier.b - barrier.a
		var direction := run.normalized()
		var along := (midpoint - Vector2(barrier.a)).dot(direction)
		# Include both treads of a canonical staircase along a diagonal bank.
		# A perpendicular wall crossing the beach receives a distance-based fade.
		if absf(direction.dot(tangent)) > 0.68 and along >= 0.0 and along <= run.length():
			if midpoint.distance_to(Geometry2D.get_closest_point_to_segment(midpoint, barrier.a, barrier.b)) <= BANK_TOLERANCE:
				return true
	return false

# Reuse the terrain's exact water clipping, independently of the wall fade.
func side_at(point: Vector2) -> int:
	var cell := Vector2i((point + Vector2.ONE * 0.5).floor())
	var terrain: String = grid.get(cell, "")
	if terrain != "water" and terrain != "sand":
		return 0
	if not floor_clip.is_empty() and not Geometry2D.is_point_in_polygon(point, floor_clip):
		return 0
	if terrain == "water" and _barriers.has(cell):
		if not _water_regions.has(cell):
			_water_regions[cell] = _wall_clip.regions(cell, grid, walls)
		for rect: Rect2 in _water_regions[cell]:
			if rect.has_point(point):
				return -1
		return 0
	return 1 if terrain == "sand" else -1

func clearance_at(point: Vector2) -> float:
	var cell := Vector2i((point + Vector2.ONE * 0.5).floor())
	var clearance := CLEARANCE
	for barrier: Dictionary in _barriers.get(cell, []):
		var closest := Geometry2D.get_closest_point_to_segment(point, barrier.a, barrier.b)
		clearance = minf(clearance, point.distance_to(closest) - float(barrier.radius))
	return maxf(0.0, clearance)

func barrier_sampler() -> Callable:
	return clearance_at if not _barriers.is_empty() else Callable()
