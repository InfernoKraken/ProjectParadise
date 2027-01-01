class_name BattleSceneAnchorEditor
extends HBoxContainer

const Repository := preload("res://battle/battle_scene_anchor_repository.gd")
const SceneCanvasScript := preload("res://tools/fakemon_anchor_editor/battle_scene_canvas.gd")

var scene_option: OptionButton
var mode_option: OptionButton
var anchor_list: ItemList
var canvas: BattleSceneAnchorCanvas
var help: Label
var status_label: Label
var data_path := Repository.DATA_PATH
var data: Dictionary = {}
var scene_id := ""
var undo_stack: Array[Dictionary] = []


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_ui()
	_load_data()


func _build_ui() -> void:
	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 260
	add_child(sidebar)
	var heading := Label.new()
	heading.text = "Battle scene"
	sidebar.add_child(heading)
	scene_option = OptionButton.new()
	scene_option.item_selected.connect(_select_scene)
	sidebar.add_child(scene_option)

	mode_option = OptionButton.new()
	for title: String in ["Visual effects", "Singles positions", "Doubles positions"]:
		mode_option.add_item(title)
	mode_option.item_selected.connect(_select_mode)
	sidebar.add_child(mode_option)

	anchor_list = ItemList.new()
	anchor_list.custom_minimum_size.y = 144
	anchor_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	anchor_list.item_selected.connect(_select_anchor)
	sidebar.add_child(anchor_list)
	help = Label.new()
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sidebar.add_child(help)
	_add_button(sidebar, "Undo", _undo)
	_add_button(sidebar, "Save Scene Anchors", _save)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sidebar.add_child(status_label)
	canvas = SceneCanvasScript.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.document_changed.connect(_record_undo)
	canvas.anchor_picked.connect(_select_from_canvas)
	add_child(canvas)


func _add_button(parent: Control, label: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.pressed.connect(callback)
	parent.add_child(button)


func _load_data() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if not parsed is Dictionary:
		status_label.text = "Could not load %s." % data_path
		return
	data = parsed
	var names: Array = data.get("scenes", {}).keys()
	names.sort()
	for name: String in names:
		scene_option.add_item(name)
	if scene_option.item_count > 0:
		var default_index := maxi(names.find(data.get("default_scene", "")), 0)
		scene_option.select(default_index)
		_select_scene(default_index)


func _select_scene(index: int) -> void:
	if not scene_id.is_empty():
		data.scenes[scene_id] = canvas.document.duplicate(true)
	scene_id = scene_option.get_item_text(index)
	undo_stack.clear()
	var scene: Dictionary = data.scenes[scene_id]
	var texture := load(String(scene.get("background", ""))) as Texture2D
	canvas.set_document(texture, scene)
	_select_mode(mode_option.selected)
	status_label.text = scene_id.replace("_", " ").capitalize()


func _select_mode(index: int) -> void:
	var layout: String = ["", Repository.SINGLES, Repository.DOUBLES][index]
	canvas.combatant_layout = layout
	anchor_list.clear()
	var first_editable := 0
	if layout.is_empty():
		help.text = "Drag points or regions to move them. Drag the lower-right handle to resize a region."
		for name: String in Repository.VIEWPORT_ANCHORS:
			anchor_list.add_item("◆ %s (automatic)" % name)
			anchor_list.set_item_disabled(anchor_list.item_count - 1, true)
		first_editable = Repository.VIEWPORT_ANCHORS.size()
		for name: String in Repository.POINT_ANCHORS:
			_add_anchor_item(name, "● %s" % name)
		for name: String in Repository.REGION_ANCHORS:
			_add_anchor_item(name, "▭ %s (region)" % name)
	else:
		help.text = "Drag a preview Fakemon or its foot marker to place that slot."
		for slot: String in Repository.COMBATANT_SLOTS[layout]:
			_add_anchor_item(slot, canvas.slot_label(slot))
	anchor_list.select(first_editable)
	_select_anchor(first_editable)


func _add_anchor_item(id: String, label: String) -> void:
	anchor_list.add_item(label)
	anchor_list.set_item_metadata(anchor_list.item_count - 1, id)


func _select_from_canvas(id: String) -> void:
	for index in anchor_list.item_count:
		if anchor_list.get_item_metadata(index) == id:
			anchor_list.select(index)
			_select_anchor(index)
			return


func _select_anchor(index: int) -> void:
	var metadata = anchor_list.get_item_metadata(index)
	if metadata != null:
		canvas.selected_anchor = String(metadata)
		canvas.queue_redraw()


func _record_undo(before: Dictionary) -> void:
	undo_stack.append(before)
	if undo_stack.size() > 30:
		undo_stack.pop_front()
	status_label.text = "Unsaved changes"


func _undo() -> void:
	if undo_stack.is_empty():
		return
	canvas.document = undo_stack.pop_back()
	canvas.queue_redraw()
	status_label.text = "Last scene-anchor edit undone."


func _save() -> void:
	if scene_id.is_empty():
		return
	data.scenes[scene_id] = canvas.document.duplicate(true)
	for id: String in data.scenes:
		var errors := _validate(data.scenes[id])
		if not errors.is_empty():
			status_label.text = "%s could not be saved.\n%s" % [id, "\n".join(errors)]
			return
	var file := FileAccess.open(data_path, FileAccess.WRITE)
	if file == null:
		status_label.text = "Could not write %s." % data_path
		return
	file.store_string(JSON.stringify(data, "  ") + "\n")
	status_label.text = "Saved battle scene anchors and combatant positions."


static func _validate(scene: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var size_values: Array = scene.get("reference_size", [])
	if size_values.size() < 2 or float(size_values[0]) <= 0 or float(size_values[1]) <= 0:
		errors.append("reference_size must contain a positive width and height.")
		return errors
	var bounds := Rect2(Vector2.ZERO, Vector2(float(size_values[0]), float(size_values[1])))
	for name: String in Repository.POINT_ANCHORS:
		var value: Array = scene.get("anchors", {}).get(name, [])
		if value.size() < 2:
			errors.append("Point anchor '%s' is missing." % name)
		elif not bounds.has_point(Vector2(float(value[0]), float(value[1]))):
			errors.append("Point anchor '%s' lies outside the reference bounds." % name)
	for name: String in Repository.REGION_ANCHORS:
		var value: Dictionary = scene.get("regions", {}).get(name, {})
		var region := Rect2(float(value.get("x", -1)), float(value.get("y", -1)), float(value.get("width", 0)), float(value.get("height", 0)))
		if region.size.x <= 0 or region.size.y <= 0:
			errors.append("Region '%s' must have positive width and height." % name)
		elif not bounds.encloses(region):
			errors.append("Region '%s' lies outside the reference bounds." % name)
	var layouts: Variant = scene.get("combatant_positions", {})
	if not layouts is Dictionary:
		errors.append("Combatant positions must be grouped by battle format.")
		return errors
	for layout: String in Repository.COMBATANT_SLOTS:
		var positions: Variant = layouts.get(layout, {})
		if not positions is Dictionary:
			errors.append("%s positions must be grouped by slot." % layout.capitalize())
			continue
		for slot: String in Repository.COMBATANT_SLOTS[layout]:
			if positions.has(slot) and not Repository.valid_combatant_point(positions[slot], scene):
				errors.append("%s %s lies outside the reference bounds or has invalid coordinates." % [layout.capitalize(), slot])
	return errors
