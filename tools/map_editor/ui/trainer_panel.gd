extends VBoxContainer

signal checkpoint_requested
signal catalog_changed
signal save_requested
signal delete_requested(id: String)
signal npc_open_requested(row: Dictionary, script: bool)
signal assignment_requested(row: Dictionary, id: String)

var model: RefCounted
var visuals: RefCounted
var script_panel: Control
var root: String
var usage: Dictionary
var trainer_id := ""
var roster: ItemList
var search: LineEdit
var usage_filter: OptionButton
var filter_map: OptionButton
var details: VBoxContainer
var warnings: Label
var map_picker: OptionButton
var npc_picker: OptionButton
var npc_details: VBoxContainer
var rematch_options: VBoxContainer
var rematch_preview: Label
var target_map := ""
var target_key := ""
var thumbnails := {}


func setup(game_root: String, catalog: RefCounted, resolver: RefCounted, scripts: Control) -> void:
	name = "Trainers"
	root = game_root
	model = catalog
	visuals = resolver
	script_panel = scripts
	var actions := HFlowContainer.new()
	add_child(actions)
	_button(actions, "New", func(): _create(false))
	_button(actions, "Duplicate", func(): _create(true))
	_button(actions, "Delete", func(): if not trainer_id.is_empty(): delete_requested.emit(trainer_id))
	_button(actions, "Save Catalog", func(): save_requested.emit())
	search = LineEdit.new()
	search.placeholder_text = "Search trainer names or IDs"
	search.text_changed.connect(func(_value): _refresh_roster())
	add_child(search)
	var filters := HBoxContainer.new()
	add_child(filters)
	usage_filter = OptionButton.new()
	for label in ["All trainers", "Assigned", "Unused"]:
		usage_filter.add_item(label)
	usage_filter.item_selected.connect(func(_index): _refresh_roster())
	filters.add_child(usage_filter)
	filter_map = OptionButton.new()
	filter_map.fit_to_longest_item = false
	filter_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_map.item_selected.connect(func(_index): _refresh_roster())
	filters.add_child(filter_map)
	roster = ItemList.new()
	roster.custom_minimum_size.y = 125
	roster.item_selected.connect(func(index): select_trainer(str(roster.get_item_metadata(index))))
	add_child(roster)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	details = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(details)


func refresh(new_usage: Dictionary, current_path: String) -> void:
	usage = new_usage
	var filter := _picked(filter_map)
	_fill_maps(filter_map, "All maps", filter)
	if target_map.is_empty():
		target_map = current_path
	_refresh_roster()
	_render_details()


func select_trainer(id: String) -> void:
	trainer_id = id
	_refresh_roster()
	_render_details()


func _refresh_roster() -> void:
	roster.clear()
	if usage.is_empty():
		return
	var ids: Array = model.trainers().keys()
	ids.sort_custom(func(a, b): return _trainer_name(a).nocasecmp_to(_trainer_name(b)) < 0)
	var query := search.text.strip_edges().to_lower()
	var map := _picked(filter_map)
	for id: String in ids:
		var label := _trainer_name(id)
		if not query.is_empty() and not (label + " " + id).to_lower().contains(query):
			continue
		var rows: Array = usage.references.get(id, [])
		if (usage_filter.selected == 1 and rows.is_empty()) or (usage_filter.selected == 2 and not rows.is_empty()):
			continue
		if not map.is_empty() and not rows.any(func(row): return row.file == map):
			continue
		var trainer: Variant = model.trainers()[id]
		var flagged: bool = not trainer is Dictionary or not model.trainer_warnings(trainer).is_empty() or model.assignment_count(rows) > 1
		var index := roster.add_item(("%s  ⚠" % label if flagged else label) + "  ·  " + id)
		roster.set_item_metadata(index, id)
		if id == trainer_id:
			roster.select(index)


func _render_details() -> void:
	_clear(details)
	var problem: String = model.catalog_problem()
	if not problem.is_empty():
		_label(details, problem)
	var trainer: Variant = model.trainers().get(trainer_id)
	if trainer is Dictionary:
		_label(details, "Trainer ID  " + trainer_id)
		_label(details, "Display name")
		var display_name := LineEdit.new()
		display_name.text = str(trainer.get("name", ""))
		details.add_child(display_name)
		_bind_text(display_name, "name")
		_label(details, "Personality")
		var personality_picker := OptionButton.new()
		personality_picker.name = "TrainerPersonality"
		personality_picker.tooltip_text = "Random assigns a color per NPC using the adventure's saved seed."
		for personality: String in model.personality_rules.OPTIONS:
			personality_picker.add_item(personality)
		personality_picker.select(model.personality_rules.OPTIONS.find(trainer.get("personality", model.personality_rules.DEFAULT)))
		personality_picker.item_selected.connect(func(index: int):
			checkpoint_requested.emit()
			trainer["personality"] = personality_picker.get_item_text(index)
			_mark_changed())
		details.add_child(personality_picker)
		_label(details, "Pre-battle dialogue (one page per line)")
		var dialogue := TextEdit.new()
		dialogue.custom_minimum_size.y = 100
		var pages: Variant = trainer.get("dialogue", [])
		if pages is Array:
			dialogue.text = "\n".join(PackedStringArray(pages))
		details.add_child(dialogue)
		_bind_text(dialogue, "dialogue")
		var doubles := CheckBox.new()
		doubles.text = "Double battle"
		doubles.tooltip_text = "The player can field one Fakemon alongside a trainer companion."
		doubles.button_pressed = trainer.get("battle_format", "single") == "double"
		doubles.toggled.connect(func(enabled: bool):
			checkpoint_requested.emit()
			trainer["battle_format"] = "double" if enabled else "single"
			_mark_changed())
		details.add_child(doubles)
		var payout_row := HBoxContainer.new()
		details.add_child(payout_row)
		_label(payout_row, "Payout rate").size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var payout_rate := SpinBox.new()
		payout_rate.name = "TrainerPayoutRate"
		payout_rate.min_value = 0
		payout_rate.max_value = 100
		payout_rate.allow_greater = true
		payout_rate.step = 0.01
		payout_rate.value = model.payout_rules.rate(trainer)
		payout_rate.tooltip_text = "Tation multiplier for this trainer's team. Wins and losses use the same payout."
		payout_rate.value_changed.connect(func(value: float):
			checkpoint_requested.emit()
			trainer["payout_rate"] = value
			_mark_changed())
		payout_row.add_child(payout_rate)
		_render_team(trainer)
		_render_rematch(trainer)
		_render_assignments()
	elif not trainer_id.is_empty() and model.trainers().has(trainer_id):
		_label(details, "Trainer %s has a malformed definition." % trainer_id)
	else:
		_label(details, "Select a trainer or create one.")
	warnings = _label(details, "")
	_refresh_warnings()


func _bind_text(control: Control, field: String) -> void:
	var id := trainer_id
	var session := {"checkpoint": false}
	control.focus_entered.connect(func(): session.checkpoint = false)
	var edit := func(value: Variant):
		var trainer: Variant = model.trainers().get(id)
		if not trainer is Dictionary or trainer.get(field) == value:
			return
		if not session.checkpoint:
			checkpoint_requested.emit()
			session.checkpoint = true
		trainer[field] = value
		_mark_changed()
	if control is LineEdit:
		control.text_changed.connect(edit)
	else:
		control.text_changed.connect(func(): edit.call(Array(control.text.split("\n", false))))


func _render_team(trainer: Dictionary) -> void:
	var team: Variant = trainer.get("team", [])
	if not team is Array:
		team = []
	_label(details, "Team  %d / %d" % [team.size(), model.rematch_rules.MAX_TEAM_SIZE])
	for index in team.size():
		var row := HBoxContainer.new()
		details.add_child(row)
		var member: Dictionary = team[index] if team[index] is Dictionary else {}
		var reference: Variant = member.get("fakemon")
		var mon: Dictionary = model.species_for(reference)
		row.add_child(_preview(_species_texture(mon), 38))
		var picker := OptionButton.new()
		picker.fit_to_longest_item = false
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if mon.is_empty():
			picker.add_item("Missing species" if reference == null else "Missing: " + str(reference))
			picker.set_item_disabled(0, true)
		for species: Variant in model.species:
			if not species is Dictionary or not species.has("name"):
				continue
			var item := picker.item_count
			picker.add_item(str(species.name))
			picker.set_item_metadata(item, str(species.name))
			if species == mon:
				picker.select(item)
		picker.item_selected.connect(func(item): _edit_team(index, "fakemon", picker.get_item_metadata(item)))
		row.add_child(picker)
		var level := SpinBox.new()
		level.min_value = 1
		level.max_value = model.rematch_rules.MAX_LEVEL
		level.step = 1
		level.tooltip_text = "Level"
		var actual_level: Variant = member.get("level", mon.get("level", 5))
		level.value = float(actual_level) if str(actual_level).is_valid_float() else 1.0
		if not str(actual_level).is_valid_float() or level.value != float(actual_level):
			level.tooltip_text = "Stored level: " + str(actual_level)
		level.value_changed.connect(func(value): _edit_team(index, "level", int(value)))
		row.add_child(level)
		_button(row, "↑", func(): _edit_team(index, "move", index - 1)).disabled = index == 0
		_button(row, "↓", func(): _edit_team(index, "move", index + 1)).disabled = index == team.size() - 1
		_button(row, "×", func(): _edit_team(index, "remove")).tooltip_text = "Remove team member"
	var add := _button(details, "Add Fakemon", func(): _edit_team(-1, "add"))
	add.disabled = team.size() >= model.rematch_rules.MAX_TEAM_SIZE or model.species.is_empty()


func _edit_team(index: int, field: String, value: Variant = null) -> void:
	var trainer: Variant = model.trainers().get(trainer_id)
	if not trainer is Dictionary:
		return
	var stored: Variant = trainer.get("team", [])
	var team: Array = stored.duplicate(true) if stored is Array else []
	checkpoint_requested.emit()
	match field:
		"add": team.append({"fakemon": model.species[0].name, "level": 5})
		"remove": team.remove_at(index)
		"move":
			var member: Variant = team.pop_at(index)
			team.insert(int(value), member)
		_:
			if not team[index] is Dictionary:
				team[index] = {"level": 5}
			team[index][field] = value
	trainer["team"] = team
	_mark_changed()
	if field != "level":
		_render_details()
	else:
		_refresh_rematch_preview(trainer)


func _render_rematch(trainer: Dictionary) -> void:
	var enabled := CheckBox.new()
	enabled.name = "RematchEnabled"
	enabled.text = "Rematch enabled"
	enabled.button_pressed = model.rematch_rules.enabled(trainer)
	details.add_child(enabled)
	rematch_options = VBoxContainer.new()
	details.add_child(rematch_options)
	rematch_options.visible = enabled.button_pressed
	var bonus_row := HBoxContainer.new()
	rematch_options.add_child(bonus_row)
	var bonus_label := _label(bonus_row, "Level bonus")
	bonus_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bonus := SpinBox.new()
	bonus.name = "RematchLevelBonus"
	bonus.min_value = 0
	bonus.max_value = model.rematch_rules.MAX_LEVEL - 1
	bonus.allow_greater = true
	bonus.step = 1
	var stored_bonus: Variant = trainer.get("rematch_level_bonus", 0)
	if (stored_bonus is int or stored_bonus is float) and is_finite(float(stored_bonus)):
		bonus.value = float(stored_bonus)
	bonus_row.add_child(bonus)
	var evolve := CheckBox.new()
	evolve.name = "RematchAutoEvolve"
	evolve.text = "Auto-evolve at the rematch level"
	evolve.button_pressed = model.rematch_rules.auto_evolve(trainer)
	rematch_options.add_child(evolve)
	rematch_preview = _label(rematch_options, "")
	rematch_preview.name = "RematchTeamPreview"
	_refresh_rematch_preview(trainer)
	enabled.toggled.connect(func(value):
		rematch_options.visible = value
		_edit_rematch(trainer, "rematch_enabled", value))
	bonus.value_changed.connect(func(value): _edit_rematch(trainer, "rematch_level_bonus", value))
	evolve.toggled.connect(func(value): _edit_rematch(trainer, "rematch_auto_evolve", value))


func _edit_rematch(trainer: Dictionary, field: String, value: Variant) -> void:
	checkpoint_requested.emit()
	trainer[field] = value
	_mark_changed()
	_refresh_rematch_preview(trainer)


func _refresh_rematch_preview(trainer: Dictionary) -> void:
	if not model.rematch_rules.enabled(trainer):
		return
	var resolved: Dictionary = model.rematch_preview(trainer)
	var entries := PackedStringArray()
	for row: Dictionary in resolved.rows:
		entries.append("%s Lv. %d" % [str(model.species[row.species_index].name), int(row.level)])
	var text := "Rematch team · " + (" · ".join(entries) if not entries.is_empty() else "No valid team members")
	if not resolved.warnings.is_empty():
		text += "\n" + "\n".join(resolved.warnings)
	rematch_preview.text = text


func _render_assignments() -> void:
	_label(details, "NPC assignments")
	var assigned: Array = usage.references.get(trainer_id, [])
	for row: Dictionary in assigned:
		var label := "%s · %s" % [str(usage.maps.get(row.file, row.file.get_file())), _npc_label(row)]
		var button := _button(details, label, func(): _preview_assignment(row))
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = label
	if assigned.is_empty():
		_label(details, "Unused trainer")
	map_picker = OptionButton.new()
	map_picker.fit_to_longest_item = false
	_fill_maps(map_picker, "Choose a map", target_map)
	map_picker.item_selected.connect(func(_index):
		target_map = _picked(map_picker)
		target_key = ""
		_fill_npcs())
	details.add_child(map_picker)
	npc_picker = OptionButton.new()
	npc_picker.fit_to_longest_item = false
	npc_picker.item_selected.connect(func(_index):
		var row: Dictionary = npc_picker.get_selected_metadata()
		target_key = _row_key(row)
		_render_npc(row))
	details.add_child(npc_picker)
	npc_details = VBoxContainer.new()
	details.add_child(npc_details)
	_fill_npcs()


func _preview_assignment(row: Dictionary) -> void:
	target_map = row.file
	target_key = _row_key(row)
	_fill_maps(map_picker, "Choose a map", target_map)
	_fill_npcs()


func _fill_npcs() -> void:
	npc_picker.clear()
	var picked := {}
	for row: Dictionary in usage.rows:
		if row.file != target_map or (row.kind == "orphan" and row.trainer_id != trainer_id):
			continue
		var index := npc_picker.item_count
		npc_picker.add_item(_npc_label(row))
		npc_picker.set_item_metadata(index, row)
		if _row_key(row) == target_key:
			npc_picker.select(index)
			picked = row
	if picked.is_empty() and npc_picker.item_count > 0:
		picked = npc_picker.get_item_metadata(0)
		npc_picker.select(0)
		target_key = _row_key(picked)
	npc_picker.disabled = npc_picker.item_count == 0
	_render_npc(picked)


func _render_npc(row: Dictionary) -> void:
	_clear(npc_details)
	if row.is_empty():
		return
	if row.kind == "orphan":
		_label(npc_details, row.label)
		_button(npc_details, "Clear orphaned assignment", func(): assignment_requested.emit(row, ""))
		return
	var header := HBoxContainer.new()
	npc_details.add_child(header)
	var image: Texture2D = visuals.texture_for(str(row.definition.get("type", "")),
		str(row.definition.get("sprite", "")), str(row.record.get("facing", "down")))
	header.add_child(_preview(image, 62))
	var caption := _label(header, row.label + ("\nNo sprite available" if image == null else ""))
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(header, "Open NPC", func(): npc_open_requested.emit(row, false))
	if row.definition.get("type") == "vehicle":
		_label(npc_details, "Vehicles cannot start trainer battles.")
		if row.trainer_id == trainer_id:
			_button(npc_details, "Unassign trainer", func(): assignment_requested.emit(row, ""))
		return
	if row.trainer_id != trainer_id:
		var button := _button(npc_details, "Assign trainer" if row.trainer_id.is_empty() else "Replace " + row.trainer_id,
			func(): assignment_requested.emit(row, trainer_id))
		button.disabled = not model.catalog_problem().is_empty()
	else:
		_button(npc_details, "Unassign trainer", func(): assignment_requested.emit(row, ""))
	var block: String = row.block
	if not block.is_empty():
		_label(npc_details, "OnInteract · %s\nThe NPC script takes precedence over the battle prompt." % block)
		var excerpt: String = script_panel.block_source(row.source, block)
		if excerpt.is_empty():
			_label(npc_details, "The linked Block is missing from this map script.")
		else:
			var preview := CodeEdit.new()
			preview.editable = false
			preview.custom_minimum_size.y = 100
			preview.text = excerpt.strip_edges()
			npc_details.add_child(preview)
	else:
		_label(npc_details, "OnInteract · No script block")
	if row.script_editable:
		_button(npc_details, "Open NPC script", func(): npc_open_requested.emit(row, true))


func _refresh_warnings() -> void:
	var messages := PackedStringArray()
	var trainer: Variant = model.trainers().get(trainer_id)
	if trainer is Dictionary:
		messages.append_array(model.trainer_warnings(trainer))
		if model.assignment_count(usage.references.get(trainer_id, [])) > 1:
			messages.append("This trainer is assigned to more than one NPC.")
	messages.append_array(usage.get("warnings", PackedStringArray()))
	warnings.text = "\n".join(messages)
	warnings.visible = not messages.is_empty()


func _mark_changed() -> void:
	model.document.dirty = true
	_refresh_roster()
	_refresh_warnings()
	catalog_changed.emit()


func _create(duplicate: bool) -> void:
	if (duplicate and not model.has_trainer(trainer_id)) or not model.catalog_problem().is_empty():
		return
	checkpoint_requested.emit()
	var id: String = model.create_trainer(trainer_id if duplicate else "")
	search.clear()
	usage_filter.select(0)
	filter_map.select(0)
	select_trainer(id)
	catalog_changed.emit()


func _trainer_name(id: String) -> String:
	var trainer: Variant = model.trainers().get(id)
	return str(trainer.get("name", id)) if trainer is Dictionary else id


func _npc_label(row: Dictionary) -> String:
	return row.label + (" · " + row.instance if not row.instance.is_empty() else "")


func _row_key(row: Dictionary) -> String:
	return "%s\n%s\n%s" % [row.kind, row.instance, row.npc_id]


func _fill_maps(picker: OptionButton, first_label: String, selected: String) -> void:
	picker.clear()
	picker.add_item(first_label)
	picker.set_item_metadata(0, "")
	var paths: Array = usage.maps.keys()
	paths.sort_custom(func(a, b): return str(usage.maps[a]).nocasecmp_to(str(usage.maps[b])) < 0)
	for path: String in paths:
		var index := picker.item_count
		picker.add_item(str(usage.maps[path]))
		picker.set_item_metadata(index, path)
		picker.set_item_tooltip(index, path.get_file())
		if path == selected:
			picker.select(index)


func _picked(picker: OptionButton) -> String:
	return str(picker.get_selected_metadata()) if picker.selected >= 0 else ""


func _species_texture(mon: Dictionary) -> Texture2D:
	var id := str(mon.get("art_id", mon.get("name", "")))
	if id.is_empty():
		return null
	if not thumbnails.has(id):
		var path := root.path_join("assets/fakemon/battle/%s_Wild.png" % id)
		var image := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		thumbnails[id] = ImageTexture.create_from_image(image) if image != null and not image.is_empty() else null
	return thumbnails[id]


func _preview(texture: Texture2D, side: int) -> Control:
	if texture == null:
		var placeholder := ColorRect.new()
		placeholder.color = Color("#68736b")
		placeholder.custom_minimum_size = Vector2(side, side)
		placeholder.tooltip_text = "No sprite available"
		return placeholder
	var image := TextureRect.new()
	image.texture = texture
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(side, side)
	return image


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _label(parent: Control, state: String) -> Label:
	var label := Label.new()
	label.text = state
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(callback)
	parent.add_child(button)
	return button
