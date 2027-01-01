class_name BattleSceneAnchorRepository
extends RefCounted

const DATA_PATH := "res://data/battle_scenes.json"
const VIEWPORT_ANCHORS := ["SCREEN_TOP", "SCREEN_BOTTOM", "SCREEN_LEFT", "SCREEN_RIGHT", "SCREEN_CENTER"]
const POINT_ANCHORS := ["BACKGROUND_CENTER", "FIELD_CENTER", "ALLY_FIELD", "ENEMY_FIELD"]
const REGION_ANCHORS := ["RANDOM_SCREEN", "RANDOM_GROUND"]
const SINGLES := "singles"
const DOUBLES := "doubles"
const COMBATANT_SLOTS := {
	SINGLES: ["ALLY_1", "FOE_1"],
	DOUBLES: ["ALLY_1", "ALLY_2", "FOE_1", "FOE_2"],
}
const COMBATANT_DEFAULTS := {
	SINGLES: {"ALLY_1": Vector2(0.30, 0.80), "FOE_1": Vector2(0.70, 0.65)},
	DOUBLES: {
		"ALLY_1": Vector2(0.25, 0.80), "ALLY_2": Vector2(0.41, 0.70),
		"FOE_1": Vector2(0.61, 0.55), "FOE_2": Vector2(0.78, 0.68),
	},
}

var scene: Dictionary = {}
var _scenes: Dictionary = {}
var _default_scene := ""


func _init(scene_id := "", path := DATA_PATH) -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not parsed is Dictionary:
		return
	_scenes = parsed.get("scenes", {})
	_default_scene = String(parsed.get("default_scene", ""))
	var selected_id := scene_id if not scene_id.is_empty() else _default_scene
	scene = _scenes.get(selected_id, {})


func select_background(background_path: String) -> void:
	for candidate: Dictionary in _scenes.values():
		if candidate.get("background", "") == background_path:
			scene = candidate
			return
	scene = _scenes.get(_default_scene, {})


func combatant_anchor(layout: String, slot: String, field_size: Vector2) -> Vector2:
	return combatant_point(scene, layout, slot) * field_size / reference_size(scene)


static func combatant_point(document: Dictionary, layout: String, slot: String) -> Vector2:
	var layouts: Variant = document.get("combatant_positions", {})
	var positions: Variant = layouts.get(layout, {}) if layouts is Dictionary else {}
	var value: Variant = positions.get(slot, []) if positions is Dictionary else []
	if valid_combatant_point(value, document):
		return Vector2(float(value[0]), float(value[1]))
	var fraction: Vector2 = COMBATANT_DEFAULTS[layout][slot]
	return fraction * reference_size(document)


static func valid_combatant_point(value: Variant, document: Dictionary) -> bool:
	if not value is Array or value.size() != 2:
		return false
	if not (value[0] is float or value[0] is int) or not (value[1] is float or value[1] is int):
		return false
	return Rect2(Vector2.ZERO, reference_size(document)).has_point(Vector2(float(value[0]), float(value[1])))


func resolve(anchor_name: String, viewport_size: Vector2, item_size := Vector2.ZERO) -> Vector2:
	match anchor_name:
		"SCREEN_TOP": return Vector2((viewport_size.x - item_size.x) * 0.5, 20)
		"SCREEN_BOTTOM": return Vector2((viewport_size.x - item_size.x) * 0.5, viewport_size.y - item_size.y - 20)
		"SCREEN_LEFT": return Vector2(20, (viewport_size.y - item_size.y) * 0.5)
		"SCREEN_RIGHT": return Vector2(viewport_size.x - item_size.x - 20, (viewport_size.y - item_size.y) * 0.5)
		"SCREEN_CENTER": return (viewport_size - item_size) * 0.5
	var scale := viewport_size / reference_size(scene)
	if REGION_ANCHORS.has(anchor_name):
		var region := region_rect(anchor_name)
		var position := Vector2(
			randf_range(region.position.x, maxf(region.position.x, region.end.x - item_size.x / scale.x)),
			randf_range(region.position.y, maxf(region.position.y, region.end.y - item_size.y / scale.y))
		)
		return position * scale
	var values: Array = scene.get("anchors", {}).get(anchor_name, [])
	if values.size() < 2:
		return (viewport_size - item_size) * 0.5
	var point := Vector2(float(values[0]), float(values[1])) * scale
	if anchor_name == "ALLY_FIELD" or anchor_name == "ENEMY_FIELD":
		return point - Vector2(item_size.x * 0.5, item_size.y)
	return point - item_size * 0.5


func point(anchor_name: String) -> Vector2:
	var values: Array = scene.get("anchors", {}).get(anchor_name, [])
	return Vector2(float(values[0]), float(values[1])) if values.size() >= 2 else Vector2.ZERO


func region_rect(anchor_name: String) -> Rect2:
	var value: Dictionary = scene.get("regions", {}).get(anchor_name, {})
	return Rect2(float(value.get("x", 0)), float(value.get("y", 0)), float(value.get("width", 0)), float(value.get("height", 0)))


static func reference_size(document: Dictionary) -> Vector2:
	var values: Variant = document.get("reference_size", [])
	if values is Array and values.size() == 2:
		var dimensions := Vector2(float(values[0]), float(values[1]))
		if dimensions.is_finite() and dimensions.x > 0 and dimensions.y > 0:
			return dimensions
	return Vector2(960, 540)
