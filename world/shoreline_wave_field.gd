extends RefCounted

# Match the canonical terrain chunk size in both the runtime and standalone editor.
const CHUNK_SIZE := 16
const PIXELS_PER_UNIT := 16
const CHUNK_PIXELS := CHUNK_SIZE * PIXELS_PER_UNIT
const FILTER_MARGIN := 1.0 / PIXELS_PER_UNIT

# The shoreline provider supplies segments and a signed domain sampler.
# Rasterize on a single map-local lattice before slicing textures into chunks.
static func build(segments: Array[PackedVector2Array], side_at: Callable, reach: Vector2, clearance_at := Callable()) -> Array[Dictionary]:
	var cells := segments_by_cell(segments, maxf(reach.x, reach.y) + FILTER_MARGIN)
	var chunks: Dictionary = {}
	var format := Image.FORMAT_RGBAH if clearance_at.is_valid() else Image.FORMAT_RGH
	for cell: Vector2i in cells:
		var chunk := Vector2i((Vector2(cell) / CHUNK_SIZE).floor())
		var origin: Vector2i = chunk * CHUNK_PIXELS
		if not chunks.has(chunk):
			chunks[chunk] = {"image": Image.create_empty(CHUNK_PIXELS, CHUNK_PIXELS, false, format),
				"patches": [], "used": Rect2i()}
		var batch: Dictionary = chunks[chunk]
		var offset := cell * PIXELS_PER_UNIT - origin
		var coverage := bake_cell(batch.image, cell, offset, cells[cell], side_at, reach, clearance_at)
		if coverage.has_area():
			var patch := Rect2i(offset + coverage.position, coverage.size)
			batch.used = batch.used.merge(patch) if batch.used.has_area() else patch
			batch.patches.append(Rect2i(patch.position + origin, patch.size))

	var result: Array[Dictionary] = []
	for chunk: Vector2i in chunks:
		var batch: Dictionary = chunks[chunk]
		if batch.patches.is_empty():
			continue
		var used := Rect2i(chunk * CHUNK_PIXELS + batch.used.position, batch.used.size)
		result.append({"chunk": chunk, "used": used, "patches": batch.patches, "image": padded_image(chunks, used, format)})
	return result

static func segments_by_cell(segments: Array[PackedVector2Array], radius: float) -> Dictionary:
	var cells: Dictionary = {}
	for segment in segments:
		var bounds := Rect2(segment[0], Vector2.ZERO).expand(segment[1]).grow(radius)
		var first := Vector2i((bounds.position + Vector2.ONE * 0.5).floor())
		var last := Vector2i((bounds.end + Vector2.ONE * 0.5).floor())
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var cell := Vector2i(x, y)
				if not cells.has(cell):
					cells[cell] = []
				cells[cell].append(segment)
	return cells

static func bake_cell(image: Image, cell: Vector2i, offset: Vector2i, segments: Array, side_at: Callable, reach: Vector2, clearance_at := Callable()) -> Rect2i:
	var min_pixel := Vector2i(PIXELS_PER_UNIT, PIXELS_PER_UNIT)
	var max_pixel := Vector2i.ZERO
	var cell_start := Vector2(cell) - Vector2.ONE * 0.5
	for y in PIXELS_PER_UNIT:
		for x in PIXELS_PER_UNIT:
			var pixel := Vector2i(x, y)
			var point := cell_start + (Vector2(pixel) + Vector2.ONE * 0.5) / PIXELS_PER_UNIT
			var side: int = side_at.call(point)
			if side == 0:
				continue
			var limit := (reach.x if side > 0 else reach.y) + FILTER_MARGIN
			var distance_squared := INF
			for segment: PackedVector2Array in segments:
				var closest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
				distance_squared = minf(distance_squared, point.distance_squared_to(closest))
			if distance_squared > limit * limit:
				continue
			var clearance: float = clearance_at.call(point) if clearance_at.is_valid() else 0.0
			image.set_pixelv(offset + pixel, Color(sqrt(distance_squared) * side, 1.0, clearance))
			min_pixel = min_pixel.min(pixel)
			max_pixel = max_pixel.max(pixel + Vector2i.ONE)
	if min_pixel.x >= max_pixel.x or min_pixel.y >= max_pixel.y:
		return Rect2i()
	# Keep space for the linear filter on either side of the last valid sample.
	return Rect2i(min_pixel, max_pixel - min_pixel).grow(1).intersection(Rect2i(0, 0, PIXELS_PER_UNIT, PIXELS_PER_UNIT))

static func padded_image(chunks: Dictionary, used: Rect2i, format: Image.Format) -> Image:
	var padded := used.grow(1)
	var image := Image.create_empty(padded.size.x, padded.size.y, false, format)
	var first := Vector2i((Vector2(padded.position) / CHUNK_PIXELS).floor())
	var last := Vector2i((Vector2(padded.end - Vector2i.ONE) / CHUNK_PIXELS).floor())
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var key := Vector2i(x, y)
			if not chunks.has(key):
				continue
			var origin := key * CHUNK_PIXELS
			var overlap := padded.intersection(Rect2i(origin, Vector2i(CHUNK_PIXELS, CHUNK_PIXELS)))
			image.blit_rect(chunks[key].image, Rect2i(overlap.position - origin, overlap.size), overlap.position - padded.position)
	return image

static func map_point(pixel: Vector2i) -> Vector2:
	return Vector2(pixel) / PIXELS_PER_UNIT - Vector2.ONE * 0.5
