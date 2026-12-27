extends RefCounted

const Outfit := preload("res://world/outfit_data.gd")
const DIRECTORY := "res://data/outfits"

static func find(outfit_id: String) -> Resource:
	if outfit_id.is_empty():
		return null
	for outfit in _all_outfits():
		if outfit.outfit_id == outfit_id:
			return outfit
	return null

static func available_for_body_type(body_type: String) -> Array[Outfit]:
	var result: Array[Outfit] = []
	for outfit in _all_outfits():
		if outfit.body_type == body_type:
			result.append(outfit)
	return result

static func _all_outfits() -> Array[Outfit]:
	var result: Array[Outfit] = []
	var filenames := ResourceLoader.list_directory(DIRECTORY)
	filenames.sort()
	for filename in filenames:
		if filename.ends_with(".tres"):
			var outfit := load(DIRECTORY.path_join(filename)) as Outfit
			if outfit != null:
				result.append(outfit)
	return result
