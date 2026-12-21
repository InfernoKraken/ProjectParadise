extends RefCounted

# A projected actor is a visual subtree, not just its base texture. Platform
# passes must carry every attachment, its local transform and its material.
# Geometry resources stay shared; nodes are created only when topology changes.
const CANVAS_PROPERTIES := [
	"visible", "modulate", "self_modulate", "material", "use_parent_material",
	"show_behind_parent", "z_index", "z_as_relative", "visibility_layer",
	"light_mask", "texture_filter", "texture_repeat", "clip_children",
]
const SPRITE_PROPERTIES := [
	"texture", "centered", "offset", "flip_h", "flip_v", "hframes", "vframes",
	"frame", "region_enabled", "region_rect", "region_filter_clip_enabled",
]

static func sync(proxy: Sprite2D, source: Sprite2D) -> void:
	_sync_node(proxy, source, false)
	# The proxy belongs to a different sorting root; children retain local space.
	if proxy.global_transform != source.global_transform:
		proxy.global_transform = source.global_transform

static func _sync_node(proxy: Node, source: Node, copy_transform: bool = true) -> void:
	if copy_transform and source is Node2D and proxy is Node2D:
		if proxy.transform != source.transform:
			proxy.transform = source.transform
	if source is CanvasItem:
		_copy_properties(proxy, source, CANVAS_PROPERTIES)
	if source is Sprite2D:
		_copy_properties(proxy, source, SPRITE_PROPERTIES)
	var children := source.get_children()
	var source_ids: Array[int] = []
	for child in children:
		source_ids.append(child.get_instance_id())
	if proxy.get_meta("actor_visual_children", []) != source_ids:
		for child in proxy.get_children():
			proxy.remove_child(child)
			child.free()
		for child in children:
			# No scripts, groups or signal connections: these are render replicas.
			proxy.add_child(child.duplicate(0))
		proxy.set_meta("actor_visual_children", source_ids)
	for index in children.size():
		_sync_node(proxy.get_child(index), children[index])

static func _copy_properties(proxy: Object, source: Object, properties: Array) -> void:
	for property: String in properties:
		var value: Variant = source.get(property)
		if proxy.get(property) != value:
			proxy.set(property, value)
