extends RefCounted

const BEACH_BLANKET_TYPE := "decal.beach_blanket"
const BEACH_BLANKET_SURFACE_Y := 0.45
const BEACH_BLANKET_ASPECT := 126.0 / 47.0

static func legacy_blanket_size(record: Dictionary) -> Vector3:
	var type_id := String(record.get("type", ""))
	if type_id != "asset.beach_blanket" and not type_id.begins_with("asset.beach_beach_blanket_"):
		return Vector3.ZERO
	# Keep the visible width and projected height of older billboard placements.
	var height := float(record.get("height", 0.0))
	if height <= 0.0:
		var size: Variant = record.get("size", [])
		var width := float(size[0]) if size is Array and not size.is_empty() else 1.0
		height = width / BEACH_BLANKET_ASPECT
	return Vector3(height * BEACH_BLANKET_ASPECT, 0.02, height / sqrt(0.5))
