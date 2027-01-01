class_name BattleSceneAnchorCanvas
extends Control

signal document_changed(before: Dictionary)
signal anchor_picked(id: String)

const Repository := preload("res://battle/battle_scene_anchor_repository.gd")
const Geometry := preload("res://battle/battle_sprite_geometry.gd")
const PREVIEW_ART := {
	"ALLY_1": preload("res://assets/fakemon/battle/Scorchick_Player.png"),
	"ALLY_2": preload("res://assets/fakemon/battle/Sylvafin_Player.png"),
	"FOE_1": preload("res://assets/fakemon/battle/Dartlet_Wild.png"),
	"FOE_2": preload("res://assets/fakemon/battle/Skeeter_Wild.png"),
}

var background: Texture2D
var document: Dictionary = {}
var selected_anchor := "BACKGROUND_CENTER"
var combatant_layout := ""
var dragging := false
var resizing := false
var drag_offset := Vector2.ZERO
var combatant_drag_started := false


func _ready() -> void:
	custom_minimum_size = Vector2(320, 240)
	mouse_default_cursor_shape = Control.CURSOR_CROSS


func set_document(texture: Texture2D, value: Dictionary) -> void:
	background = texture
	document = value.duplicate(true)
	dragging = false
	resizing = false
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("20242b"))
	if background == null:
		return
	var image_rect := _background_rect()
	draw_texture_rect(background, image_rect, false)
	if not combatant_layout.is_empty():
		_draw_combatants(image_rect)
		return
	for anchor_name: String in Repository.POINT_ANCHORS:
		var point := _point_to_screen(_point(anchor_name), image_rect)
		var color := Color("56e0ff") if selected_anchor == anchor_name else Color("ffdf5d")
		draw_circle(point, 7, Color(color, 0.35))
		draw_arc(point, 8, 0, TAU, 20, color, 2)
		draw_string(ThemeDB.fallback_font, point + Vector2(12, -8), anchor_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color)
	for region_name: String in Repository.REGION_ANCHORS:
		var region := _region_to_screen(_region(region_name), image_rect)
		var color := Color("56e0ff") if selected_anchor == region_name else Color("ff9f5d")
		draw_rect(region, Color(color, 0.12), true)
		draw_rect(region, color, false, 2)
		draw_rect(Rect2(region.end - Vector2(6, 6), Vector2(12, 12)), color, true)
		draw_string(ThemeDB.fallback_font, region.position + Vector2(8, 20), region_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color)
	for viewport_name: String in Repository.VIEWPORT_ANCHORS:
		var point := _viewport_point(viewport_name, image_rect)
		draw_circle(point, 4, Color(0.8, 0.85, 0.9, 0.7))
		draw_string(ThemeDB.fallback_font, point + Vector2(7, -5), "%s (auto)" % viewport_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.85, 0.9, 0.8))


func slot_label(slot: String) -> String:
	if combatant_layout == Repository.SINGLES:
		return "Ally" if slot.begins_with("ALLY") else "Foe"
	return slot.replace("_", " ").capitalize()


func _draw_combatants(image_rect: Rect2) -> void:
	var slots: Array = Repository.COMBATANT_SLOTS[combatant_layout]
	for slot: String in slots:
		draw_texture_rect(PREVIEW_ART[slot], _combatant_sprite_rect(slot, image_rect), false)
	for slot: String in slots:
		var point := _combatant_marker(slot, image_rect)
		var color := Color("#56e0ff") if slot == selected_anchor else Color("#ffdf5d")
		draw_circle(point, 7, Color("#142020"))
		draw_arc(point, 7, 0, TAU, 24, color, 2, true)
		var label_position := point + Vector2(11, 6)
		draw_string_outline(ThemeDB.fallback_font, label_position, slot_label(slot), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color("#142020"))
		draw_string(ThemeDB.fallback_font, label_position, slot_label(slot), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)


func _combatant_sprite_rect(slot: String, image_rect: Rect2) -> Rect2:
	var texture: Texture2D = PREVIEW_ART[slot]
	var limit := Geometry.MAX_DOUBLE_BATTLE_ART_DIMENSION if combatant_layout == Repository.DOUBLES else Geometry.MAX_BATTLE_ART_DIMENSION
	var draw_size := Geometry.processed_size(texture.get_size(), limit) * (image_rect.size.y / 540.0)
	var marker := _combatant_marker(slot, image_rect)
	return Rect2(marker - Vector2(draw_size.x * 0.5, draw_size.y), draw_size)


func _combatant_marker(slot: String, image_rect: Rect2) -> Vector2:
	return _point_to_screen(Repository.combatant_point(document, combatant_layout, slot), image_rect)


func _gui_input(event: InputEvent) -> void:
	if background == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var image_rect := _background_rect()
		if event.pressed and image_rect.has_point(event.position):
			drag_offset = Vector2.ZERO
			combatant_drag_started = false
			if not combatant_layout.is_empty():
				var slot := _pick_combatant(event.position, image_rect)
				if slot.is_empty():
					return
				selected_anchor = slot
				anchor_picked.emit(slot)
				drag_offset = _combatant_marker(slot, image_rect) - event.position
				dragging = true
				queue_redraw()
				return
			document_changed.emit(document.duplicate(true))
			dragging = true
			if Repository.REGION_ANCHORS.has(selected_anchor):
				var shown := _region_to_screen(_region(selected_anchor), _background_rect())
				resizing = event.position.distance_to(shown.end) <= 18.0
			_apply_pointer(event.position)
		else:
			dragging = false
			resizing = false
	elif event is InputEventMouseMotion and dragging:
		if not combatant_layout.is_empty() and not combatant_drag_started:
			document_changed.emit(document.duplicate(true))
			combatant_drag_started = true
		_apply_pointer(event.position + drag_offset)


func _pick_combatant(pointer: Vector2, image_rect: Rect2) -> String:
	var slots: Array = Repository.COMBATANT_SLOTS[combatant_layout]
	for slot: String in slots:
		if pointer.distance_to(_combatant_marker(slot, image_rect)) <= 12.0:
			return slot
	for index in range(slots.size() - 1, -1, -1):
		var slot: String = slots[index]
		if _combatant_sprite_rect(slot, image_rect).has_point(pointer):
			return slot
	return ""


func _apply_pointer(screen_position: Vector2) -> void:
	var image_rect := _background_rect()
	var point := _screen_to_point(screen_position, image_rect)
	var reference := _reference_size()
	point = point.clamp(Vector2.ZERO, reference)
	if not combatant_layout.is_empty():
		var all_positions: Dictionary = document.get_or_add("combatant_positions", {})
		var positions: Dictionary = all_positions.get_or_add(combatant_layout, {})
		positions[selected_anchor] = [clampi(roundi(point.x), 0, ceili(reference.x) - 1), clampi(roundi(point.y), 0, ceili(reference.y) - 1)]
	elif Repository.POINT_ANCHORS.has(selected_anchor):
		document.anchors[selected_anchor] = [roundi(point.x), roundi(point.y)]
	else:
		var region := _region(selected_anchor)
		if resizing:
			region.size = Vector2(maxf(1, point.x - region.position.x), maxf(1, point.y - region.position.y))
		else:
			region.position = (point - region.size * 0.5).clamp(Vector2.ZERO, reference - region.size)
		document.regions[selected_anchor] = {"x": roundi(region.position.x), "y": roundi(region.position.y), "width": roundi(region.size.x), "height": roundi(region.size.y)}
	queue_redraw()


func _background_rect() -> Rect2:
	var available := size - Vector2(32, 32)
	var texture_size := background.get_size()
	var scale_factor := minf(available.x / texture_size.x, available.y / texture_size.y)
	var draw_size := texture_size * scale_factor
	return Rect2((size - draw_size) * 0.5, draw_size)


func _reference_size() -> Vector2:
	return Repository.reference_size(document)


func _point(name: String) -> Vector2:
	var values: Array = document.get("anchors", {}).get(name, [0, 0])
	return Vector2(float(values[0]), float(values[1]))


func _region(name: String) -> Rect2:
	var value: Dictionary = document.get("regions", {}).get(name, {})
	return Rect2(float(value.get("x", 0)), float(value.get("y", 0)), float(value.get("width", 1)), float(value.get("height", 1)))


func _point_to_screen(point: Vector2, image_rect: Rect2) -> Vector2:
	return image_rect.position + point * image_rect.size / _reference_size()


func _screen_to_point(point: Vector2, image_rect: Rect2) -> Vector2:
	return (point - image_rect.position) * _reference_size() / image_rect.size


func _region_to_screen(region: Rect2, image_rect: Rect2) -> Rect2:
	return Rect2(_point_to_screen(region.position, image_rect), region.size * image_rect.size / _reference_size())


func _viewport_point(name: String, image_rect: Rect2) -> Vector2:
	match name:
		"SCREEN_TOP": return Vector2(image_rect.get_center().x, image_rect.position.y + 20 * image_rect.size.y / _reference_size().y)
		"SCREEN_BOTTOM": return Vector2(image_rect.get_center().x, image_rect.end.y - 20 * image_rect.size.y / _reference_size().y)
		"SCREEN_LEFT": return Vector2(image_rect.position.x + 20 * image_rect.size.x / _reference_size().x, image_rect.get_center().y)
		"SCREEN_RIGHT": return Vector2(image_rect.end.x - 20 * image_rect.size.x / _reference_size().x, image_rect.get_center().y)
		_: return image_rect.get_center()
